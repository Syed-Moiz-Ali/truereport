package com.truereport.media;

import com.truereport.media.api.VehiclePhotoDtos.VehiclePhotoInitRequest;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PiiCipher;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (evidence upload): VehiclePhotoService state machine —
 * init validation, upload size/sha guards, complete idempotency, content
 * retrieval, replacement on re-init, delete — plus caller scoping
 * (assigned technician only, writable states only).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.MOCK)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class VehiclePhotoCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private VehiclePhotoService service;
    @Autowired
    private PiiCipher pii;

    private final List<String> jobIds = new ArrayList<>();
    private String workshopAId;
    private UUID techAId;

    private void setupIds() {
        if (workshopAId != null) {
            return;
        }
        String hex = jdbc.queryForObject(
                "SELECT HEX(id) FROM workshops WHERE name = 'Workshop A'", String.class);
        workshopAId = dash(hex);
        Object tid = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = 'tech.a@truereport.test'", Object.class);
        techAId = tid instanceof byte[] b
                ? new UUID(java.nio.ByteBuffer.wrap(b).getLong(), java.nio.ByteBuffer.wrap(b).getLong(8))
                : UUID.fromString(String.valueOf(tid));
    }

    private static String dash(String hex) {
        return hex.substring(0, 8) + "-" + hex.substring(8, 12) + "-" + hex.substring(12, 16)
                + "-" + hex.substring(16, 20) + "-" + hex.substring(20);
    }

    private String insertJob(String suffix) {
        setupIds();
        String templateVersion = jdbc.queryForObject(
                "SELECT id FROM platform_template_versions LIMIT 1", String.class);
        String job = UUID.randomUUID().toString();
        jdbc.update("""
                INSERT INTO platform_jobs
                (id, workshop_id, reference, status, review_status, publication_status,
                 template_version_id, assigned_technician_id, customer_name, customer_email,
                 customer_phone, vehicle_vin, vehicle_make, vehicle_model, vehicle_year,
                 vehicle_plate, odometer_value, odometer_unit, transmission, fuel_type,
                 consent_granted, assignment_status, created_by, created_at, updated_at, organisation_id)
                VALUES (?, ?, ?, 'ASSIGNED', 'NOT_SUBMITTED', 'UNPUBLISHED', ?, ?, ?, ?, ?, ?,
                        'Toyota', 'Yaris', 2022, ?, 100, 'KM', 'AUTOMATIC', 'PETROL', TRUE,
                        'ACCEPTED', ?, UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 'qa-organisation')
                """,
                job,
                workshopAId,
                "FX4V" + suffix + RUN,
                templateVersion,
                techAId.toString(),
                pii.encrypt("Photo Owner"),
                pii.encrypt("owner@truereport.test"),
                pii.encrypt("+971500000001"),
                pii.encrypt("9BWZZZ377VT123456"),
                pii.encrypt("TEST"),
                UUID.randomUUID().toString());
        jobIds.add(job);
        return job;
    }

    private CurrentUser tech() {
        setupIds();
        return new CurrentUser(techAId, "tech.a@truereport.test", "TECHNICIAN",
                UUID.fromString(workshopAId), null);
    }

    private CurrentUser workshopAdmin() {
        setupIds();
        Object wid = jdbc.queryForObject(
                "SELECT id FROM users WHERE email_normalized = 'admin.a@truereport.test'", Object.class);
        UUID adminId = wid instanceof byte[] b
                ? new UUID(java.nio.ByteBuffer.wrap(b).getLong(), java.nio.ByteBuffer.wrap(b).getLong(8))
                : UUID.fromString(String.valueOf(wid));
        return new CurrentUser(adminId, "admin.a@truereport.test", "WORKSHOP_ADMIN",
                UUID.fromString(workshopAId), null);
    }

    private static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private VehiclePhotoInitRequest initRequest(byte[] content, String mime) {
        return new VehiclePhotoInitRequest(mime, (long) content.length, sha256(content),
                LocalDateTime.now().toString(), "CAMERA", "fulltest-device");
    }

    private ApiException thrown(Runnable action) {
        return org.junit.jupiter.api.Assertions.assertThrows(ApiException.class, action::run);
    }

    @Test
    void initValidatesMimeSizeHashAndCaptureTime() {
        String jobId = insertJob("-VAL");
        byte[] content = "fake-jpeg-bytes".getBytes(StandardCharsets.UTF_8);

        assertEquals(HttpStatus.FORBIDDEN,
                thrown(() -> service.init(workshopAdmin(), jobId, initRequest(content, "image/jpeg"))).status());
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.init(tech(), jobId, initRequest(content, "image/gif"))).code());
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.init(tech(), jobId, new VehiclePhotoInitRequest(
                        "image/jpeg", 0L, sha256(content), LocalDateTime.now().toString(), "CAMERA", "d"))).code());
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.init(tech(), jobId, new VehiclePhotoInitRequest(
                        "image/jpeg", VehiclePhotoService.MAX_BYTES + 1, sha256(content),
                        LocalDateTime.now().toString(), "CAMERA", "d"))).code());
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.init(tech(), jobId, new VehiclePhotoInitRequest(
                        "image/jpeg", (long) content.length, "not-hex",
                        LocalDateTime.now().toString(), "CAMERA", "d"))).code());
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.init(tech(), jobId, new VehiclePhotoInitRequest(
                        "image/jpeg", (long) content.length, sha256(content),
                        "not-a-date", "CAMERA", "d"))).code());

        // Unassigned technician cannot touch the job.
        CurrentUser stranger = new CurrentUser(UUID.randomUUID(), "x@truereport.test",
                "TECHNICIAN", UUID.fromString(workshopAId), null);
        assertEquals(HttpStatus.NOT_FOUND,
                thrown(() -> service.init(stranger, jobId, initRequest(content, "image/jpeg"))).status());
    }

    @Test
    void uploadCompleteContentAndDeleteLifecycle() {
        String jobId = insertJob("-LIF");
        byte[] content = "fake-jpeg-bytes-for-vehicle".getBytes(StandardCharsets.UTF_8);

        var init = service.init(tech(), jobId, initRequest(content, "image/jpeg"));
        assertEquals("PENDING_UPLOAD", init.status());
        assertFalse(service.hasUsablePhoto(jobId));

        // Complete before upload → 409 state invalid.
        ApiException early = thrown(() -> service.complete(tech(), jobId, init.id()));
        assertEquals(HttpStatus.CONFLICT, early.status());
        assertEquals("VEHICLE_PHOTO_STATE_INVALID", early.code());

        // Wrong size → 422; right size wrong bytes → 422 corrupt.
        assertEquals("VEHICLE_PHOTO_INVALID", thrown(() ->
                service.upload(tech(), jobId, init.id(), "short".getBytes(StandardCharsets.UTF_8))).code());
        byte[] wrongBytes = "fake-jpeg-bytes-for-vehiclX".getBytes(StandardCharsets.UTF_8);
        assertEquals(content.length, wrongBytes.length);
        assertEquals("VEHICLE_PHOTO_CORRUPT", thrown(() ->
                service.upload(tech(), jobId, init.id(), wrongBytes)).code());

        var uploaded = service.upload(tech(), jobId, init.id(), content);
        assertEquals("UPLOADED", uploaded.status());
        assertTrue(service.hasUsablePhoto(jobId));

        var ready = service.complete(tech(), jobId, init.id());
        assertEquals("READY", ready.status());
        assertEquals("READY", service.complete(tech(), jobId, init.id()).status(),
                "complete is idempotent once ready");

        ApiException lateUpload = thrown(() -> service.upload(tech(), jobId, init.id(), content));
        assertEquals("VEHICLE_PHOTO_STATE_INVALID", lateUpload.code());

        var fetched = service.get(tech(), jobId);
        assertTrue(fetched.isPresent());
        assertEquals("READY", fetched.get().status());
        var body = service.content(tech(), jobId);
        assertTrue(body.isPresent());
        assertArrayEquals(content, body.get().bytes());
        assertEquals("image/jpeg", body.get().mime());

        // Re-init replaces the previous photo.
        byte[] second = "second-photo-bytes-123456".getBytes(StandardCharsets.UTF_8);
        var init2 = service.init(tech(), jobId, initRequest(second, "image/png"));
        assertNotNull(init2.id());
        assertEquals(init2.id(), service.get(tech(), jobId).orElseThrow().id());
        assertFalse(service.hasUsablePhoto(jobId), "replacement starts unusable until uploaded");

        service.delete(tech(), jobId);
        assertTrue(service.get(tech(), jobId).isEmpty());
        assertFalse(service.hasUsablePhoto(jobId));
        service.delete(tech(), jobId); // idempotent no-op
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String jobId : jobIds) {
                    jdbc.update("DELETE FROM platform_job_media WHERE job_id = ?", jobId);
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
