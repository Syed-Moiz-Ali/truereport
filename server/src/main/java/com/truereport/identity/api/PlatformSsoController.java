package com.truereport.identity.api;

import com.truereport.identity.SsoConfigService;
import com.truereport.identity.api.SsoConfigDtos.SsoConfigDto;
import com.truereport.identity.api.SsoConfigDtos.UpsertSsoConfigRequest;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * M5-01 platform SSO configuration API (M5-enterprise §F/§J).
 *
 * <p>Lives under {@code /api/v1/platform/organisations/{id}/sso}: the M2-01
 * matcher opens GET to every platform sub-role and reserves writes for
 * PLATFORM_OWNER; {@link SsoConfigService} re-checks the same rules. The
 * response never contains the client secret - only a fixed mask.
 */
@RestController
@RequestMapping("/api/v1/platform/organisations/{organisationId}/sso")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')")
public class PlatformSsoController {

    private final SsoConfigService ssoConfigs;
    private final CurrentUserService currentUserService;

    public PlatformSsoController(SsoConfigService ssoConfigs,
                                 CurrentUserService currentUserService) {
        this.ssoConfigs = ssoConfigs;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public SsoConfigDto get(@PathVariable UUID organisationId,
                            JwtAuthenticationToken authentication) {
        return ssoConfigs.get(currentUserService.require(authentication), organisationId);
    }

    @PutMapping
    public SsoConfigDto upsert(@PathVariable UUID organisationId,
                               JwtAuthenticationToken authentication,
                               @Valid @RequestBody UpsertSsoConfigRequest request,
                               HttpServletRequest http) {
        return ssoConfigs.upsert(currentUserService.require(authentication),
                organisationId, request, http);
    }

    @DeleteMapping
    public ResponseEntity<Void> disable(@PathVariable UUID organisationId,
                                        JwtAuthenticationToken authentication,
                                        HttpServletRequest http) {
        ssoConfigs.disable(currentUserService.require(authentication), organisationId, http);
        return ResponseEntity.noContent().build();
    }
}
