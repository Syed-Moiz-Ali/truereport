package com.truereport.identity.api;

import com.truereport.identity.sso.SsoLoginService;
import jakarta.annotation.security.PermitAll;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.net.URI;

/**
 * M5-09: public OIDC SSO login endpoints (M5-enterprise §F:
 * {@code GET /auth/sso/{orgSlug}/login} and {@code GET /auth/sso/callback}).
 *
 * <p>The organisation is selected by slug (the app's sign-in surface); the
 * callback is authenticated by the single-use {@code state} only. Responses
 * are {@code no-store}: the redirect carries state/nonce and the callback
 * body carries session tokens.
 */
@RestController
@RequestMapping("/api/v1/auth/sso")
public class SsoLoginController {

    private final SsoLoginService ssoLoginService;

    public SsoLoginController(SsoLoginService ssoLoginService) {
        this.ssoLoginService = ssoLoginService;
    }

    @GetMapping("/{orgSlug}/login")
    @PermitAll
    public ResponseEntity<Void> login(@PathVariable String orgSlug, HttpServletRequest request) {
        URI target = ssoLoginService.begin(orgSlug, request);
        return ResponseEntity.status(HttpStatus.FOUND)
                .cacheControl(CacheControl.noStore())
                .location(target)
                .build();
    }

    @GetMapping("/callback")
    @PermitAll
    public ResponseEntity<AuthResponse> callback(@RequestParam(required = false) String code,
                                                 @RequestParam(required = false) String state,
                                                 @RequestParam(required = false) String error) {
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .body(ssoLoginService.callback(code, state, error));
    }
}
