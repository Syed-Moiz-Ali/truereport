package com.truereport.shared.outbox;

import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.List;

/**
 * M5-04 outbox access. The fan-out worker claims the oldest due PENDING row
 * with a pessimistic row lock ({@code FOR UPDATE} + LIMIT) inside its own
 * transaction: a crash rolls the claim back, so no PROCESSING row is ever
 * orphaned (worker leases are M6-05).
 */
public interface OutboxEventRepository extends JpaRepository<OutboxEvent, String> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from OutboxEvent e"
            + " where e.status = 'PENDING' and e.availableAt <= :now"
            + " order by e.createdAt asc, e.id asc")
    List<OutboxEvent> findPendingForUpdate(@Param("now") LocalDateTime now, Pageable page);

    List<OutboxEvent> findByAggregateIdOrderByCreatedAtAsc(String aggregateId);

    long countByStatus(String status);
}
