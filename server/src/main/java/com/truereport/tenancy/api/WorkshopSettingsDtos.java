package com.truereport.tenancy.api;

/**
 * JC-04 workshop-owned creation settings. {@code technicianCreateJobs} is the
 * branch switch; a technician's membership override is handled by the staff
 * endpoints.
 */
public final class WorkshopSettingsDtos {

    private WorkshopSettingsDtos() {
    }

    public record WorkshopSettingsDto(boolean technicianCreateJobs) {
    }

    /** Null keeps the stored value (partial update). */
    public record WorkshopSettingsRequest(Boolean technicianCreateJobs) {
    }
}
