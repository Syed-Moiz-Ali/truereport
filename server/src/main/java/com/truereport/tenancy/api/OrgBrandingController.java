package com.truereport.tenancy.api;

import com.truereport.shared.security.CurrentUserService;
import com.truereport.tenancy.BrandAssetService;
import com.truereport.tenancy.OrgBrandingService;
import com.truereport.tenancy.api.OrgBrandingDtos.OrgBrandingDto;
import com.truereport.tenancy.api.OrgBrandingDtos.UpdateBrandingRequest;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * M4-02 organisation branding API (M4-white-label §F).
 *
 * <p>Path is {@code /api/v1/org/branding} - like the customer billing API it
 * lives under the authenticated-only {@code /org/**} matcher, so the M2-02
 * org permission gates in {@link OrgBrandingService} are the real
 * authorisation (OWNER/ADMIN write, AREA_MANAGER read-only, branch roles and
 * technicians 403; the public branding endpoint is the technician path, §L).
 */
@RestController
@RequestMapping("/api/v1/org/branding")
public class OrgBrandingController {

    private final OrgBrandingService branding;
    private final CurrentUserService currentUserService;

    public OrgBrandingController(OrgBrandingService branding,
                                 CurrentUserService currentUserService) {
        this.branding = branding;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public OrgBrandingDto branding(JwtAuthenticationToken authentication) {
        return branding.branding(currentUserService.require(authentication));
    }

    @PutMapping
    public OrgBrandingDto update(JwtAuthenticationToken authentication,
                                 @RequestBody UpdateBrandingRequest request,
                                 HttpServletRequest http) {
        return branding.update(currentUserService.require(authentication), request, http);
    }

    /**
     * §F logo upload as a binary body (the repo's upload pattern for
     * evidence: {@code @RequestBody byte[]} has no multipart limit, and
     * non-prod multipart stays pinned at the servlet default by
     * UploadLimitConfigTest). Send the image bytes with the image
     * Content-Type; M4-01 rules apply (png/jpeg, 2 MB, 1024x1024).
     */
    @PostMapping("/logo")
    public OrgBrandingDto uploadLogo(JwtAuthenticationToken authentication,
                                     @RequestBody(required = false) byte[] content,
                                     @RequestHeader(value = HttpHeaders.CONTENT_TYPE, required = false)
                                     String contentType,
                                     HttpServletRequest http) {
        return branding.uploadLogo(currentUserService.require(authentication),
                contentType, content, http);
    }

    @DeleteMapping("/logo")
    public ResponseEntity<Void> deleteLogo(JwtAuthenticationToken authentication,
                                           HttpServletRequest http) {
        branding.deleteLogo(currentUserService.require(authentication), http);
        return ResponseEntity.noContent().build();
    }

    /**
     * §F/§J: authenticated org-scoped logo bytes. Content type comes from the
     * stored (sniffed at upload) type, never from the request, and nosniff is
     * set so a logo can never be served as active content. Public logo serving
     * for report pages is M4-05 (Q81 default: public-read key + cache).
     */
    @GetMapping("/logo")
    public ResponseEntity<byte[]> logo(JwtAuthenticationToken authentication) {
        BrandAssetService.BrandLogo logo =
                branding.logo(currentUserService.require(authentication));
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(logo.contentType()))
                .header("X-Content-Type-Options", "nosniff")
                .cacheControl(CacheControl.noStore())
                .header(HttpHeaders.CONTENT_DISPOSITION, "inline")
                .body(logo.content());
    }
}
