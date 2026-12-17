package com.truereport.tenancy;

import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.api.WorkshopDto;
import com.truereport.tenancy.api.WorkshopSettingsDtos.WorkshopSettingsDto;
import com.truereport.tenancy.api.WorkshopSettingsDtos.WorkshopSettingsRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class WorkshopService {

    private final WorkshopRepository workshops;
    private final WorkshopMembershipRepository memberships;
    private final OrganisationLanguageService organisationLanguages;
    private final FieldAuditService audit;

    public WorkshopService(WorkshopRepository workshops,
                           WorkshopMembershipRepository memberships,
                           OrganisationLanguageService organisationLanguages,
                           FieldAuditService audit) {
        this.workshops = workshops;
        this.memberships = memberships;
        this.organisationLanguages = organisationLanguages;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public WorkshopDto getWorkshop(UUID workshopId, CurrentUser caller) {
        if (caller.isTechnician()) {
            throw ApiException.notFound();
        }
        if (!caller.isPlatformAdmin()
                && (caller.workshopId() == null || !caller.workshopId().equals(workshopId))) {
            // Neutral not-found so a Workshop Admin cannot probe another tenant.
            throw ApiException.notFound();
        }
        Workshop workshop = workshops.findById(workshopId).orElseThrow(ApiException::notFound);
        return toDto(workshop);
    }

    @Transactional(readOnly = true)
    public List<WorkshopDto> listForPlatform(CurrentUser caller) {
        if (!caller.isPlatformAdmin()) {
            throw ApiException.forbidden();
        }
        return workshops.findAllByOrderByNameAsc().stream().map(this::toDto).toList();
    }

    /**
     * JC-04: branch technician-creation switch, read from the caller's active
     * branch (session only).
     */
    @Transactional(readOnly = true)
    public WorkshopSettingsDto settings(CurrentUser caller) {
        return new WorkshopSettingsDto(requireManageableWorkshop(caller).isTechnicianCreateJobs());
    }

    /**
     * JC-04: update the branch switch. Null keeps the stored value; a real
     * change is audited with before/after.
     */
    @Transactional
    public WorkshopSettingsDto updateSettings(CurrentUser caller, WorkshopSettingsRequest request) {
        Workshop workshop = requireManageableWorkshop(caller);
        if (request != null && request.technicianCreateJobs() != null) {
            boolean before = workshop.isTechnicianCreateJobs();
            boolean after = request.technicianCreateJobs();
            if (before != after) {
                workshop.setTechnicianCreateJobs(after);
                workshops.save(workshop);
                audit.record(caller, "WORKSHOP_SETTINGS_UPDATED", "WORKSHOP",
                        workshop.getId().toString(),
                        Map.of("technicianCreateJobs", before),
                        Map.of("technicianCreateJobs", after), null, null);
            }
        }
        return new WorkshopSettingsDto(workshop.isTechnicianCreateJobs());
    }

    private Workshop requireManageableWorkshop(CurrentUser caller) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        return workshops.findById(caller.workshopId()).orElseThrow(ApiException::notFound);
    }

    private WorkshopDto toDto(Workshop workshop) {
        long count = memberships.countByWorkshopIdAndStatus(workshop.getId(), "ACTIVE");
        var languageScope = organisationLanguages.config(workshop.getOrganisationId());
        return new WorkshopDto(workshop.getId(), workshop.getName(), workshop.getStatus(),
                workshop.getContactEmail(), count, workshop.getTimezone(),
                languageScope.allowedLanguages(), languageScope.defaultLanguage());
    }
}
