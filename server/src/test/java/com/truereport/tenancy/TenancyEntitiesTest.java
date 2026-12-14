package com.truereport.tenancy;

import org.junit.jupiter.api.Test;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Arrays;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (tenancy entities): Invitation lifecycle (accept/revoke/<br>
 * isPending window incl. the exact-expiry boundary), Workshop and
 * WorkshopMembership accessors, and ensureId idempotence.
 */
class TenancyEntitiesTest {

    private static Invitation invitation(LocalDateTime expiresAt) {
        return new Invitation(
                UUID.randomUUID(), UUID.randomUUID(), "tech@truereport.test",
                WorkshopRole.TECHNICIAN, new byte[]{1, 2, 3}, expiresAt, UUID.randomUUID());
    }

    @Test
    void invitationDefaultsAndAccessors() {
        LocalDateTime now = LocalDateTime.of(2026, 1, 1, 12, 0);
        UUID workshopId = UUID.randomUUID();
        UUID userId = UUID.randomUUID();
        UUID createdBy = UUID.randomUUID();
        Invitation invitation = new Invitation(workshopId, userId, "a@b.test",
                WorkshopRole.WORKSHOP_ADMIN, new byte[]{9}, now.plusDays(1), createdBy);

        assertEquals(workshopId, invitation.getWorkshopId());
        assertEquals(userId, invitation.getUserId());
        assertEquals("a@b.test", invitation.getEmailNormalized());
        assertEquals(WorkshopRole.WORKSHOP_ADMIN, invitation.getRole());
        assertArrayEquals(new byte[]{9}, invitation.getTokenHash());
        assertEquals(InvitationStatus.PENDING, invitation.getStatus());
        assertEquals(now.plusDays(1), invitation.getExpiresAt());
        assertNull(invitation.getAcceptedAt());
        assertEquals(createdBy, invitation.getCreatedBy());
        assertNull(invitation.getId());
    }

    @Test
    void invitationPendingWindowBranches() {
        LocalDateTime now = LocalDateTime.of(2026, 1, 1, 12, 0);
        Invitation fresh = invitation(now.plusSeconds(1));
        assertTrue(fresh.isPending(now), "pending and not yet expired");

        Invitation expired = invitation(now.minusSeconds(1));
        assertFalse(expired.isPending(now), "pending but past expiry");

        Invitation boundary = invitation(now);
        assertFalse(boundary.isPending(now), "expiry must be strictly after now");

        fresh.accept(now.plusMinutes(5));
        assertEquals(InvitationStatus.ACCEPTED, fresh.getStatus());
        assertEquals(now.plusMinutes(5), fresh.getAcceptedAt());
        assertFalse(fresh.isPending(now), "accepted is no longer pending");
    }

    @Test
    void invitationRevokeAndEnsureId() {
        Invitation invitation = invitation(LocalDateTime.now().plusDays(1));
        invitation.revoke();
        assertEquals(InvitationStatus.REVOKED, invitation.getStatus());
        assertFalse(invitation.isPending(LocalDateTime.now()));

        invitation.ensureId();
        UUID id = invitation.getId();
        assertNotNull(id);
        invitation.ensureId();
        assertEquals(id, invitation.getId(), "ensureId must not replace an existing id");
    }

    @Test
    void workshopAccessorsAndDefaults() {
        Workshop workshop = new Workshop("Alpha");
        assertEquals("Alpha", workshop.getName());
        assertEquals("ACTIVE", workshop.getStatus());
        assertEquals("Asia/Dubai", workshop.getTimezone());
        assertNull(workshop.getBranchName());
        assertNull(workshop.getContactEmail());

        workshop.setName("Beta");
        workshop.setStatus("DISABLED");
        workshop.setBranchName("Main");
        workshop.setContactEmail("ops@beta.test");
        assertEquals("Beta", workshop.getName());
        assertEquals("DISABLED", workshop.getStatus());
        assertEquals("Main", workshop.getBranchName());
        assertEquals("ops@beta.test", workshop.getContactEmail());

        workshop.ensureId();
        assertNotNull(workshop.getId());
        UUID id = workshop.getId();
        workshop.ensureId();
        assertEquals(id, workshop.getId());
    }

    @Test
    void membershipAccessors() {
        UUID workshopId = UUID.randomUUID();
        UUID userId = UUID.randomUUID();
        WorkshopMembership membership = new WorkshopMembership(
                workshopId, userId, WorkshopRole.TECHNICIAN, true);
        assertEquals(workshopId, membership.getWorkshopId());
        assertEquals(userId, membership.getUserId());
        assertEquals(WorkshopRole.TECHNICIAN, membership.getRole());
        assertEquals("ACTIVE", membership.getStatus());
        assertTrue(membership.isPrimary());

        UUID otherWorkshop = UUID.randomUUID();
        membership.setWorkshopId(otherWorkshop);
        membership.setStatus("DISABLED");
        membership.setPrimary(false);
        assertEquals(otherWorkshop, membership.getWorkshopId());
        assertEquals("DISABLED", membership.getStatus());
        assertFalse(membership.isPrimary());

        membership.ensureId();
        assertNotNull(membership.getId());
    }

    @Test
    void enumsAndProperties() {
        assertEquals(2, WorkshopRole.values().length);
        assertTrue(Arrays.stream(WorkshopRole.values())
                .anyMatch(role -> role == WorkshopRole.WORKSHOP_ADMIN));
        assertEquals(4, InvitationStatus.values().length);
        assertEquals(InvitationStatus.EXPIRED, InvitationStatus.valueOf("EXPIRED"));

        InvitationProperties properties = new InvitationProperties(Duration.ofHours(72));
        assertEquals(Duration.ofHours(72), properties.ttl());
    }
}
