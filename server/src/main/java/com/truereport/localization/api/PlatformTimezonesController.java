package com.truereport.localization.api;

import com.truereport.shared.security.CurrentUserService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.ZoneId;
import java.util.List;

/**
 * M0-05: served IANA zone catalog for the platform workshop form.
 * {@code package:intl} exposes no zone list, so the server — which also
 * validates with {@link ZoneId} — is the single source of truth. Sorted
 * zone ids; PLATFORM_ADMIN only (also enforced by the /platform/** matcher).
 */
@RestController
@RequestMapping("/api/v1/platform/timezones")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')")
public class PlatformTimezonesController {

    private final CurrentUserService currentUserService;

    public PlatformTimezonesController(CurrentUserService currentUserService) {
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public List<String> timezones(JwtAuthenticationToken authentication) {
        currentUserService.require(authentication);
        return ZoneId.getAvailableZoneIds().stream().sorted().toList();
    }
}
