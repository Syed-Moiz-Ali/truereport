package com.truereport.masterdata.config;

import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueUpdateRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.ReorderCodesRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.RetireOptionValueRequest;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * O5-01 tenant-facing option-set API ({@code /api/v1/org/option-sets}).
 *
 * <p>Same service as the platform controller, different caller context: the
 * organisation always comes from the session (never the body), a tenant sees
 * platform-global sets plus its own organisation's sets, and it can only
 * write its own sets. The path sits under the authenticated-only
 * {@code /org/**} matcher, so the service ownership rules are the real
 * authorisation (mirroring the org branding/billing controllers).</p>
 */
@RestController
@RequestMapping("/api/v1/org/option-sets")
public class OrgOptionSetController {

    private final PlatformOptionSetService service;
    private final CurrentUserService currentUserService;

    public OrgOptionSetController(PlatformOptionSetService service,
                                  CurrentUserService currentUserService) {
        this.service = service;
        this.currentUserService = currentUserService;
    }

    @GetMapping
    public List<OptionSetDto> list(JwtAuthenticationToken authentication,
                                   @RequestParam(required = false) String issueFieldId) {
        return service.listForOrg(currentUserService.require(authentication), issueFieldId);
    }

    @GetMapping("/{id}")
    public OptionSetDto get(JwtAuthenticationToken authentication, @PathVariable String id) {
        return service.get(id, currentUserService.require(authentication));
    }

    @GetMapping("/{id}/values")
    public List<OptionValueDto> values(JwtAuthenticationToken authentication, @PathVariable String id) {
        return service.values(currentUserService.require(authentication), id);
    }

    /**
     * Creates a set owned by the caller's organisation - including the
     * duplicate-to-customize flow, which sends {@code copyOf} and lets the
     * backend mint the {@code _COPY} family code.
     * A global code collision still answers the same 409.
     */
    @PostMapping
    public ResponseEntity<OptionSetDto> create(JwtAuthenticationToken authentication,
                                               @RequestBody OptionSetRequest request,
                                               HttpServletRequest http) {
        return ResponseEntity.status(201).body(service.create(
                currentUserService.require(authentication), request, http));
    }

    @PutMapping("/{id}")
    public OptionSetDto update(JwtAuthenticationToken authentication, @PathVariable String id,
                               @RequestBody OptionSetRequest request, HttpServletRequest http) {
        return service.update(currentUserService.require(authentication), id, request, http);
    }

    @PostMapping("/{id}/retire")
    public OptionSetDto retire(JwtAuthenticationToken authentication, @PathVariable String id,
                               HttpServletRequest http) {
        return service.retire(currentUserService.require(authentication), id, http);
    }

    @PostMapping("/{id}/values")
    public ResponseEntity<OptionValueDto> addValue(JwtAuthenticationToken authentication,
                                                   @PathVariable String id,
                                                   @RequestBody OptionValueRequest request,
                                                   HttpServletRequest http) {
        return ResponseEntity.status(201).body(service.addValue(
                currentUserService.require(authentication), id, request, http));
    }

    @PutMapping("/{id}/values/{valueId}")
    public OptionValueDto updateValue(JwtAuthenticationToken authentication, @PathVariable String id,
                                      @PathVariable String valueId,
                                      @RequestBody OptionValueUpdateRequest request,
                                      HttpServletRequest http) {
        return service.updateValue(currentUserService.require(authentication), id, valueId, request, http);
    }

    @PostMapping("/{id}/values/{valueId}/retire")
    public OptionValueDto retireValue(JwtAuthenticationToken authentication, @PathVariable String id,
                                      @PathVariable String valueId,
                                      @RequestBody(required = false) RetireOptionValueRequest request,
                                      HttpServletRequest http) {
        return service.retireValue(currentUserService.require(authentication), id, valueId,
                request == null ? null : request.replacementCode(), http);
    }

    @PutMapping("/{id}/values/reorder")
    public List<OptionValueDto> reorderValues(JwtAuthenticationToken authentication,
                                              @PathVariable String id,
                                              @RequestBody ReorderCodesRequest request) {
        return service.reorderValues(currentUserService.require(authentication), id,
                request == null ? List.of() : request.orderedCodes());
    }
}
