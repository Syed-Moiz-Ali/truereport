package com.truereport.reports;

import com.truereport.shared.ratelimit.RateLimitStore;
import com.truereport.shared.security.ClientIpResolver;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

/**
 * Per-IP throttle for the public report pages (M0-07, M6-06): the attempt log
 * lives in the shared {@link RateLimitStore} under {@code public-report:<ip>},
 * 240 requests per minute, so a second API instance counts the same budget
 * when {@code RATE_LIMIT_STORE=jdbc}. Breach = neutral 429 page with
 * Retry-After (fail-open to the neutral page, never a stack trace).
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class PublicReportRateLimitFilter extends OncePerRequestFilter {

    private static final int LIMIT = 240;
    private static final Duration WINDOW = Duration.ofMinutes(1);
    private final RateLimitStore rateLimitStore;
    private final ClientIpResolver clientIpResolver;

    public PublicReportRateLimitFilter(ClientIpResolver clientIpResolver,
                                       RateLimitStore rateLimitStore) {
        this.clientIpResolver = clientIpResolver;
        this.rateLimitStore = rateLimitStore;
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String uri = request.getRequestURI();
        boolean isPublicReport = uri.startsWith("/r/") || uri.startsWith("/report/");
        boolean isAsset = uri.startsWith("/r/assets/") || uri.startsWith("/report/assets/");
        return !isPublicReport || isAsset;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain filterChain) throws ServletException, IOException {
        String key = clientIp(request);
        RateLimitStore.Decision decision = rateLimitStore.hit(
                "public-report:" + key, WINDOW, LIMIT);
        if (!decision.allowed()) {
            response.setStatus(429);
            // Fixed header kept from the pre-M6-06 response.
            response.setHeader("Retry-After", "60");
            response.setContentType("text/html;charset=UTF-8");
            response.getWriter().write(neutralPage(request));
            return;
        }
        filterChain.doFilter(request, response);
    }

    // M0-07/E-03: shared resolver — remoteAddr by default; XFF only to the
    // configured trusted-proxy hop count (never the spoofable first entry).
    private String clientIp(HttpServletRequest request) {
        return clientIpResolver.resolve(request);
    }

    private String neutralPage(HttpServletRequest request) {
        java.util.Map<String, Object> labels = ReportMessages.labels("en");
        String html = "<!doctype html><html lang=\"en\" dir=\"ltr\">"
                + "<head><meta charset=\"utf-8\">"
                + "<meta name=\"robots\" content=\"noindex,nofollow\">"
                + "<title>" + labels.get("title") + "</title></head>"
                + "<body><main><h1>" + labels.get("unavailableTitle") + "</h1>"
                + "<p>" + labels.get("temporaryBody") + "</p></main></body></html>";
        return new String(html.getBytes(StandardCharsets.UTF_8), StandardCharsets.UTF_8);
    }
}
