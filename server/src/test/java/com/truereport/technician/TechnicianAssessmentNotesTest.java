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
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * FIX S2: structured issue fields (no free text) must be submittable for
 * ATTENTION/DEFECT, and any free-text note must still be rejected.
 * Drives the real HTTP stack on the seeded checklist and removes every row
 * it creates afterwards.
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
class TechnicianAssessmentNotesTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.s2.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.s2.tech." + RUN + "@truereport.test";
    private static final String PW = "S2Test#Admin1234";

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
        return read(out);
    }

    private JsonNode get(String path, String token) {
        String out = client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class);
        return read(out);
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password), null).get("accessToken").asText();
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

    private byte[] mp4(int seed) throws Exception {
        java.nio.file.Path vp = Files.createTempFile("s2_vid_" + seed + "_", ".mp4");
        new ProcessBuilder("ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i",
                "testsrc=duration=6:size=320x240:rate=10", "-vf",
                "hue=h=" + (seed * 37 % 360), "-pix_fmt", "yuv420p", vp.toString())
                .start().waitFor();
        return Files.readAllBytes(vp);
    }

    private String sha(byte[] b) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(b));
    }

    private void addEvidence(String tok, String code, byte[] blob, String mime,
                             String type, int width, int height, Integer durationMs) throws Exception {
        Map<String, Object> init = new LinkedHashMap<>();
        init.put("type", type);
        init.put("mime", mime);
        init.put("bytes", blob.length);
        init.put("sha256", sha(blob));
        init.put("capturedAt", java.time.Instant.now().toString());
        init.put("captureSource", "CAMERA");
        init.put("width", width);
        init.put("height", height);
        if (durationMs != null) {
            init.put("durationMs", durationMs);
        }
        JsonNode inited = post(
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/init",
                tok, init, null);
        String ev = inited.get("id").asText();
        String putOut = client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + ev + "/content")
                .header("Authorization", "Bearer " + tok)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(blob).retrieve().body(String.class);
        assertNotNull(putOut);
        post("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + ev + "/complete",
                tok, Map.of("captionEn", "s2 evidence"), null);
    }

    private static List<String> asTextList(JsonNode arr) {
        List<String> out = new ArrayList<>();
        if (arr != null && arr.isArray()) {
            arr.forEach(n -> out.add(n.asText()));
        }
        return out;
    }

    private Map<String, Object> assessBody(JsonNode item, String result, double measure) {
        List<String> indexes = new ArrayList<>();
        for (JsonNode ix : item.get("multiPointIndexes")) {
            indexes.add(ix.asText());
        }
        if (indexes.isEmpty()) {
            indexes.add(null);
        }
        String unit = item.hasNonNull("measurementUnit") ? item.get("measurementUnit").asText() : "MM";
        List<Map<String, Object>> issueValues = new ArrayList<>();
        for (JsonNode f : item.get("issueFields")) {
            String code = f.get("fieldCode").asText();
            if (code.equals("MEASUREMENT")) {
                continue;
            }
            boolean required = asTextList(f.get("requiredForStatuses")).contains(result)
                    || (f.has("required") && f.get("required").asBoolean());
            if (!required) {
                continue;
            }
            List<String> allowed = asTextList(f.get("allowedOptionCodes"));
            if (allowed.isEmpty() && f.has("options")) {
                for (JsonNode o : f.get("options")) {
                    allowed.add(o.get("code").asText());
                }
            }
            if (allowed.isEmpty()) {
                continue;
            }
            // Pick a stable severity value for the structured payload.
            String pick = allowed.get(0);
            if (code.equals("SEVERITY") && allowed.contains("MODERATE")) {
                pick = "MODERATE";
            }
            Map<String, Object> v = new LinkedHashMap<>();
            v.put("fieldCode", code);
            v.put("optionValueCode", pick);
            issueValues.add(v);
        }
        List<Map<String, Object>> measurements = new ArrayList<>();
        for (String ix : indexes) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("fieldCode", "MEASUREMENT");
            m.put("numericValue", measure);
            m.put("unitCode", unit);
            if (ix != null) {
                m.put("valueIndex", ix);
            }
            measurements.add(m);
            Map<String, Object> iv = new LinkedHashMap<>(m);
            issueValues.add(iv);
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resultCode", result);
        body.put("baseVersion", 0);
        body.put("clientRevision", 1);
        body.put("measurements", measurements);
        body.put("issueValues", issueValues);
        return body;
    }

    @Test
    void structuredFindingsSubmitWithoutNotes() throws Exception {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok)) {
            if (w.get("name").asText().equals("Workshop B")) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId, "Workshop B must exist");

        Map<String, Object> adminBody = new LinkedHashMap<>();
        adminBody.put("email", ADMIN_E);
        adminBody.put("displayName", "S2 Admin");
        adminBody.put("temporaryPassword", PW);
        adminBody.put("role", "WORKSHOP_ADMIN");
        adminBody.put("workshopId", workshopId);
        post("/api/v1/platform/users", platTok, adminBody, "s2-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        Map<String, Object> techBody = new LinkedHashMap<>();
        techBody.put("email", TECH_E);
        techBody.put("displayName", "S2 Technician");
        techBody.put("initialPassword", PW);
        JsonNode techCreated = post("/api/v1/workshop/technicians", admTok, techBody, "s2-" + RUN);
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);
        String techId = techCreated.get("userId").asText();

        JsonNode tpl = get("/api/v1/workshop/template-versions/available", admTok);
        String versionId = tpl.get(0).get("versionId").asText();

        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "S2 Owner");
        job.put("customerPhone", "+971500000099");
        job.put("customerEmail", "s2@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "VT123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Yaris");
        job.put("vehicleYear", 2022);
        job.put("vehiclePlate", "S2-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 10);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("scheduledAt", null);
        job.put("assignedTechnicianId", techId);
        JsonNode created = post("/api/v1/workshop/jobs", admTok, job, null);
        jobId = created.get("id").asText();
        post(
                "/api/v1/technician/jobs/" + jobId + "/accept",
                techTok,
                Map.of("version", created.get("version").asInt()),
                null);

        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        JsonNode defectItem = null;
        JsonNode attnItem = null;
        for (JsonNode it : cl.get("items")) {
            if (it.get("itemCode").asText().equals("BRK-PAD-01")) {
                defectItem = it;
            }
            if (it.get("itemCode").asText().equals("TYRE-SET-01")) {
                attnItem = it;
            }
        }
        assertNotNull(defectItem);
        assertNotNull(attnItem);

        for (JsonNode it : new JsonNode[]{defectItem, attnItem}) {
            assertFalse(it.get("allowFreeTextNote").asBoolean());
            for (JsonNode rule : it.get("evidenceRules")) {
                assertEquals(0, rule.get("minNotesChars").asInt(),
                        "no note requirement may be reported for "
                                + it.get("itemCode").asText());
            }
        }

        addEvidence(techTok, "BRK-PAD-01", jpeg(11), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, "BRK-PAD-01", jpeg(12), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, "BRK-PAD-01", mp4(13), "video/mp4", "VIDEO", 320, 240, 6000);
        client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/BRK-PAD-01")
                .header("Authorization", "Bearer " + techTok)
                .contentType(MediaType.APPLICATION_JSON)
                .body(assessBody(defectItem, "DEFECT_FOUND", 2.0))
                .retrieve().body(String.class);

        addEvidence(techTok, "TYRE-SET-01", jpeg(21), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, "TYRE-SET-01", mp4(22), "video/mp4", "VIDEO", 320, 240, 6000);
        client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/TYRE-SET-01")
                .header("Authorization", "Bearer " + techTok)
                .contentType(MediaType.APPLICATION_JSON)
                .body(assessBody(attnItem, "ATTENTION_RECOMMENDED", 4.0))
                .retrieve().body(String.class);

        Map<String, Object> noted = assessBody(attnItem, "ATTENTION_RECOMMENDED", 4.0);
        noted.put("notesEn", "This note must be refused by validation");
        try {
            client().put()
                    .uri("/api/v1/technician/jobs/" + jobId + "/items/TYRE-SET-01")
                    .header("Authorization", "Bearer " + techTok)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(noted).retrieve().body(String.class);
            fail("notes must be rejected with 422");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value());
            assertTrue(e.getResponseBodyAsString().contains("NOTES_NOT_ALLOWED"),
                    e::getResponseBodyAsString);
        }
    }

    @AfterEach
    void cleanup() {
        try {
            if (jobId != null) {
                for (String k : jdbc.queryForList(
                        "SELECT normalized_key FROM platform_evidence_assets WHERE job_id = ?",
                        String.class, jobId)) {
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
                        jdbc.update("DELETE FROM " + t + " WHERE job_id = ?", jobId);
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                    for (String email : createdUserEmails) {
                        jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                                + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                        jdbc.update("DELETE FROM totp_recovery_codes WHERE user_id IN "
                                + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                        jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
                    }
                } finally {
                    jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
        } catch (RuntimeException e) {
            // best effort: never fail the suite on cleanup
        }
    }
}
