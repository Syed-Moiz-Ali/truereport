package com.truereport.identity;

import com.truereport.identity.api.StaffDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.tenancy.WorkshopMembershipRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Objects;

@Service
public class StaffService {

    private final WorkshopMembershipRepository memberships;
    private final UserRepository users;
    private final com.truereport.jobs.WorkshopJobAdminService jobs;
    private final FieldAuditService audit;

    public StaffService(
            WorkshopMembershipRepository memberships,
            UserRepository users,
            com.truereport.jobs.WorkshopJobAdminService jobs,
            FieldAuditService audit) {
        this.memberships = memberships;
        this.users = users;
        this.jobs = jobs;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public List<StaffDto> staff(CurrentUser caller) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.forbidden();
        }
        var staffMemberships = memberships.findByWorkshopIdOrderByRoleAsc(caller.workshopId());
        var staffUsers =
                users
                        .findAllById(
                                staffMemberships.stream()
                                        .map(com.truereport.tenancy.WorkshopMembership::getUserId)
                                        .toList())
                        .stream()
                        .collect(
                                java.util.stream.Collectors.toMap(
                                        User::getId, java.util.function.Function.identity()));
        return staffMemberships.stream()
                .map(membership -> {
                    User user = staffUsers.get(membership.getUserId());
                    if (user == null) {
                        return null;
                    }
                    return new StaffDto(
                            user.getId(),
                            user.getDisplayName(),
                            maskEmail(user.getEmail()),
                            membership.getRole().name(),
                            membership.getStatus(),
                            membership.getCanCreateJobs());
                })
                .filter(Objects::nonNull)
                .toList();
    }

    @Transactional
    public StaffDto setTechnicianEnabled(
            CurrentUser caller, java.util.UUID technicianId, boolean enabled, String reason) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null)
            throw ApiException.forbidden();
        if (reason == null || reason.isBlank() || reason.trim().length() > 255)
            throw ApiException.unprocessable(
                    "REASON_REQUIRED", "Provide a reason of at most 255 characters");
        var membership =
                memberships
                        .lockForScheduling(caller.workshopId(), technicianId)
                        .filter(value ->
                                value.getRole() == com.truereport.tenancy.WorkshopRole.TECHNICIAN)
                        .orElseThrow(ApiException::notFound);
        User user = users.findById(technicianId).orElseThrow(ApiException::notFound);
        if (enabled && user.getStatus() != UserStatus.ACTIVE)
            throw ApiException.conflict(
                    "ACCOUNT_DISABLED",
                    "A platform administrator must reactivate the account first");
        String previous = membership.getStatus();
        membership.setStatus(enabled ? "ACTIVE" : "DISABLED");
        memberships.saveAndFlush(membership);
        if (!enabled)
            jobs.releaseDisabledAssignments(
                    caller, caller.workshopId().toString(), technicianId.toString(), reason.trim());
        audit.record(
                caller,
                enabled ? "TECHNICIAN_REACTIVATED" : "TECHNICIAN_DEACTIVATED",
                "USER",
                technicianId.toString(),
                null,
                java.util.Map.of("previousStatus", previous),
                reason.trim(),
                null,
                caller.organisationId(),
                caller.workshopId());
        return new StaffDto(
                user.getId(),
                user.getDisplayName(),
                maskEmail(user.getEmail()),
                membership.getRole().name(),
                membership.getStatus(),
                membership.getCanCreateJobs());
    }

    /**
     * JC-04: per-technician job-creation override. Null clears it back to
     * "inherit the branch switch"; TRUE/FALSE win over the branch value.
     */
    @Transactional
    public StaffDto setTechnicianCanCreateJobs(
            CurrentUser caller, java.util.UUID technicianId, Boolean canCreateJobs) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null)
            throw ApiException.forbidden();
        var membership =
                memberships
                        .lockForScheduling(caller.workshopId(), technicianId)
                        .filter(value ->
                                value.getRole() == com.truereport.tenancy.WorkshopRole.TECHNICIAN)
                        .orElseThrow(ApiException::notFound);
        User user = users.findById(technicianId).orElseThrow(ApiException::notFound);
        Boolean previous = membership.getCanCreateJobs();
        if (!Objects.equals(previous, canCreateJobs)) {
            membership.setCanCreateJobs(canCreateJobs);
            memberships.saveAndFlush(membership);
            audit.record(
                    caller,
                    "TECHNICIAN_CREATE_JOBS_UPDATED",
                    "USER",
                    technicianId.toString(),
                    java.util.Map.of("canCreateJobs", String.valueOf(previous)),
                    java.util.Map.of("canCreateJobs", String.valueOf(canCreateJobs)),
                    null,
                    null,
                    caller.organisationId(),
                    caller.workshopId());
        }
        return new StaffDto(
                user.getId(),
                user.getDisplayName(),
                maskEmail(user.getEmail()),
                membership.getRole().name(),
                membership.getStatus(),
                membership.getCanCreateJobs());
    }

    static String maskEmail(String email) {
        int at = email.indexOf('@');
        if (at <= 1) {
            return "***" + (at >= 0 ? email.substring(at) : "");
        }
        return email.charAt(0) + "***" + email.substring(at);
    }
}
