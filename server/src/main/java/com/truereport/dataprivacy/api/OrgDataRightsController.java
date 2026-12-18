package com.truereport.dataprivacy.api;

import com.truereport.dataprivacy.OrgDataDeletionService;
import com.truereport.dataprivacy.OrgDataExportService;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.DeleteRequest;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.DeleteRequestDto;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.ExportDto;
import com.truereport.dataprivacy.api.OrgDataRightsDtos.ExportRequest;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * M6-09 organisation data rights (PDPL/GDPR-shaped, M6-scale-ops §F). Both
 * endpoints are ORG_OWNER-only by service gate - an org admin, area manager or
 * branch role gets 403. The export bundle is delivered through a single-use
 * short-lived link; the delete request only creates a PENDING_REVIEW row that a
 * platform OWNER must confirm.
 */
@RestController
@RequestMapping("/api/v1/org")
public class OrgDataRightsController {

    private final OrgDataExportService exports;
    private final OrgDataDeletionService deletions;
    private final CurrentUserService currentUserService;

    public OrgDataRightsController(OrgDataExportService exports,
                                   OrgDataDeletionService deletions,
                                   CurrentUserService currentUserService) {
        this.exports = exports;
        this.deletions = deletions;
        this.currentUserService = currentUserService;
    }

    @PostMapping("/data-export")
    public ResponseEntity<ExportDto> requestExport(JwtAuthenticationToken authentication,
                                                   @RequestBody(required = false)
                                                   ExportRequest request,
                                                   HttpServletRequest http) {
        return ResponseEntity.accepted().body(exports.request(
                currentUserService.require(authentication), request, http));
    }

    @GetMapping("/data-exports")
    public List<ExportDto> listExports(JwtAuthenticationToken authentication) {
        return exports.list(currentUserService.require(authentication));
    }

    @GetMapping("/data-exports/{id}")
    public ExportDto exportStatus(JwtAuthenticationToken authentication,
                                  @PathVariable String id) {
        return exports.status(currentUserService.require(authentication), id);
    }

    @GetMapping("/data-exports/{id}/download")
    public ResponseEntity<byte[]> download(JwtAuthenticationToken authentication,
                                          @PathVariable String id,
                                          @RequestParam String token) {
        byte[] bundle = exports.download(currentUserService.require(authentication), id, token);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType("application/zip"))
                .header(HttpHeaders.CONTENT_DISPOSITION,
                        "attachment; filename=\"truereport-export-" + id + ".zip\"")
                .body(bundle);
    }

    @PostMapping("/data-delete-request")
    public ResponseEntity<DeleteRequestDto> requestDeletion(
            JwtAuthenticationToken authentication,
            @RequestBody(required = false) DeleteRequest request,
            HttpServletRequest http) {
        return ResponseEntity.accepted().body(deletions.request(
                currentUserService.require(authentication), request, http));
    }

    @GetMapping("/data-delete-requests")
    public List<DeleteRequestDto> deleteRequests(JwtAuthenticationToken authentication) {
        return deletions.list(currentUserService.require(authentication));
    }
}
