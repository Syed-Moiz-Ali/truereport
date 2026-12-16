package com.truereport.tenancy.api;

import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.CurrentUserService;
import com.truereport.tenancy.OrganisationService;
import com.truereport.tenancy.WorkshopService;
import com.truereport.tenancy.api.OrganisationDtos.BranchDto;
import com.truereport.tenancy.api.OrganisationDtos.OrganisationCreatedDto;
import com.truereport.tenancy.api.OrganisationDtos.OrganisationDto;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/platform")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')")
public class PlatformController {

    private final WorkshopService workshopService;
    private final OrganisationService organisationService;
    private final CurrentUserService currentUserService;

    public PlatformController(WorkshopService workshopService,
                              OrganisationService organisationService,
                              CurrentUserService currentUserService) {
        this.workshopService = workshopService;
        this.organisationService = organisationService;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/workshops")
    public List<WorkshopDto> workshops(JwtAuthenticationToken authentication) {
        return workshopService.listForPlatform(currentUserService.require(authentication));
    }

    @GetMapping("/workshops/{workshopId}")
    public WorkshopDto workshop(@PathVariable UUID workshopId, JwtAuthenticationToken authentication) {
        CurrentUser caller = currentUserService.require(authentication);
        return workshopService.getWorkshop(workshopId, caller);
    }

    /**
     * M1-05 atomic creation (spec §F). Writes are OWNER-only: the
     * SecurityConfig matcher blocks non-GET /platform/** for BILLING/SUPPORT,
     * and the service re-checks ORG_MANAGE.
     */
    @PostMapping("/organisations")
    public ResponseEntity<OrganisationCreatedDto> createOrganisation(
            JwtAuthenticationToken authentication,
            @RequestHeader("Idempotency-Key") String idempotencyKey,
            @Valid @RequestBody CreateOrganisationRequest request,
            HttpServletRequest http) {
        CurrentUser actor = currentUserService.require(authentication);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(organisationService.create(actor, request, idempotencyKey, http));
    }

    @GetMapping("/organisations")
    public List<OrganisationDto> organisations(JwtAuthenticationToken authentication) {
        return organisationService.list(currentUserService.require(authentication));
    }

    @GetMapping("/organisations/{organisationId}")
    public OrganisationDto organisation(@PathVariable UUID organisationId,
                                        JwtAuthenticationToken authentication) {
        return organisationService.get(currentUserService.require(authentication), organisationId);
    }

    @GetMapping("/organisations/{organisationId}/branches")
    public List<BranchDto> branches(@PathVariable UUID organisationId,
                                    JwtAuthenticationToken authentication) {
        return organisationService.branches(currentUserService.require(authentication),
                organisationId);
    }
}
