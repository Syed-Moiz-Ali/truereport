package com.truereport.shared.security;

import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.List;

/**
 * Shared client-IP resolution for rate limiting (M0-07 / E-03).
 *
 * <p>Default ({@code trusted-proxy-hops=0}): the direct peer
 * ({@link HttpServletRequest#getRemoteAddr()}) only — X-Forwarded-For
 * is ignored entirely, so header spoofing cannot reset buckets.
 * Only when the deployment names trusted proxy hops
 * ({@code truereport.security.trusted-proxy-hops}, env
 * {@code TRUSTED_PROXY_HOPS}) is XFF honoured: the trusted proxies
 * occupy the rightmost {@code hops} entries, so the client is the
 * entry at {@code size - hops} (for one trusted proxy, the rightmost
 * entry it appended). Insufficient entries fall back to remoteAddr.
 */
@Component
public class ClientIpResolver {

    private final int trustedProxyHops;

    public ClientIpResolver(
            @Value("${truereport.security.trusted-proxy-hops:0}") int trustedProxyHops) {
        this.trustedProxyHops = trustedProxyHops;
    }

    public String resolve(HttpServletRequest request) {
        String remoteAddr = request.getRemoteAddr();
        if (trustedProxyHops <= 0) {
            return remoteAddr;
        }
        String forwarded = request.getHeader("X-Forwarded-For");
        if (forwarded == null || forwarded.isBlank()) {
            return remoteAddr;
        }
        List<String> entries = Arrays.stream(forwarded.split(","))
                .map(String::trim)
                .filter(value -> !value.isBlank())
                .map(ClientIpResolver::stripPort)
                .toList();
        int index = entries.size() - trustedProxyHops;
        if (index < 0) {
            return remoteAddr;
        }
        return entries.get(index);
    }

    private static String stripPort(String entry) {
        // IPv4-with-port entries ("1.2.3.4:5678") collapse to the address;
        // bare IPv6 (multiple colons) is left untouched.
        int colon = entry.indexOf(':');
        if (colon > 0 && entry.indexOf(':', colon + 1) < 0) {
            return entry.substring(0, colon);
        }
        return entry;
    }
}
