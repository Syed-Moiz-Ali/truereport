package com.truereport.identity.api;

import com.truereport.identity.SignupService;
import com.truereport.shared.security.ClientIpResolver;
import jakarta.annotation.security.PermitAll;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * M7-01 public self-signup surface (M7-go-to-market §F). permitAll in
 * SecurityConfig, throttled per IP by the auth filter's {@code signup}
 * bucket and per email inside {@link SignupService}; every response is
 * neutral where the spec demands it (request-verification is always 202
 * unless the optional M7-02 captcha gate is enabled and fails).
 */
@RestController
@RequestMapping("/api/v1/public/signup")
public class SignupController {

    private final SignupService signupService;
    private final ClientIpResolver clientIpResolver;

    public SignupController(SignupService signupService, ClientIpResolver clientIpResolver) {
        this.signupService = signupService;
        this.clientIpResolver = clientIpResolver;
    }

    /** Neutral 202 always (§F): no account existence is ever revealed here. */
    @PostMapping("/request-verification")
    @PermitAll
    public ResponseEntity<Map<String, Object>> requestVerification(
            @Valid @RequestBody SignupDtos.RequestVerificationRequest request,
            HttpServletRequest http) {
        signupService.requestVerification(request.email(), request.captchaToken(),
                clientIpResolver.resolve(http));
        return ResponseEntity.status(HttpStatus.ACCEPTED).body(Map.of());
    }

    @PostMapping("/verify")
    @PermitAll
    public ResponseEntity<SignupDtos.VerifyResponse> verify(
            @Valid @RequestBody SignupDtos.VerifyRequest request) {
        SignupService.VerifyResult result = signupService.verify(request.token());
        return ResponseEntity.ok(new SignupDtos.VerifyResponse(
                result.completionToken(), result.expiresInSeconds()));
    }

    /** 201 + session (§F): auto-login as the just-created ORG_OWNER. */
    @PostMapping("/complete")
    @PermitAll
    public ResponseEntity<AuthResponse> complete(
            @Valid @RequestBody SignupDtos.CompleteRequest request, HttpServletRequest http) {
        AuthResponse session = signupService.complete(request.completionToken(),
                request.orgName(), request.branchName(), request.ownerName(),
                request.password(), http);
        return ResponseEntity.status(HttpStatus.CREATED).body(session);
    }
}
