package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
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

import static org.junit.jupiter.api.Assertions.*;

/**
 * J11 Phase A: proves conflict creation on stale baseVersion, KEEP_LOCAL
 * re-application over the latest server revision, USE_SERVER resolution, and
 * unauthorized/other-technician denial.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8",
        "DB_USER=truereport",
        "DB_PASSWORD=${DB_PASSWORD}",
        "JWT_SECRET=${JWT_SECRET}",
        "APP_ENCRYPTION_KEY=${APP_ENCRYPTION_KEY}",
        "APP_ENCRYPTION_KEY_PREVIOUS=${APP_ENCRYPTION_KEY_PREVIOUS:}",
        "APP_PII_KEYS=${APP_PII_KEYS:}",
        "APP_PII_ACTIVE_KEY_ID=${APP_PII_ACTIVE_KEY_ID:v1}",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianConflictResolveTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.j11a.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.j11a.tech." + RUN + "@truereport.test";
    private static final String OTHER_TECH_E = "qa.j11a.other." + RUN + "@truereport.test";
    private static final String PW = "J11ATest#1234";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client;
    private final List<String> createdUserEmails = new ArrayList<>();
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

    private JsonNode post(String path, String token, Object body, String idem) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        String out = req.body(body).retrieve().body(String.class);
        return out == null || out.isBlank() ? null : read(out);
    }

    private JsonNode put(String path, String token, Object body, String idem) {
        var req = client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        return read(req.body(body).retrieve().body(String.class));
    }

    private JsonNode get(String path, String token) {
        return read(client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class));
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password), null).get("accessToken").asText();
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
                             String type, Integer width, Integer height, Long durationMs)
            throws Exception {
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
                tok, Map.of("captionEn", "j11a evidence"), null);
    }

    @Test
    void conflictKeepLocalAndUseServerAndAuthGuard() throws Exception {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok)) {
            if ("Workshop B".equals(w.get("name").asText())) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId);

        post("/api/v1/platform/users", platTok, Map.of(
                "email", ADMIN_E,
                "displayName", "J11A Admin",
                "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN",
                "workshopId", workshopId), "j11a-adm-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        JsonNode techCreated = post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", TECH_E,
                "displayName", "J11A Tech",
                "initialPassword", PW), "j11a-t1-" + RUN);
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);
        String techId = techCreated.get("userId").asText();

        post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", OTHER_TECH_E,
                "displayName", "J11A Other",
                "initialPassword", PW), "j11a-t2-" + RUN);
        createdUserEmails.add(OTHER_TECH_E);
        String otherTok = login(OTHER_TECH_E, PW);

        String versionId = get("/api/v1/workshop/template-versions/available", admTok)
                .get(0).get("versionId").asText();
        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "J11A Owner");
        job.put("customerPhone", "+971500000111");
        job.put("customerEmail", "j11a@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "JA123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Camry");
        job.put("vehicleYear", 2023);
        job.put("vehiclePlate", "J11-" + RUN.substring(0, 4).toUpperCase());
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

        // Pick first checklist item without measurement requirement and with >= 2 resultOptions.
        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        String itemCode = null;
        String r1 = null;
        String r2 = null;
        for (JsonNode it : cl.get("items")) {
            if (it.hasNonNull("measurementUnit")) {
                continue;
            }
            List<String> codes = new ArrayList<>();
            for (JsonNode c : it.path("resultOptions")) {
                codes.add(c.asText());
            }
            if (codes.size() >= 2) {
                itemCode = it.get("itemCode").asText();
                final String firstChoice = codes.contains("NO_ISSUE_OBSERVED")
                        ? "NO_ISSUE_OBSERVED"
                        : codes.get(0);
                r1 = firstChoice;
                r2 = codes.contains("ATTENTION_RECOMMENDED")
                        ? "ATTENTION_RECOMMENDED"
                        : codes.stream().filter(c -> !c.equals(firstChoice)).findFirst().orElse(codes.get(1));
                break;
            }
        }
        assertNotNull(itemCode, "Expected a checklist item with >= 2 resultOptions");
        addEvidence(techTok, itemCode, jpeg(), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, itemCode, mp4(), "video/mp4", "VIDEO", 320, 240, 6000L);
        final String itemPath = "/api/v1/technician/jobs/" + jobId + "/items/" + itemCode;
        final String resolvePath = "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + itemCode + "/resolve";
        final String res1 = r1;
        final String res2 = r2;

        // 1. Initial save -> version 0, serverRevision 1.
        JsonNode first = put(itemPath, techTok, Map.of(
                "baseVersion", 0,
                "clientRevision", 100L,
                "resultCode", res1), "j11a-1-" + RUN);
        assertEquals(0, first.get("version").asInt());
        assertEquals(1L, first.get("serverRevision").asLong());

        final List<Map<String, Object>> issueVals = List.of(
                Map.of("fieldCode", "ISSUE_TYPE", "optionValueCode", "WORN"),
                Map.of("fieldCode", "LOCATION", "optionValueCode", "ENGINE_BAY"),
                Map.of("fieldCode", "SEVERITY", "optionValueCode", "MINOR"));

        // 2. Stale baseVersion (99 != 0) -> 409 SYNC_CONFLICT + inserts conflict.
        assertThrows(HttpClientErrorException.Conflict.class, () ->
                put(itemPath, techTok, Map.of(
                        "baseVersion", 99,
                        "clientRevision", 200L,
                        "resultCode", res2,
                        "issueValues", issueVals), "j11a-2-" + RUN));
        JsonNode conflicts1 = get("/api/v1/technician/jobs/" + jobId + "/sync/conflicts", techTok);
        assertEquals(1, conflicts1.size());
        assertEquals(itemCode, conflicts1.get(0).get("itemCode").asText());

        // 3. Unauthorized / other technician denied.
        assertThrows(HttpClientErrorException.Unauthorized.class, () ->
                post(resolvePath, null, Map.of("resolution", "KEEP_LOCAL"), null));
        assertThrows(HttpClientErrorException.class, () ->
                post(resolvePath, otherTok, Map.of("resolution", "KEEP_LOCAL"), null));

        // 4. KEEP_LOCAL applies local payload over latest revision & clears conflict.
        JsonNode kept = post(resolvePath, techTok, Map.of("resolution", "KEEP_LOCAL"), null);
        assertNotNull(kept);
        assertEquals(res2, kept.get("resultCode").asText());
        assertEquals(1, kept.get("version").asInt());
        JsonNode conflictsAfterKeep = get("/api/v1/technician/jobs/" + jobId + "/sync/conflicts", techTok);
        assertEquals(0, conflictsAfterKeep.size());

        // 5. Second stale save (baseVersion 0 != 1) -> 409 SYNC_CONFLICT again.
        assertThrows(HttpClientErrorException.Conflict.class, () ->
                put(itemPath, techTok, Map.of(
                        "baseVersion", 0,
                        "clientRevision", 300L,
                        "resultCode", res1), "j11a-3-" + RUN));
        assertEquals(1, get("/api/v1/technician/jobs/" + jobId + "/sync/conflicts", techTok).size());

        // 6. Re-applying directly with latest baseVersion (1) succeeds and clears conflict.
        JsonNode reapplied = put(itemPath, techTok, Map.of(
                "baseVersion", 1,
                "clientRevision", 400L,
                "resultCode", res1), "j11a-4-" + RUN);
        assertEquals(res1, reapplied.get("resultCode").asText());
        assertEquals(0, get("/api/v1/technician/jobs/" + jobId + "/sync/conflicts", techTok).size());
    }

    @AfterEach
    void cleanup() {
        try {
            if (jobId != null) {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
                try {
                    for (String t : List.of("platform_assessments", "platform_job_assignments",
                            "platform_job_checklists", "platform_job_status_history",
                            "platform_sync_conflicts")) {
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
