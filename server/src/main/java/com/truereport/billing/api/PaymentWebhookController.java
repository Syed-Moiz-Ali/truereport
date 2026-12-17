package com.truereport.billing.api;

import com.truereport.billing.PaymentWebhookService;
import jakarta.annotation.security.PermitAll;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * M3-08 gateway webhook intake. Public by design (same as the delivery
 * webhook): the provider signature is the authentication, verified in
 * {@link PaymentWebhookService} before anything is stored. The security
 * matcher permits this path ahead of the OWNER+BILLING platform billing rule.
 */
@RestController
@RequestMapping("/api/v1/platform/billing/webhooks")
@PermitAll
public class PaymentWebhookController {

    private final PaymentWebhookService service;

    public PaymentWebhookController(PaymentWebhookService service) {
        this.service = service;
    }

    @PostMapping("/{provider}")
    public ResponseEntity<Void> webhook(@PathVariable String provider,
                                        @RequestHeader("X-Payment-Signature") String signature,
                                        @RequestBody String payload) {
        service.handle(provider, payload, signature);
        return ResponseEntity.ok().build();
    }
}
