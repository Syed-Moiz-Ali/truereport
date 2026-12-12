package com.truereport.tenancy;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface WorkshopMembershipRepository extends JpaRepository<WorkshopMembership, UUID> {
    Optional<WorkshopMembership> findFirstByUserIdAndStatusAndPrimaryTrue(UUID userId, String status);

    List<WorkshopMembership> findByUserIdAndStatus(UUID userId, String status);

    List<WorkshopMembership> findByWorkshopIdAndStatusOrderByRoleAsc(UUID workshopId, String status);

    List<WorkshopMembership> findByWorkshopIdOrderByRoleAsc(UUID workshopId);

    Optional<WorkshopMembership> findByWorkshopIdAndUserId(UUID workshopId, UUID userId);

    @org.springframework.data.jpa.repository.Lock(
            jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @org.springframework.data.jpa.repository.Query(
            "select m from WorkshopMembership m where m.workshopId=:workshopId and m.userId=:userId")
    Optional<WorkshopMembership> lockForScheduling(
            @org.springframework.data.repository.query.Param("workshopId") UUID workshopId,
            @org.springframework.data.repository.query.Param("userId") UUID userId);

    long countByWorkshopIdAndRoleAndStatus(UUID workshopId, WorkshopRole role, String status);

    long countByWorkshopIdAndStatus(UUID workshopId, String status);
}
