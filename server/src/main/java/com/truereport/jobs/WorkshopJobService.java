package com.truereport.jobs;

import com.truereport.identity.User;
import com.truereport.identity.UserRepository;
import com.truereport.jobs.api.JobAssignmentDto;
import com.truereport.jobs.api.JobCountsDto;
import com.truereport.jobs.api.JobDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.time.InstantTimes;
import com.truereport.templates.TemplateVersionInfo;
import com.truereport.templates.WorkshopTemplateService;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import static com.truereport.shared.time.WallClockTimes.DUBAI;

@Service
public class WorkshopJobService {

    private static final Set<String> STATUSES = Set.of(
            "DRAFT", "SCHEDULED", "ASSIGNED", "IN_PROGRESS",
            "READY_TO_FINALIZE", "FINALIZED", "CANCELLED");


    private final InspectionJobRepository jobs;
    private final JobAssignmentRepository assignments;
    private final UserRepository users;
    private final WorkshopTemplateService templates;

    public WorkshopJobService(
            InspectionJobRepository jobs,
            JobAssignmentRepository assignments,
            UserRepository users,
            WorkshopTemplateService templates) {
        this.jobs = jobs;
        this.assignments = assignments;
        this.users = users;
        this.templates = templates;
    }

    @Transactional(readOnly = true)
    public List<JobDto> list(CurrentUser caller, String search, String status) {
        UUID workshopId = requireWorkshopAdmin(caller);
        String query = search == null ? "" : search.trim().toLowerCase();
        String filter = validateStatus(status);
        return jobs.findByWorkshopIdOrderByCreatedAtDesc(workshopId).stream()
                .filter(job -> filter.isEmpty() || job.getStatus().equals(filter))
                .filter(job -> matches(job, query))
                .map(job -> dto(job, caller))
                .toList();
    }

    @Transactional(readOnly = true)
    public JobCountsDto counts(CurrentUser caller) {
        UUID workshopId = requireWorkshopAdmin(caller);
        List<InspectionJob> all = jobs.findByWorkshopIdOrderByCreatedAtDesc(workshopId);
        long draft = 0;
        long scheduled = 0;
        long assigned = 0;
        long inProgress = 0;
        long readyToFinalize = 0;
        long finalized = 0;
        long finalizedToday = 0;
        long cancelled = 0;
        LocalDate todayDubai = LocalDate.now(DUBAI);
        for (InspectionJob job : all) {
            switch (job.getStatus()) {
                case "DRAFT" -> draft++;
                case "SCHEDULED" -> scheduled++;
                case "ASSIGNED" -> assigned++;
                case "IN_PROGRESS" -> inProgress++;
                case "READY_TO_FINALIZE" -> readyToFinalize++;
                case "FINALIZED" -> {
                    finalized++;
                    if (job.getFinalizedAt() != null
                            && job.getFinalizedAt().atOffset(ZoneOffset.UTC)
                                    .atZoneSameInstant(DUBAI).toLocalDate().equals(todayDubai)) {
                        finalizedToday++;
                    }
                }
                case "CANCELLED" -> cancelled++;
                default -> {
                }
            }
        }
        return new JobCountsDto(draft, scheduled, draft + scheduled, assigned, inProgress,
                readyToFinalize, finalized, finalizedToday, cancelled, all.size());
    }

    @Transactional(readOnly = true)
    public List<JobAssignmentDto> assignmentHistory(CurrentUser caller, UUID jobId) {
        UUID workshopId = requireWorkshopAdmin(caller);
        requireJob(workshopId, jobId);
        return assignments.findByJobIdOrderByAssignedAtDesc(jobId).stream()
                .map(value -> new JobAssignmentDto(value.getId(), value.getTechnicianId(),
                        value.getAssignedBy(), fmt(value.getAssignedAt()),
                        fmt(value.getUnassignedAt()),
                        value.getReason()))
                .toList();
    }

    private InspectionJob requireJob(UUID workshopId, UUID jobId) {
        return jobs.findByIdAndWorkshopId(jobId, workshopId).orElseThrow(ApiException::notFound);
    }

    private UUID requireWorkshopAdmin(CurrentUser caller) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.notFound();
        }
        return caller.workshopId();
    }

    private String validateStatus(String status) {
        String value = status == null ? "" : status.trim().toUpperCase();
        if (!value.isEmpty() && !STATUSES.contains(value)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_FILTER",
                    "error.filter.invalid", "Invalid job status filter");
        }
        return value;
    }

    private boolean matches(InspectionJob job, String query) {
        return query.isEmpty()
                || contains(job.getReference(), query)
                || contains(job.getCustomerName(), query)
                || contains(job.getCustomerPhone(), query)
                || contains(job.getCustomerEmail(), query)
                || contains(job.getVehicleMake(), query)
                || contains(job.getVehicleModel(), query)
                || contains(job.getVehicleVin(), query)
                || contains(job.getVehiclePlate(), query);
    }

    private static String fmt(LocalDateTime value) {
        String formatted = InstantTimes.formatUtc(value);
        return formatted == null ? "" : formatted;
    }

    public JobDto dto(InspectionJob job, CurrentUser caller) {
        String technicianName = job.getAssignedTechnicianId() == null ? null
                : users.findById(job.getAssignedTechnicianId())
                        .map(User::getDisplayName).orElse(null);
        TemplateVersionInfo template = null;
        try {
            template = templates.versionInfo(job.getWorkshopId(), caller.organisationId(),
                    job.getTemplateVersionId());
        } catch (ApiException ignored) {
            // The job remains readable even if its template version is later retired.
        }
        return new JobDto(job.getId(), job.getReference(), job.getStatus(), job.getVersion(),
                job.getTemplateVersionId(), template == null ? "" : template.templateName(),
                template == null ? null : template.versionNo(),
                job.getAssignedTechnicianId(), technicianName,
                fmt(job.getScheduledAt()),
                job.getCustomerName(), job.getCustomerPhone(), job.getCustomerEmail(),
                job.getVehicleMake(), job.getVehicleModel(), job.getVehicleYear(),
                job.getVehicleVin(), job.getVehiclePlate(), job.getVehicleType(),
                job.getOdometerValue(), job.getOdometerUnit(), job.getScope(),
                fmt(job.getStartedAt()),
                fmt(job.getReadyAt()),
                fmt(job.getFinalizedAt()),
                fmt(job.getCreatedAt()),
                fmt(job.getUpdatedAt()));
    }

    private boolean contains(String value, String query) {
        return value != null && value.toLowerCase().contains(query);
    }

}
