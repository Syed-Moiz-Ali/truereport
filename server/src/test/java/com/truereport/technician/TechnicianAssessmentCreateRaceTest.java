package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FIX.1 / A2-NEW-01: two concurrent first-saves of the same item must not
 * silently overwrite each other. Exactly one writer wins (200), the loser
 * gets 409 SYNC_CONFLICT, exactly one assessment row exists, and a stale
 * sync mutation afterwards records a conflict row instead of applying.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianAssessmentCreateRaceTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "fix2.race.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "fix2.race.tech." + RUN + "@truereport.test";
    private static final String PW = "Fix2Race#1234";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> createdUserEmails = new ArrayList<>();
    private String jobId;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
    }

    private JsonNode read(String body) {
        try {
            return objectMapper.readTree(body);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private JsonNode post(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) req.header("Authorization", "Bearer " + token);
        if (idem != null) req.header("Idempotency-Key", idem);
        String out = req.body(body).retrieve().body(String.class);
        return out == null || out.isBlank() ? null : read(out);
    }

    private JsonNode get(String path, String token) {
        return read(client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class));
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null, Map.of("email", email, "password", password), null)
                .get("accessToken").asText();
    }

    private byte[] jpeg() throws Exception {
        BufferedImage img = new BufferedImage(640, 480, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(img, "jpg", out);
        return out.toByteArray();
    }

    private byte[] mp4() {
        byte[] header = new byte[]{0, 0, 0, 24, 'f', 't', 'y', 'p', 'i', 's', 'o', 'm',
                0, 0, 2, 0, 'i', 's', 'o', 'm', 'm', 'p', '4', '1'};
        byte[] out = new byte[header.length + 16];
        System.arraycopy(header, 0, out, 0, header.length);
        return out;
    }

    private void addEvidence(String tok, String code, byte[] blob, String mime,
                             String type, Integer width, Integer height, Long durationMs) throws Exception {
        String sha = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(blob));
        Map<String, Object> init = new LinkedHashMap<>();
        init.put("type", type);
        init.put("mime", mime);
        init.put("bytes", (long) blob.length);
        init.put("sha256", sha);
        init.put("captureSource", "CAMERA");
        init.put("capturedAt", OffsetDateTime.now(ZoneOffset.UTC).minusMinutes(1).toString());
        if (width != null) init.put("width", width);
        if (height != null) init.put("height", height);
        if (durationMs != null) init.put("durationMs", durationMs);
        JsonNode created = post("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/init",
                tok, init, null);
        String ev = created.get("id").asText();
        client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + ev + "/content")
                .header("Authorization", "Bearer " + tok)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(blob)
                .retrieve()
                .toBodilessEntity();
        post("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + ev + "/complete",
                tok, Map.of("captionEn", "race evidence"), null);
    }

    @Test
    void concurrentFirstSavesExactlyOneWins() throws Exception {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok)) {
            if ("Workshop B".equals(w.get("name").asText())) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId);
        post("/api/v1/platform/users", platTok, Map.of(
                "email", ADMIN_E, "displayName", "Fix2 Race Admin",
                "temporaryPassword", PW, "role", "WORKSHOP_ADMIN",
                "workshopId", workshopId), "fix2-race-adm-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);
        JsonNode techCreated = post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", TECH_E, "displayName", "Fix2 Race Tech",
                "initialPassword", PW), "fix2-race-t1-" + RUN);
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);
        String techId = techCreated.get("userId").asText();

        String versionId = get("/api/v1/workshop/template-versions/available", admTok)
                .get(0).get("versionId").asText();
        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "Fix2 Race Owner");
        job.put("customerPhone", "+971500000222");
        job.put("customerEmail", "fix2race@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "JA123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Camry");
        job.put("vehicleYear", 2023);
        job.put("vehiclePlate", "F2-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 15);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("assignedTechnicianId", techId);
        JsonNode created = post("/api/v1/workshop/jobs", admTok, job, null);
        jobId = created.get("id").asText();
        post("/api/v1/technician/jobs/" + jobId + "/accept", techTok,
                Map.of("version", created.get("version").asInt()), null);

        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        String itemCode = null;
        for (JsonNode it : cl.get("items")) {
            if (it.hasNonNull("measurementUnit")) continue;
            if (it.path("resultOptions").size() >= 2) {
                itemCode = it.get("itemCode").asText();
                break;
            }
        }
        assertNotNull(itemCode);
        addEvidence(techTok, itemCode, jpeg(), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, itemCode, mp4(), "video/mp4", "VIDEO", 320, 240, 6000L);

        String itemPath = "/api/v1/technician/jobs/" + jobId + "/items/" + itemCode;
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch go = new CountDownLatch(1);
        AtomicReference<String> winnerResult = new AtomicReference<>();
        java.util.concurrent.ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<Integer> first = pool.submit(() -> raceSave(ready, go, itemPath, techTok, "NO_ISSUE_OBSERVED", winnerResult));
            Future<Integer> second = pool.submit(() -> raceSave(ready, go, itemPath, techTok, "ATTENTION_RECOMMENDED", winnerResult));
            assertTrue(ready.await(30, TimeUnit.SECONDS));
            go.countDown();
            int s1 = first.get(60, TimeUnit.SECONDS);
            int s2 = second.get(60, TimeUnit.SECONDS);
            assertEquals(1, (s1 == 200 ? 1 : 0) + (s2 == 200 ? 1 : 0), "exactly one concurrent create must win");
            assertEquals(1, (s1 == 409 ? 1 : 0) + (s2 == 409 ? 1 : 0), "the loser must get 409");
        } finally {
            pool.shutdownNow();
        }

        Integer rows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_assessments WHERE job_id = ? AND item_code = ?",
                Integer.class, jobId, itemCode);
        assertEquals(1, rows, "exactly one assessment row after the race");
        String storedResult = jdbc.queryForObject(
                "SELECT result_code FROM platform_assessments WHERE job_id = ? AND item_code = ?",
                String.class, jobId, itemCode);
        assertEquals(winnerResult.get(), storedResult, "stored payload must be the winner's");

        // Second photo so the DEFECT sync mutation below passes evidence validation.
        BufferedImage img2 = new BufferedImage(800, 600, BufferedImage.TYPE_INT_RGB);
        ByteArrayOutputStream out2 = new ByteArrayOutputStream();
        ImageIO.write(img2, "jpg", out2);
        addEvidence(techTok, itemCode, out2.toByteArray(), "image/jpeg", "PHOTO", 800, 600, null);

        // Stale sync mutation afterwards: conflict recorded, winner preserved.
        JsonNode syncResp = post("/api/v1/technician/jobs/" + jobId + "/sync", techTok, Map.of(
                "clientRevision", 424242L,
                "mutations", List.of(Map.of(
                        "idempotencyKey", "fix2-race-sync-" + RUN,
                        "itemCode", itemCode,
                        "baseVersion", 0,
                        "clientRevision", 424242L,
                        "resultCode", "DEFECT_FOUND",
                        "issueValues", List.of(
                                Map.of("fieldCode", "ISSUE_TYPE", "optionValueCode", "WORN"),
                                Map.of("fieldCode", "LOCATION", "optionValueCode", "ENGINE_BAY"),
                                Map.of("fieldCode", "SEVERITY", "optionValueCode", "MINOR"))))), null);
        assertTrue(syncResp.get("conflicts").size() >= 1,
                "stale sync mutation must surface a conflict, got: " + syncResp);
        Integer conflictRows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_sync_conflicts WHERE job_id = ? AND item_code = ? AND state = 'OPEN'",
                Integer.class, jobId, itemCode);
        assertTrue(conflictRows != null && conflictRows >= 1, "conflict row must be recorded");
        String afterSync = jdbc.queryForObject(
                "SELECT result_code FROM platform_assessments WHERE job_id = ? AND item_code = ?",
                String.class, jobId, itemCode);
        assertEquals(winnerResult.get(), afterSync, "stale sync must not overwrite the winner");
    }

    private int raceSave(CountDownLatch ready, CountDownLatch go, String path, String token,
                         String resultCode, AtomicReference<String> winnerResult) throws Exception {
        Object body = "NO_ISSUE_OBSERVED".equals(resultCode)
                ? Map.of("baseVersion", 0, "clientRevision", 1001L, "resultCode", resultCode)
                : Map.of("baseVersion", 0, "clientRevision", 1002L, "resultCode", resultCode,
                        "issueValues", List.of(
                                Map.of("fieldCode", "ISSUE_TYPE", "optionValueCode", "WORN"),
                                Map.of("fieldCode", "LOCATION", "optionValueCode", "ENGINE_BAY"),
                                Map.of("fieldCode", "SEVERITY", "optionValueCode", "MINOR")));
        ready.countDown();
        go.await(30, TimeUnit.SECONDS);
        try {
            client().put().uri(path)
                    .header("Authorization", "Bearer " + token)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(String.class);
            winnerResult.set(resultCode);
            return 200;
        } catch (HttpClientErrorException.Conflict e) {
            return 409;
        }
    }

    @AfterEach
    void cleanup() {
        try {
            if (jobId != null) {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
                try {
                    for (String t : List.of("platform_assessments", "platform_job_assignments",
                            "platform_job_checklists", "platform_job_status_history",
                            "platform_sync_conflicts", "platform_evidence_assets")) {
                        jdbc.update("DELETE FROM " + t + " WHERE job_id = ?", jobId);
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                    for (String email : createdUserEmails) {
                        jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                                + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                        jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
                    }
                } finally {
                    jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
        } catch (RuntimeException ignored) {
        }
    }
}
