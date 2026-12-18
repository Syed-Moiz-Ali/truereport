package com.truereport.demo.api;

import com.truereport.demo.DemoOrgService;
import com.truereport.demo.DemoOrgService.DemoRefreshResult;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * M7-04 platform refresh action (M7-go-to-market §I "Demo-org badge +
 * refresh action"). Additive endpoint under the platform namespace: the
 * {@code /api/v1/platform/**} matcher plus this annotation restrict it to
 * PLATFORM_OWNER. The weekly scheduler is the primary path; this endpoint lets
 * an owner refresh on demand (the console UI is out of this card's scope).
 */
@RestController
@RequestMapping("/api/v1/platform/demo")
@PreAuthorize("hasRole('PLATFORM_OWNER')")
public class PlatformDemoController {

    private final DemoOrgService demo;
    private final CurrentUserService currentUserService;
    private final FieldAuditService audit;

    public PlatformDemoController(DemoOrgService demo, CurrentUserService currentUserService,
                                  FieldAuditService audit) {
        this.demo = demo;
        this.currentUserService = currentUserService;
        this.audit = audit;
    }

    @PostMapping("/refresh")
    public DemoRefreshResult refresh(JwtAuthenticationToken authentication,
                                     HttpServletRequest http) {
        CurrentUser actor = currentUserService.require(authentication);
        DemoRefreshResult result = demo.refresh();
        audit.record(actor, "DEMO_ORG_REFRESHED", "ORGANISATION", result.organisationId(),
                null, Map.of("jobs", result.jobs(), "reportVersions", result.reportVersions(),
                        "templates", result.templates()),
                "manual refresh", http);
        return result;
    }
}
