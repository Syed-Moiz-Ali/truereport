package com.truereport.jobs;

import com.truereport.jobs.api.WorkshopJobDtos.CreateJobRequest;
import com.truereport.jobs.api.WorkshopJobDtos.JobDto;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.idempotency.IdempotencyService;
import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@TestPropertySource(
        properties = {
            "DB_USER=truereport",
            "DB_PASSWORD=${DB_PASSWORD}",
            "JWT_SECRET=${JWT_SECRET}",
            "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
            "PUBLIC_BASE_URL=http://localhost:8090",
            "SPRING_PROFILES_ACTIVE=dev"
        })
class JobConcurrencyIntegrationTest {
    @Autowired WorkshopJobAdminService admin;
    @Autowired PlatformJobStore jobs;
    @Autowired JdbcTemplate jdbc;
    @Autowired IdempotencyService idempotency;
    @Autowired PlatformTransactionManager transactions;

    @Test
    void duplicateConcurrentRequestExecutesOneTransactionalAction() throws Exception {
        String actor = UUID.randomUUID().toString();
        String endpoint = "POST /qa/remediation-idempotency";
        var pool = Executors.newFixedThreadPool(2);
        var start = new CountDownLatch(1);
        var executions = new AtomicInteger();
        Callable<Integer> action =
                () -> {
                    start.await();
                    return new TransactionTemplate(transactions)
                            .execute(status -> {
                                var replay = idempotency.find(actor, endpoint, "same-request");
                                if (replay.isPresent()) return Integer.valueOf(replay.get().json());
                                int value = executions.incrementAndGet();
                                idempotency.store(actor, endpoint, "same-request", 200, value);
                                return value;
                            });
                };
        try {
            var first = pool.submit(action);
            var second = pool.submit(action);
            start.countDown();
            assertEquals(1, first.get(15, TimeUnit.SECONDS));
            assertEquals(1, second.get(15, TimeUnit.SECONDS));
            assertEquals(1, executions.get());
        } finally {
            pool.shutdownNow();
            jdbc.update("DELETE FROM platform_idempotency_keys WHERE actor_id=?", actor);
        }
    }

    @org.junit.jupiter.api.RepeatedTest(10)
    void concurrentBookingsCannotReserveTheSameTechnicianInterval() throws Exception {
        var membership =
                jdbc.queryForMap(
                        """
                        SELECT LOWER(BIN_TO_UUID(workshop_id)) AS workshop_id, LOWER(BIN_TO_UUID(user_id)) AS user_id
                        FROM workshop_memberships WHERE member_role='TECHNICIAN' AND status='ACTIVE' LIMIT 1
                        """);
        String workshop = membership.get("workshop_id").toString(),
                technician = membership.get("user_id").toString();
        CurrentUser caller =
                new CurrentUser(
                        UUID.randomUUID(),
                        "qa-concurrency@test",
                        "WORKSHOP_ADMIN",
                        UUID.fromString(workshop),
                        null);
        String template = jobs.availableTemplates(workshop).getFirst().versionId();
        // Keep this fixture clear of bookings left by interrupted earlier runs.
        var lastBooking = jdbc.queryForObject(
                "SELECT MAX(DATE_ADD(scheduled_at, INTERVAL COALESCE(duration_minutes, 0) MINUTE)) FROM platform_jobs WHERE workshop_id=? AND assigned_technician_id=?",
                java.time.LocalDateTime.class, workshop, technician);
        var earliest = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).plusDays(4);
        String appointment = (lastBooking != null && lastBooking.isAfter(earliest)
                ? lastBooking.plusDays(1) : earliest).toInstant(java.time.ZoneOffset.UTC).toString();
        CreateJobRequest request =
                new CreateJobRequest(
                        template,
                        "QA Concurrent Booking",
                        "+971500000178",
                        null,
                        "9BWZZZ377VT654322",
                        "Toyota",
                        "Yaris",
                        2022,
                        "QA-CONCURRENT",
                        100,
                        "KM",
                        "AUTOMATIC",
                        "PETROL",
                        "en",
                        appointment,
                        technician,
                        false,
                        60);
        var pool = Executors.newFixedThreadPool(2);
        var start = new CountDownLatch(1);
        var created = new java.util.concurrent.CopyOnWriteArrayList<String>();
        Callable<Boolean> action =
                () -> {
                    start.await();
                    try {
                        JobDto job = admin.create(caller, request, UUID.randomUUID().toString());
                        created.add(job.id());
                        return true;
                    } catch (ApiException conflict) {
                        assertEquals("TECHNICIAN_SCHEDULE_CONFLICT", conflict.code());
                        return false;
                    }
                };
        try {
            var first = pool.submit(action);
            var second = pool.submit(action);
            start.countDown();
            int successes =
                    (first.get(20, TimeUnit.SECONDS) ? 1 : 0)
                            + (second.get(20, TimeUnit.SECONDS) ? 1 : 0);
            assertEquals(1, successes);
            assertEquals(1, created.size());
        } finally {
            pool.shutdownNow();
            assertTrue(pool.awaitTermination(20, TimeUnit.SECONDS));
            for (String id : created) {
                jdbc.update(
                        "DELETE FROM platform_notifications WHERE payload_json LIKE ?",
                        "%" + id + "%");
                jdbc.update("DELETE FROM platform_outbox_events WHERE aggregate_id=?", id);
                jdbc.update("DELETE FROM platform_audit_events WHERE entity_id=?", id);
                jdbc.update("DELETE FROM platform_job_status_history WHERE job_id=?", id);
                jdbc.update("DELETE FROM platform_job_assignments WHERE job_id=?", id);
                jdbc.update("DELETE FROM platform_jobs WHERE id=?", id);
            }
            jdbc.update(
                    "DELETE FROM platform_idempotency_keys WHERE actor_id=?",
                    caller.userId().toString());
        }
    }
}
