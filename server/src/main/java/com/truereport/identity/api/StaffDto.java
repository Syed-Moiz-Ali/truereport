package com.truereport.identity.api;

import java.util.UUID;

/**
 * Staff JSON shape. {@code canCreateJobs} is the JC-04 per-technician
 * job-creation override: null inherits the branch switch.
 */
public record StaffDto(UUID userId, String displayName, String emailMasked, String role,
                       String status, Boolean canCreateJobs) {
}
