package com.truereport.dataprivacy.api;

import com.truereport.dataprivacy.OrgDataDeletionService;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.ConfirmDeleteRequest;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.DeleteRequestDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * M6-09 platform side of the org deletion flow (M6-scale-ops §F): a PLATFORM_OWNER
 * confirms a pending request by typing the organisation slug. Confirmation is a
 * soft delete + anonymisation, never a synchronous hard delete.
 */
@RestController
@RequestMapping("/api/v1/platform/organisations")
@PreAuthorize("hasRole('PLATFORM_OWNER')")
public class PlatformDataRightsController {

    private final OrgDataDeletionService deletions;
    private final CurrentUserService currentUserService;

    public PlatformDataRightsController(OrgDataDeletionService deletions,
                                        CurrentUserService currentUserService) {
        this.deletions = deletions;
        this.currentUserService = currentUserService;
    }

    @PostMapping("/{organisationId}/data-delete-requests/{requestId}/confirm")
    public DeleteRequestDto confirm(JwtAuthenticationToken authentication,
                                    @PathVariable String organisationId,
                                    @PathVariable String requestId,
                                    @RequestBody ConfirmDeleteRequest request,
                                    HttpServletRequest http) {
        return deletions.confirm(currentUserService.require(authentication),
                uuid(organisationId), requestId, request, http);
    }

    private static UUID uuid(String value) {
        try {
            return UUID.fromString(value);
        } catch (RuntimeException exception) {
            throw ApiException.notFound();
        }
    }
}
