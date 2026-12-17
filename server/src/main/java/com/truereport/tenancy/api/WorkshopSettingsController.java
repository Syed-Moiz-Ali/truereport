package com.truereport.tenancy.api;

import com.truereport.shared.security.CurrentUserService;
import com.truereport.tenancy.WorkshopService;
import com.truereport.tenancy.api.WorkshopSettingsDtos.WorkshopSettingsDto;
import com.truereport.tenancy.api.WorkshopSettingsDtos.WorkshopSettingsRequest;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * JC-04: the branch's technician job-creation switch. Workshop-owned - the
 * platform console does not edit it. The caller's active branch comes from the
 * session, never from the request.
 */
@RestController
@RequestMapping("/api/v1/workshop/settings")
public class WorkshopSettingsController {

    private final WorkshopService workshopService;
    private final CurrentUserService currentUserService;

    public WorkshopSettingsController(WorkshopService workshopService,
                                      CurrentUserService currentUserService) {
        this.workshopService = workshopService;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    @PreAuthorize("hasRole('WORKSHOP_ADMIN')")
    public WorkshopSettingsDto settings(JwtAuthenticationToken authentication) {
        return workshopService.settings(currentUserService.require(authentication));
    }

    @PutMapping
    @PreAuthorize("hasRole('WORKSHOP_ADMIN')")
    public WorkshopSettingsDto update(JwtAuthenticationToken authentication,
                                      @RequestBody(required = false) WorkshopSettingsRequest request) {
        return workshopService.updateSettings(
                currentUserService.require(authentication), request);
    }
}
