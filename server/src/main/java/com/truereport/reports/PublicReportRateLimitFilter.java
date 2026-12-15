package com.truereport.reports;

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
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class PublicReportRateLimitFilter extends OncePerRequestFilter {

    private static final int LIMIT = 240;
    private static final long WINDOW_MILLIS = 60_000;
    private final Map<String, Deque<Long>> hits = new ConcurrentHashMap<>();
    private final ClientIpResolver clientIpResolver;

    public PublicReportRateLimitFilter(ClientIpResolver clientIpResolver) {
        this.clientIpResolver = clientIpResolver;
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
        long now = System.currentTimeMillis();
        Deque<Long> values = hits.computeIfAbsent(key, ignored -> new ArrayDeque<>());
        synchronized (values) {
            while (!values.isEmpty() && values.peekFirst() < now - WINDOW_MILLIS) {
                values.removeFirst();
            }
            if (values.size() >= LIMIT) {
                response.setStatus(429);
                response.setHeader("Retry-After", "60");
                response.setContentType("text/html;charset=UTF-8");
                response.getWriter().write(neutralPage(request));
                return;
            }
            values.addLast(now);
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
