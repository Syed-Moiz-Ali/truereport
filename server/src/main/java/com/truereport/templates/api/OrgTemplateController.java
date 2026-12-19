package com.truereport.templates.api;

import com.truereport.shared.security.CurrentUserService;
import com.truereport.templates.WorkshopTemplateService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * TPL2-01 tenant-facing template API ({@code /api/v1/org/templates}) for
 * ORGANISATION-owned templates.
 *
 * <p>Mirrors {@code OrgMasterContentController}/{@code OrgOptionSetController}:
 * the path is authenticated-only and the service ownership rules are the real
 * authorisation. The organisation always comes from the session - never from
 * a request - and create/publish require {@code ORG_TEMPLATES}
 * (ORG_OWNER/ORG_ADMIN); AREA_MANAGER keeps read-only (Q142) and branch roles
 * are rejected. No scope field exists: this surface only ever writes
 * ORGANISATION scope.</p>
 */
@RestController
@RequestMapping("/api/v1/org/templates")
public class OrgTemplateController {

    private final WorkshopTemplateService service;
    private final CurrentUserService currentUserService;

    public OrgTemplateController(WorkshopTemplateService service,
                                 CurrentUserService currentUserService) {
        this.service = service;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public List<TemplateSummaryDto> list(JwtAuthenticationToken authentication) {
        return service.listForOrg(currentUserService.require(authentication));
    }

    @GetMapping("/versions")
    public List<TemplateVersionOptionDto> publishedVersions(JwtAuthenticationToken authentication) {
        return service.publishedVersionsForOrg(currentUserService.require(authentication));
    }

    @PostMapping
    public ResponseEntity<TemplateDetailDto> create(JwtAuthenticationToken authentication,
                                                    @Valid @RequestBody TemplateCreateRequest request) {
        return ResponseEntity.status(201).body(
                service.createForOrg(currentUserService.require(authentication), request));
    }

    @GetMapping("/{id}")
    public TemplateDetailDto detail(JwtAuthenticationToken authentication, @PathVariable UUID id) {
        return service.detailForOrg(currentUserService.require(authentication), id);
    }

    /** TPL2-02: clone a visible template into this organisation's own scope. */
    @PostMapping("/{id}/clone")
    public ResponseEntity<TemplateDetailDto> clone(JwtAuthenticationToken authentication,
                                                   @PathVariable UUID id) {
        return ResponseEntity.status(201).body(
                service.cloneForOrg(currentUserService.require(authentication), id));
    }

    @PostMapping("/{id}/draft")
    public TemplateDetailDto createDraft(JwtAuthenticationToken authentication,
                                         @PathVariable UUID id) {
        return service.createDraftForOrg(currentUserService.require(authentication), id);
    }

    @PutMapping("/{id}/draft")
    public TemplateDetailDto saveDraft(JwtAuthenticationToken authentication,
                                       @PathVariable UUID id,
                                       @Valid @RequestBody TemplateDraftRequest request) {
        return service.saveDraftForOrg(currentUserService.require(authentication), id, request);
    }

    @PostMapping("/{id}/publish")
    public TemplateDetailDto publish(JwtAuthenticationToken authentication,
                                     @PathVariable UUID id) {
        return service.publishForOrg(currentUserService.require(authentication), id);
    }

    @PostMapping("/{id}/retire")
    public TemplateDetailDto retire(JwtAuthenticationToken authentication,
                                    @PathVariable UUID id) {
        return service.retireForOrg(currentUserService.require(authentication), id);
    }

    @GetMapping("/{id}/versions/{versionId}")
    public TemplateVersionViewDto version(JwtAuthenticationToken authentication,
                                          @PathVariable UUID id,
                                          @PathVariable UUID versionId) {
        return service.versionViewForOrg(currentUserService.require(authentication), id, versionId);
    }
}
