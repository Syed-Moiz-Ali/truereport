package com.truereport.identity.api;

import com.truereport.identity.ApiKeyService;
import com.truereport.identity.api.ApiKeyDtos.ApiKeyDto;
import com.truereport.identity.api.ApiKeyDtos.CreateApiKeyRequest;
import com.truereport.identity.api.ApiKeyDtos.CreatedApiKeyDto;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * M5-02 organisation API key management (M5-enterprise §F/§J).
 *
 * <p>Lives under the authenticated-only {@code /org/**} matcher, so the M2-02
 * org permission gate in {@link ApiKeyService} is the real authorisation:
 * ORG_OWNER/ORG_ADMIN manage, AREA_MANAGER and branch roles are refused.
 * The organisation always comes from the caller's session, never from the
 * request. API keys themselves can never call this group: the API key filter
 * denies every path that is not scope-mapped.
 *
 * <p>POST returns the raw secret exactly once ({@code secret}); GET only ever
 * returns the display prefix and metadata.
 */
@RestController
@RequestMapping("/api/v1/org/api-keys")
public class OrgApiKeyController {

    private final ApiKeyService apiKeys;
    private final CurrentUserService currentUserService;

    public OrgApiKeyController(ApiKeyService apiKeys, CurrentUserService currentUserService) {
        this.apiKeys = apiKeys;
        this.currentUserService = currentUserService;
    }

    @PostMapping
    public ResponseEntity<CreatedApiKeyDto> create(JwtAuthenticationToken authentication,
                                                  @Valid @RequestBody CreateApiKeyRequest request,
                                                  HttpServletRequest http) {
        return ResponseEntity.status(HttpStatus.CREATED).body(apiKeys.create(
                currentUserService.require(authentication), request, http));
    }

    @GetMapping
    public List<ApiKeyDto> list(JwtAuthenticationToken authentication) {
        return apiKeys.list(currentUserService.require(authentication));
    }

    /** DELETE = revoke; the row is kept so the prefix stays auditable. */
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(JwtAuthenticationToken authentication,
                                      @PathVariable UUID id,
                                      HttpServletRequest http) {
        apiKeys.revoke(currentUserService.require(authentication), id, http);
        return ResponseEntity.noContent().build();
    }

    /** Explicit revoke action (§F) - idempotent, returns the revoked metadata. */
    @PostMapping("/{id}/revoke")
    public ApiKeyDto revoke(JwtAuthenticationToken authentication,
                            @PathVariable UUID id,
                            HttpServletRequest http) {
        return apiKeys.revoke(currentUserService.require(authentication), id, http);
    }
}
