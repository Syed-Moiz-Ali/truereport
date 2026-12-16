package com.truereport.jobs.api;

import com.truereport.jobs.LegacyJobsRetirement;
import com.truereport.jobs.WorkshopJobService;
import com.truereport.shared.security.CurrentUserService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * Read-only archive bridge for unmigrated {@code inspection_jobs} rows. The
 * workshop archive screen still reads these records; every other workshop job
 * path uses the clean platform job tables.
 *
 * <p>M2-05: every call is metered ({@link com.truereport.jobs.LegacyEndpointMetricsFilter})
 * and, once {@code truereport.legacy.jobs-retirement} is ON after the evidence
 * window, every endpoint here answers 410 {@code LEGACY_ENDPOINT_RETIRED}
 * via {@link LegacyJobsRetirement}. See {@code docs/qa/m2-05/LEGACY-RETIREMENT.md}.</p>
 */
// TODO(phase6): replaced once inspection_jobs rows are migrated or dropped.
@RestController
@RequestMapping("/api/v1/workshop/legacy/jobs")
@PreAuthorize("hasRole('WORKSHOP_ADMIN')")
public class WorkshopJobController {

    private final WorkshopJobService service;
    private final CurrentUserService currentUserService;
    private final LegacyJobsRetirement retirement;

    public WorkshopJobController(WorkshopJobService service, CurrentUserService currentUserService,
                                 LegacyJobsRetirement retirement) {
        this.service = service;
        this.currentUserService = currentUserService;
        this.retirement = retirement;
    }

    @GetMapping("/counts")
    @PreAuthorize("hasRole('WORKSHOP_ADMIN')")
    public JobCountsDto counts(JwtAuthenticationToken authentication) {
        retirement.rejectIfRetired();
        return service.counts(currentUserService.require(authentication));
    }

    @GetMapping
    public List<JobDto> list(JwtAuthenticationToken authentication,
                             @RequestParam(required = false) String search,
                             @RequestParam(required = false) String status) {
        retirement.rejectIfRetired();
        return service.list(currentUserService.require(authentication), search, status);
    }

    @GetMapping("/{id}/assignments")
    public List<JobAssignmentDto> assignments(JwtAuthenticationToken authentication,
                                               @PathVariable UUID id) {
        retirement.rejectIfRetired();
        return service.assignmentHistory(currentUserService.require(authentication), id);
    }
}
