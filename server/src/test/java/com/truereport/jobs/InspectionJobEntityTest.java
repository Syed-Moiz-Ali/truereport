package com.truereport.jobs;

import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * FULLTEST F2 (legacy jobs): InspectionJob entity lifecycle — constructor
 * status derivation, assign guards on terminal states, cancel/start/
 * ready/finalize transitions, and customer/vehicle updates.
 */
class InspectionJobEntityTest {

    private InspectionJob job(LocalDateTime scheduledAt) {
        return new InspectionJob(
                UUID.randomUUID(), "REF-1", UUID.randomUUID(), UUID.randomUUID(),
                "Owner", "+971500000000", "owner@test", "Toyota", "Yaris", 2022,
                "9BWZZZ377VT123456", "DXB-1", "FULL", scheduledAt);
    }

    @Test
    void constructorDerivesStatusFromSchedule() {
        InspectionJob unscheduled = job(null);
        assertEquals("DRAFT", unscheduled.getStatus());
        assertNull(unscheduled.getAssignedTechnicianId());
        assertNull(unscheduled.getStartedAt());
        assertNull(unscheduled.getReadyAt());
        assertNull(unscheduled.getFinalizedAt());
        assertNull(unscheduled.getCancelledAt());
        assertEquals("Owner", unscheduled.getCustomerName());
        assertEquals("9BWZZZ377VT123456", unscheduled.getVehicleVin());
        assertEquals(2022, unscheduled.getVehicleYear());

        InspectionJob scheduled = job(LocalDateTime.of(2030, 1, 1, 9, 0));
        assertEquals("SCHEDULED", scheduled.getStatus());
        assertEquals(LocalDateTime.of(2030, 1, 1, 9, 0), scheduled.getScheduledAt());
    }

    @Test
    void assignMovesToAssignedExceptOnTerminalStates() {
        UUID tech = UUID.randomUUID();
        InspectionJob job = job(null);
        job.assign(tech);
        assertEquals(tech, job.getAssignedTechnicianId());
        assertEquals("ASSIGNED", job.getStatus());

        InspectionJob finalized = job(null);
        finalized.finalizeInspection(UUID.randomUUID(), LocalDateTime.now(), new byte[32]);
        finalized.assign(tech);
        assertEquals(tech, finalized.getAssignedTechnicianId());
        assertEquals("FINALIZED", finalized.getStatus(), "finalized jobs keep their status");

        InspectionJob cancelled = job(null);
        cancelled.cancel(LocalDateTime.now(), "stop");
        cancelled.assign(tech);
        assertEquals("CANCELLED", cancelled.getStatus(), "cancelled jobs keep their status");
    }

    @Test
    void lifecycleTransitionsRecordTimestampsAndActors() {
        InspectionJob job = job(null);
        LocalDateTime start = LocalDateTime.of(2026, 12, 1, 10, 0);
        job.start(start);
        assertEquals("IN_PROGRESS", job.getStatus());
        assertEquals(start, job.getStartedAt());

        LocalDateTime ready = start.plusHours(2);
        job.markReady(ready);
        assertEquals("READY_TO_FINALIZE", job.getStatus());
        assertEquals(ready, job.getReadyAt());

        UUID actor = UUID.randomUUID();
        LocalDateTime finalizedAt = ready.plusMinutes(30);
        byte[] hash = new byte[32];
        hash[0] = 7;
        job.finalizeInspection(actor, finalizedAt, hash);
        assertEquals("FINALIZED", job.getStatus());
        assertEquals(actor, job.getFinalizedBy());
        assertEquals(finalizedAt, job.getFinalizedAt());
        assertArrayEquals(hash, job.getFinalizationKeyHash());
    }

    @Test
    void cancelAndUpdates() {
        InspectionJob job = job(null);
        LocalDateTime at = LocalDateTime.of(2026, 12, 2, 8, 30);
        job.cancel(at, "customer withdrew");
        assertEquals("CANCELLED", job.getStatus());
        assertEquals(at, job.getCancelledAt());
        assertEquals("customer withdrew", job.getCancelReason());

        job.updateCustomer("New Owner", "+971511111111", "new@test");
        assertEquals("New Owner", job.getCustomerName());
        assertEquals("+971511111111", job.getCustomerPhone());
        assertEquals("new@test", job.getCustomerEmail());

        job.updateVehicle("Nissan", "Patrol", 2023, "VINNEW", "DXB-9", 77000, "KM");
        assertEquals("Nissan", job.getVehicleMake());
        assertEquals("Patrol", job.getVehicleModel());
        assertEquals(2023, job.getVehicleYear());
        assertEquals("VINNEW", job.getVehicleVin());
        assertEquals("DXB-9", job.getVehiclePlate());
        assertEquals(77000, job.getOdometerValue());
        assertEquals("KM", job.getOdometerUnit());

        job.setStatus("SCHEDULED");
        assertEquals("SCHEDULED", job.getStatus());
        UUID tech = UUID.randomUUID();
        job.setAssignedTechnicianId(tech);
        assertEquals(tech, job.getAssignedTechnicianId());
        job.setVehicleType("SUV");
        assertEquals("SUV", job.getVehicleType());
    }
}
