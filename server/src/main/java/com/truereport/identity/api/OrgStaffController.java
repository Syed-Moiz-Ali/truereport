package com.truereport.identity.api;

import com.truereport.identity.HierarchyService;
import com.truereport.shared.security.CurrentUserService;
import jakarta.validation.Valid;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * M2-06 management transfer cockpit API. Lives under {@code /org/**} (the
 * authenticated matcher) because {@code /workshop/**} is WORKSHOP_ADMIN-only:
 * the service performs the role and branch-scoped authorisation itself
 * (ORG_OWNER/ORG_ADMIN/AREA_MANAGER, WORKSHOP_ADMIN within its branch,
 * Platform Admin for cross-organisation per Q138 default).
 */
@RestController
@RequestMapping("/api/v1/org/staff")
public class OrgStaffController {

    private final HierarchyService hierarchyService;
    private final CurrentUserService currentUserService;

    public OrgStaffController(HierarchyService hierarchyService,
                              CurrentUserService currentUserService) {
        this.hierarchyService = hierarchyService;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/{userId}/transfer-summary")
    public TransferSummaryDto transferSummary(JwtAuthenticationToken authentication,
                                              @PathVariable UUID userId) {
        return hierarchyService.transferSummary(currentUserService.require(authentication), userId);
    }

    @PostMapping("/{userId}/transfer")
    public PlatformAccountDto transfer(JwtAuthenticationToken authentication,
                                       @PathVariable UUID userId,
                                       @Valid @RequestBody TransferRequest request) {
        return hierarchyService.transferUser(currentUserService.require(authentication),
                userId, request.workshopId(), request.reason());
    }
}
