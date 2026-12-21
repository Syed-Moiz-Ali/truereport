package com.truereport.shared.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.MDC;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpHeaders;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Pattern;

/**
 * BRND-01 (M4-04): resolves the tenant slug from a {@code {slug}.{apex}}
 * Host header so server-rendered and non-Flutter surfaces can present the
 * tenant brand without client-side host parsing.
 *
 * <p><b>Presentation/routing metadata only.</b> The resolved slug is put on
 * the request as {@link #SLUG_ATTRIBUTE} and into the MDC ({@link #MDC_KEY})
 * for structured logs. It is never used for authentication or authorisation:
 * tenant access stays token-based, and a request on a tenant host with a
 * platform token still resolves the platform identity.
 *
 * <p>Resolution is enabled only when {@code truereport.apex-domain}
 * ({@code APEX_DOMAIN}) is configured; blank means disabled. The host is
 * matched case-insensitively, a port is stripped, exactly one label is
 * accepted, {@code www}/{@code api} are reserved, and anything else
 * (apex itself, localhost, IP literals, foreign or multi-label hosts,
 * invalid labels) resolves to no slug.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class TenantHostFilter extends OncePerRequestFilter {

    /** Request attribute carrying the host-derived tenant slug, when any. */
    public static final String SLUG_ATTRIBUTE = "truereport.tenantHostSlug";
    /** MDC key so every structured log line carries the host tenant. */
    public static final String MDC_KEY = "tenantSlug";

    private static final Set<String> RESERVED = Set.of("www", "api");
    private static final Pattern SLUG =
            Pattern.compile("[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?");

    private final String apexDomain;

    public TenantHostFilter(@Value("${truereport.apex-domain:}") String apexDomain) {
        this.apexDomain = apexDomain;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String host = request.getHeader(HttpHeaders.HOST);
        if (host == null || host.isBlank()) {
            // HTTP/2 has no Host header; the container exposes :authority here.
            host = request.getServerName();
        }
        String slug = resolve(host, apexDomain);
        if (slug != null) {
            request.setAttribute(SLUG_ATTRIBUTE, slug);
            MDC.put(MDC_KEY, slug);
        }
        try {
            filterChain.doFilter(request, response);
        } finally {
            MDC.remove(MDC_KEY);
        }
    }

    /**
     * The pure Host -> slug rule, package-private for hermetic tests:
     * {@code acme.example.com[:port]} with apex {@code example.com} yields
     * {@code acme}; everything else yields {@code null}.
     */
    static String resolve(String host, String apexDomain) {
        String apex = hostname(apexDomain);
        String name = hostname(host);
        if (apex == null || name == null || !name.endsWith("." + apex)) {
            return null;
        }
        String label = name.substring(0, name.length() - apex.length() - 1);
        if (label.indexOf('.') >= 0 || RESERVED.contains(label)
                || !SLUG.matcher(label).matches()) {
            return null;
        }
        return label;
    }

    /**
     * Lower-cases a host, strips a numeric port and trailing FQDN dots, and
     * rejects blank values and IPv6 literals (never a tenant label source).
     */
    private static String hostname(String host) {
        if (host == null) {
            return null;
        }
        String value = host.trim().toLowerCase(Locale.ROOT);
        if (value.isEmpty() || value.startsWith("[")) {
            return null;
        }
        int colon = value.indexOf(':');
        if (colon >= 0) {
            String port = value.substring(colon + 1);
            if (!port.isEmpty() && !port.chars().allMatch(Character::isDigit)) {
                return null;
            }
            value = value.substring(0, colon);
        }
        while (value.endsWith(".")) {
            value = value.substring(0, value.length() - 1);
        }
        return value.isEmpty() ? null : value;
    }
}
