package com.truereport.media;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (media): VehiclePhotoController/Service over HTTP — init
 * validation matrix, replace-on-reinit, upload size/hash/state guards,
 * complete idempotency, content serving, delete lifecycle, and
 * role/workshop scoping.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class VehiclePhotoHttpCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String PW = "Fx4Test#Admin1234";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private com.truereport.shared.storage.ObjectStorage storage;

    @LocalServerPort
    private int port;

    private RestClient client;
    private final List<String> createdUserEmails = new ArrayList<>();
    private final List<String> jobIds = new ArrayList<>();
    private String admTok;
    private String techTok;
    private String jobId;

    private RestClient client() {
        if (client == null) {
            client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        }
        return client;
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_OCTET_STREAM);
            case "DELETE" -> client().delete().uri(path);
            default -> throw new IllegalArgumentException(method);
        };
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        var spec = body == null ? req : ((RestClient.RequestBodySpec) req).body(body);
        return spec.retrieve().toEntity(String.class);
    }

    private JsonNode json(String method, String path, String token, Object body) {
        return read(raw(method, path, token, body).getBody());
    }

    private JsonNode json(String method, String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        return read(req.body(body).retrieve().body(String.class));
    }

    private void expectFail(String code, int status, Runnable action) {
        try {
            action.run();
            fail("expected " + status + " " + code);
        } catch (HttpClientErrorException e) {
            assertEquals(status, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(code), e.getResponseBodyAsString());
        }
    }

    private String login(String email, String password) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", password)).get("accessToken").asText();
    }

    private byte[] jpeg(int seed) throws Exception {
        BufferedImage img = new BufferedImage(640, 480, BufferedImage.TYPE_INT_RGB);
        for (int x = 0; x < 640; x += 64) {
            img.setRGB(x, seed % 480, (seed * 31 + x) | 0x0B6B4F);
        }
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(img, "jpg", out);
        return out.toByteArray();
    }

    private String sha(byte[] b) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(b));
    }

    private Map<String, Object> initBody(byte[] blob) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("mime", "image/jpeg");
        body.put("bytes", blob.length);
        body.put("sha256", shaSafe(blob));
        body.put("capturedAt", java.time.Instant.now().toString());
        body.put("captureSource", "CAMERA");
        return body;
    }

    private String shaSafe(byte[] blob) {
        try {
            return sha(blob);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private String base() {
        return "/api/v1/technician/jobs/" + jobId + "/vehicle-photo";
    }

    @BeforeEach
    void setUp() {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 6);
        String adminEmail = "qa.fx4v.admin." + RUN + suffix + "@truereport.test";
        String techEmail = "qa.fx4v.tech." + RUN + suffix + "@truereport.test";
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : json("GET", "/api/v1/platform/workshops", platTok, null)) {
            if (w.get("name").asText().equals("Workshop B")) {
                workshopId = w.get("id").asText();
            }
        }
        Map<String, Object> adminBody = new LinkedHashMap<>();
        adminBody.put("email", adminEmail);
        adminBody.put("displayName", "Fx4V Admin");
        adminBody.put("temporaryPassword", PW);
        adminBody.put("role", "WORKSHOP_ADMIN");
        adminBody.put("workshopId", workshopId);
        json("POST", "/api/v1/platform/users", platTok, adminBody, "fx4v-admin-" + suffix);
        createdUserEmails.add(adminEmail);
        admTok = login(adminEmail, PW);

        Map<String, Object> techBody = new LinkedHashMap<>();
        techBody.put("email", techEmail);
        techBody.put("displayName", "Fx4V Technician");
        techBody.put("initialPassword", PW);
        JsonNode techCreated = json("POST", "/api/v1/workshop/technicians", admTok, techBody,
                "fx4v-tech-" + suffix);
        createdUserEmails.add(techEmail);
        techTok = login(techEmail, PW);
        String techId = techCreated.get("userId").asText();

        JsonNode tpl = json("GET", "/api/v1/workshop/template-versions/available", admTok, null);
        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", tpl.get(0).get("versionId").asText());
        job.put("customerName", "Fx4V Owner");
        job.put("customerPhone", "+971500000097");
        job.put("customerEmail", "fx4v@" + RUN + ".test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "VT123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Yaris");
        job.put("vehicleYear", 2022);
        job.put("vehiclePlate", "FX4V-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 10);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("scheduledAt", null);
        job.put("assignedTechnicianId", techId);
        JsonNode created = json("POST", "/api/v1/workshop/jobs", admTok, job, null);
        jobId = created.get("id").asText();
        jobIds.add(jobId);
        json("POST", "/api/v1/technician/jobs/" + jobId + "/accept", techTok,
                Map.of("version", created.get("version").asInt()), null);
    }

    @Test
    void initValidationMatrixAndReplacement() throws Exception {
        byte[] blob = jpeg(41);

        expectFail("VEHICLE_PHOTO_INVALID", 422,
                () -> raw("POST", base(), techTok, null));

        Map<String, Object> badMime = initBody(blob);
        badMime.put("mime", "image/gif");
        expectFail("VEHICLE_PHOTO_INVALID", 422, () -> raw("POST", base(), techTok, badMime));

        Map<String, Object> zeroBytes = initBody(blob);
        zeroBytes.put("bytes", 0);
        expectFail("VEHICLE_PHOTO_INVALID", 422, () -> raw("POST", base(), techTok, zeroBytes));

        Map<String, Object> badSha = initBody(blob);
        badSha.put("sha256", "xyz");
        expectFail("VEHICLE_PHOTO_INVALID", 422, () -> raw("POST", base(), techTok, badSha));

        Map<String, Object> badCapture = initBody(blob);
        badCapture.put("capturedAt", "not-a-date");
        expectFail("VEHICLE_PHOTO_INVALID", 422, () -> raw("POST", base(), techTok, badCapture));

        JsonNode first = json("POST", base(), techTok, initBody(blob));
        assertEquals("PENDING_UPLOAD", first.path("status").asText());
        String firstId = first.path("id").asText();

        byte[] second = jpeg(42);
        JsonNode secondInit = json("POST", base(), techTok, initBody(second));
        assertTrue(!secondInit.path("id").asText().equals(firstId),
                "re-init replaces the previous photo row");
    }

    @Test
    void uploadCompleteContentDeleteLifecycle() throws Exception {
        byte[] blob = jpeg(43);
        JsonNode inited = json("POST", base(), techTok, initBody(blob));
        String photoId = inited.path("id").asText();

        expectFail("NOT_FOUND", 404, () -> raw("PUT",
                base() + "/" + UUID.randomUUID() + "/content", techTok, blob));
        expectFail("VEHICLE_PHOTO_INVALID", 422, () -> raw("PUT",
                base() + "/" + photoId + "/content", techTok, new byte[]{1, 2}));
        byte[] wrongBytes = blob.clone();
        wrongBytes[wrongBytes.length - 1] ^= 0x33;
        expectFail("VEHICLE_PHOTO_CORRUPT", 422, () -> raw("PUT",
                base() + "/" + photoId + "/content", techTok, wrongBytes));
        expectFail("VEHICLE_PHOTO_STATE_INVALID", 409, () -> raw("POST",
                base() + "/" + photoId + "/complete", techTok, null));

        JsonNode uploaded = json("PUT", base() + "/" + photoId + "/content", techTok, blob);
        assertEquals("UPLOADED", uploaded.path("status").asText());

        JsonNode completed = json("POST", base() + "/" + photoId + "/complete", techTok, null);
        assertEquals("READY", completed.path("status").asText());
        JsonNode completedAgain = json("POST", base() + "/" + photoId + "/complete", techTok, null);
        assertEquals("READY", completedAgain.path("status").asText(), "complete is idempotent");

        expectFail("VEHICLE_PHOTO_STATE_INVALID", 409, () -> raw("PUT",
                base() + "/" + photoId + "/content", techTok, blob));

        JsonNode dto = json("GET", base(), techTok, null);
        assertEquals(photoId, dto.path("id").asText());
        assertEquals("READY", dto.path("status").asText());

        ResponseEntity<byte[]> content = client().get().uri(base() + "/content")
                .header("Authorization", "Bearer " + techTok)
                .retrieve().toEntity(byte[].class);
        assertTrue(java.util.Arrays.equals(blob, content.getBody()));

        ResponseEntity<String> deleted = raw("DELETE", base(), techTok, null);
        assertEquals(204, deleted.getStatusCode().value());
        try {
            raw("GET", base(), techTok, null);
            fail("deleted photo must read as 404");
        } catch (HttpClientErrorException e) {
            assertEquals(404, e.getStatusCode().value(), "deleted photo reads as empty 404");
        }
        try {
            raw("GET", base() + "/content", techTok, null);
            fail("deleted photo content must read as 404");
        } catch (HttpClientErrorException e) {
            assertEquals(404, e.getStatusCode().value());
        }
        ResponseEntity<String> deletedAgain = raw("DELETE", base(), techTok, null);
        assertEquals(204, deletedAgain.getStatusCode().value(), "delete is a no-op when absent");
    }

    @Test
    void roleAndWorkshopScoping() throws Exception {
        Map<String, Object> adminInit = initBody(jpeg(44));
        Map<String, Object> otherInit = initBody(jpeg(45));
        expectFail("FORBIDDEN", 403, () -> raw("POST", base(), admTok, adminInit));
        String otherTech = login("tech.a@truereport.test", TestCredentials.devSeedPassword());
        expectFail("NOT_FOUND", 404, () -> raw("GET", base(), otherTech, null));
        expectFail("NOT_FOUND", 404, () -> raw("POST", base(), otherTech, otherInit));
    }

    @AfterEach
    void cleanup() {
        try {
            for (String targetJob : jobIds) {
                for (String k : jdbc.queryForList(
                        "SELECT storage_key FROM platform_job_media WHERE job_id = ? AND storage_key IS NOT NULL",
                        String.class, targetJob)) {
                    try {
                        storage.delete(k);
                    } catch (RuntimeException ignored) {
                    }
                }
                jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
                try {
                    for (String t : List.of("delivery_requests", "platform_assessments",
                            "platform_evidence_assets", "platform_job_approvals",
                            "platform_job_assignments", "platform_job_checklists",
                            "platform_job_media", "platform_job_results",
                            "platform_job_signatures", "platform_job_status_history",
                            "platform_public_links", "platform_report_versions",
                            "platform_sync_conflicts")) {
                        jdbc.update("DELETE FROM " + t + " WHERE job_id = ?", targetJob);
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", targetJob);
                } finally {
                    jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
            for (String email : createdUserEmails) {
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
            }
        } catch (RuntimeException ignored) {
        }
    }
}
