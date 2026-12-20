package com.truereport.tenancy.api;

import com.truereport.shared.security.CurrentUserService;
import com.truereport.tenancy.OrganisationService;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * M2-06: read-only branch directory for management surfaces (the transfer
 * target picker). The organisation always comes from the session token; the
 * service scopes the list by the caller's role.
 */
@RestController
@RequestMapping("/api/v1/org")
public class OrgDirectoryController {

    private final OrganisationService organisationService;
    private final CurrentUserService currentUserService;

    public OrgDirectoryController(OrganisationService organisationService,
                                  CurrentUserService currentUserService) {
        this.organisationService = organisationService;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/branches")
    public List<OrganisationDtos.BranchDto> branches(JwtAuthenticationToken authentication) {
        return organisationService.managementBranches(currentUserService.require(authentication));
    }
}
