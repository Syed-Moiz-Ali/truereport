package com.truereport.webhook.api;

import com.truereport.shared.security.CurrentUserService;
import com.truereport.webhook.WebhookService;
import com.truereport.webhook.api.WebhookDtos.CreateWebhookRequest;
import com.truereport.webhook.api.WebhookDtos.CreatedWebhookDto;
import com.truereport.webhook.api.WebhookDtos.WebhookDeliveryPageDto;
import com.truereport.webhook.api.WebhookDtos.WebhookDto;
import com.truereport.webhook.api.WebhookDtos.WebhookTestResultDto;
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
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * M5-04 organisation outbound webhooks (M5-enterprise §F/§J).
 *
 * <p>Lives under the authenticated-only {@code /org/**} matcher; the M2-02 org
 * permission gate in {@link WebhookService} is the real authorisation
 * ({@code WEBHOOKS_MANAGE}: ORG_OWNER/ORG_ADMIN only). The organisation always
 * comes from the caller's session, never from the request. API keys cannot
 * call this group (the key filter maps only its scope paths).
 *
 * <p>POST returns the signing secret exactly once; GET never does. DELETE is
 * a deactivation that keeps the delivery history readable.
 */
@RestController
@RequestMapping("/api/v1/org/webhooks")
public class OrgWebhookController {

    private final WebhookService webhooks;
    private final CurrentUserService currentUserService;

    public OrgWebhookController(WebhookService webhooks, CurrentUserService currentUserService) {
        this.webhooks = webhooks;
        this.currentUserService = currentUserService;
    }

    @PostMapping
    public ResponseEntity<CreatedWebhookDto> create(JwtAuthenticationToken authentication,
                                                    @Valid @RequestBody CreateWebhookRequest request,
                                                    HttpServletRequest http) {
        return ResponseEntity.status(HttpStatus.CREATED).body(webhooks.create(
                currentUserService.require(authentication), request, http));
    }

    @GetMapping
    public List<WebhookDto> list(JwtAuthenticationToken authentication) {
        return webhooks.list(currentUserService.require(authentication));
    }

    /** DELETE = deactivate; deliveries and history stay readable. */
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(JwtAuthenticationToken authentication,
                                      @PathVariable UUID id,
                                      HttpServletRequest http) {
        webhooks.deactivate(currentUserService.require(authentication), id, http);
        return ResponseEntity.noContent().build();
    }

    /** Sends one signed PING and returns the attempt outcome. */
    @PostMapping("/{id}/test")
    public WebhookTestResultDto test(JwtAuthenticationToken authentication,
                                    @PathVariable UUID id,
                                    HttpServletRequest http) {
        return webhooks.test(currentUserService.require(authentication), id, http);
    }

    @GetMapping("/{id}/deliveries")
    public WebhookDeliveryPageDto deliveries(JwtAuthenticationToken authentication,
                                            @PathVariable UUID id,
                                            @RequestParam(defaultValue = "0") int page,
                                            @RequestParam(defaultValue = "20") int size) {
        return webhooks.deliveries(currentUserService.require(authentication), id, page, size);
    }
}
