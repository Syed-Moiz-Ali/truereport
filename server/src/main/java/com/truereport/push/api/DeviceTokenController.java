package com.truereport.push.api;

import com.truereport.push.DeviceTokenService;
import com.truereport.push.api.DeviceTokenDtos.DeviceTokenDto;
import com.truereport.push.api.DeviceTokenDtos.RegisterDeviceTokenRequest;
import com.truereport.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * M5-07 technician device-token lifecycle (M5-enterprise §F/§I/§J).
 *
 * <p>Spec-exact paths: {@code POST /api/v1/technician/devices} registers (or
 * refreshes) this device's push token on login and
 * {@code DELETE /api/v1/technician/devices/{id}} deactivates it on sign-out
 * (best-effort per §G.7). The {@code /technician/**} matcher restricts the
 * group to TECHNICIAN; the service re-checks the role for defence in depth.
 * The user always comes from the caller's session, never from the request.
 */
@RestController
@RequestMapping("/api/v1/technician/devices")
@PreAuthorize("hasRole('TECHNICIAN')")
public class DeviceTokenController {

    private final DeviceTokenService deviceTokens;
    private final CurrentUserService currentUserService;

    public DeviceTokenController(DeviceTokenService deviceTokens,
                                 CurrentUserService currentUserService) {
        this.deviceTokens = deviceTokens;
        this.currentUserService = currentUserService;
    }

    /** Idempotent upsert by (user, platform, token): 200 with metadata. */
    @PostMapping
    public DeviceTokenDto register(JwtAuthenticationToken authentication,
                                   @Valid @RequestBody RegisterDeviceTokenRequest request) {
        return deviceTokens.register(currentUserService.require(authentication), request);
    }

    /** Soft deactivation; idempotent, 204 even when already inactive. */
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> unregister(JwtAuthenticationToken authentication,
                                          @PathVariable UUID id) {
        deviceTokens.unregister(currentUserService.require(authentication), id);
        return ResponseEntity.noContent().build();
    }
}
