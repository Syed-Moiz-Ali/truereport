package com.truereport.identity.api;

import jakarta.annotation.security.PermitAll;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.servlet.ModelAndView;

import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * M0-08: the web reset page M0-06's emailed link points at
 * ({@code {PUBLIC_BASE_URL}/reset-password?token=…}). Rendered by
 * Thymeleaf like the public report pages; the form posts via fetch to
 * {@code POST /api/v1/auth/password/reset}. GET is permitAll
 * (SecurityConfig); the JSON endpoints keep their M0-06/M0-07 semantics.
 * A missing/blank token renders the invalid state immediately.
 */
@Controller
@PermitAll
public class PasswordResetPageController {

    private static final Set<String> SUPPORTED = Set.of("en", "ar", "es", "fr");

    @GetMapping("/reset-password")
    public ModelAndView page(@RequestParam(required = false) String token,
                             @RequestParam(required = false) String lang,
                             HttpServletRequest request) {
        String language = resolveLanguage(lang, request);
        Map<String, Object> model = new LinkedHashMap<>();
        model.put("labels", PasswordResetMessages.labels(language));
        model.put("lang", language);
        model.put("dir", "ar".equals(language) ? "rtl" : "ltr");
        model.put("token", token == null ? "" : token);
        return new ModelAndView("reset-password", model);
    }

    private String resolveLanguage(String requested, HttpServletRequest request) {
        String candidate = requested;
        if (candidate == null || candidate.isBlank()) {
            String accept = request == null ? null : request.getHeader("Accept-Language");
            candidate = accept == null ? null : accept.split(",")[0].trim();
        }
        if (candidate == null || candidate.isBlank()) {
            return "en";
        }
        String tag = Locale.forLanguageTag(candidate.trim()).getLanguage().toLowerCase(Locale.ROOT);
        return SUPPORTED.contains(tag) ? tag : "en";
    }
}
