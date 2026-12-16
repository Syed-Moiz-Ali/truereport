package com.truereport.identity.api;

import com.truereport.identity.AuthService;
import com.truereport.identity.PasswordResetService;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.annotation.security.PermitAll;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;
    private final PasswordResetService passwordResetService;
    private final CurrentUserService currentUserService;

    public AuthController(AuthService authService, PasswordResetService passwordResetService,
                          CurrentUserService currentUserService) {
        this.authService = authService;
        this.passwordResetService = passwordResetService;
        this.currentUserService = currentUserService;
    }

    @PostMapping("/login")
    @PermitAll
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        return ResponseEntity.ok(authService.login(request.email(), request.password()));
    }

    @PostMapping("/refresh")
    @PermitAll
    public ResponseEntity<AuthResponse> refresh(@Valid @RequestBody RefreshRequest request) {
        return ResponseEntity.ok(authService.refresh(request.refreshToken()));
    }

    // M0-06: existence-neutral — always 202 {} (no mail for unknown/disabled).
    // Served by the existing permitAll "/api/v1/auth/password/**" matcher.
    @PostMapping("/password/request")
    @PermitAll
    public ResponseEntity<java.util.Map<String, Object>> requestPasswordReset(
            @Valid @RequestBody ForgotPasswordRequest request, HttpServletRequest http) {
        passwordResetService.request(request.email(), ipHash(http));
        return ResponseEntity.status(HttpStatus.ACCEPTED).body(java.util.Map.of());
    }

    @PostMapping("/password/reset")
    @PermitAll
    public ResponseEntity<java.util.Map<String, Object>> resetPassword(
            @Valid @RequestBody ResetPasswordRequest request) {
        passwordResetService.reset(request.token(), request.newPassword());
        return ResponseEntity.ok(java.util.Map.of());
    }

    @PostMapping("/2fa/verify")
    @PermitAll
    public ResponseEntity<AuthResponse> verifyTwoFactor(@Valid @RequestBody TwoFactorVerifyRequest request) {
        return ResponseEntity.ok(authService.verifyTwoFactor(request.challengeToken(), request.code()));
    }

    @PostMapping("/2fa/enroll")
    @PreAuthorize("hasAnyRole('WORKSHOP_ADMIN','PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO','PLATFORM_ADMIN')")
    public ResponseEntity<TotpEnrollmentResponse> enroll(JwtAuthenticationToken authentication) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.enrollTotp(user.userId()));
    }

    @PostMapping("/2fa/confirm")
    @PreAuthorize("hasAnyRole('WORKSHOP_ADMIN','PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO','PLATFORM_ADMIN')")
    public ResponseEntity<RecoveryCodesResponse> confirm(JwtAuthenticationToken authentication,
                                                         @Valid @RequestBody TwoFactorConfirmRequest request) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.confirmTotp(user.userId(), request.code()));
    }

    @PostMapping("/2fa/recovery-codes")
    @PreAuthorize("hasAnyRole('WORKSHOP_ADMIN','PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO','PLATFORM_ADMIN')")
    public ResponseEntity<RecoveryCodesResponse> recoveryCodes(JwtAuthenticationToken authentication) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.regenerateRecoveryCodes(user.userId()));
    }

    @PostMapping("/logout")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> logout(JwtAuthenticationToken authentication) {
        CurrentUser user = currentUserService.require(authentication);
        authService.logout(user.userId(), user.sessionId());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/change-password")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> changePassword(JwtAuthenticationToken authentication,
                                               @Valid @RequestBody ChangePasswordRequest request) {
        CurrentUser user = currentUserService.require(authentication);
        authService.changePassword(user.userId(), user.sessionId(),
                request.currentPassword(), request.newPassword());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/logout-all")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> logoutAll(JwtAuthenticationToken authentication) {
        CurrentUser user = currentUserService.require(authentication);
        authService.logoutAll(user.userId());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<MeResponse> me(JwtAuthenticationToken authentication) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.meResponse(user));
    }

    // M1-03: switch the current session's selection (same session family).
    @PostMapping("/select-organisation")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<AuthResponse> selectOrganisation(JwtAuthenticationToken authentication,
                                                           @Valid @RequestBody SelectOrganisationRequest request) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.selectOrganisation(user, request.organisationId()));
    }

    @PostMapping("/select-workshop")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<AuthResponse> selectWorkshop(JwtAuthenticationToken authentication,
                                                       @Valid @RequestBody SelectWorkshopRequest request) {
        CurrentUser user = currentUserService.require(authentication);
        return ResponseEntity.ok(authService.selectWorkshop(user, request.workshopId(),
                request.organisationId()));
    }

    // Remote-addr only (no X-Forwarded-For trust; M0-07 owns proxy-aware keying).
    private byte[] ipHash(HttpServletRequest http) {
        String ip = http == null ? null : http.getRemoteAddr();
        if (ip == null || ip.isBlank()) {
            return null;
        }
        try {
            return MessageDigest.getInstance("SHA-256")
                    .digest(ip.getBytes(StandardCharsets.UTF_8));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
