package com.truereport.delivery.api;

import com.truereport.delivery.DeliveryService;
import com.truereport.shared.security.CurrentUserService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * FIX.4/IMP-47: delivery readiness for the workshop UI (channels,
 * allowlist counts, latest outcome; optional per-job recipient verdicts).
 */
@RestController
@RequestMapping("/api/v1/workshop/delivery")
@PreAuthorize("hasRole('WORKSHOP_ADMIN')")
public class DeliveryReadinessController {

    private final DeliveryService service;
    private final CurrentUserService currentUserService;

    public DeliveryReadinessController(DeliveryService service,
                                       CurrentUserService currentUserService) {
        this.service = service;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/readiness")
    public DeliveryReadinessDto readiness(JwtAuthenticationToken authentication,
                                          @RequestParam(required = false) UUID jobId) {
        return service.readiness(currentUserService.require(authentication), jobId);
    }
}
