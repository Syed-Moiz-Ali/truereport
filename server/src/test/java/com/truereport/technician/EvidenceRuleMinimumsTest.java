package com.truereport.technician;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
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
import java.nio.file.Files;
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
 * FIX.3 / D-FF-03: published evidence rules are enforced exactly as
 * written — minVideos=0 demands no video, an all-zero rule demands
 * nothing, and a missing required video fails 422 with a field-specific
 * issue. Rules are rewritten in the job's pinned snapshot (the config the
 * technician service validates against) after the snapshot persists.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class EvidenceRuleMinimumsTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.fx3.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.fx3.tech." + RUN + "@truereport.test";
    private static final String PW = "Fx3Test#Admin1234";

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
        java.nio.file.Path vp = Files.createTempFile("fx3_vid_" + seed + "_", ".mp4");
        new ProcessBuilder("ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i",
                "testsrc=duration=6:size=320x240:rate=10", "-vf",
                "hue=h=" + (seed * 37 % 360), "-pix_fmt", "yuv420p", vp.toString())
                .start().waitFor();
        return Files.readAllBytes(vp);
    }

    private String sha(byte[] b) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(b));
    }

    private String sha256Hex(String value) throws Exception {
        return sha(value.getBytes(java.nio.charset.StandardCharsets.UTF_8));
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
                tok, Map.of("captionEn", "fx3 evidence"), null);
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
        boolean measurementField = false;
        for (JsonNode f : item.get("issueFields")) {
            String code = f.get("fieldCode").asText();
            if (code.equals("MEASUREMENT")) {
                measurementField = true;
            }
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
            if (measurementField) {
                Map<String, Object> iv = new LinkedHashMap<>(m);
                issueValues.add(iv);
            }
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resultCode", result);
        body.put("baseVersion", 0);
        body.put("clientRevision", 1);
        body.put("measurements", measurements);
        body.put("issueValues", issueValues);
        return body;
    }

    private JsonNode putAssessment(String tok, JsonNode item, String result, double measure) {
        String out = client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + item.get("itemCode").asText())
                .header("Authorization", "Bearer " + tok)
                .contentType(MediaType.APPLICATION_JSON)
                .body(assessBody(item, result, measure))
                .retrieve().body(String.class);
        return read(out);
    }

    /** Rewrites one item's published rule for one result in the pinned snapshot. */
    private void rewriteRule(String itemCode, String result, int minPhotos, int minVideos,
                             boolean nullRequiredType) throws Exception {
        String snapshot = jdbc.queryForObject(
                "SELECT snapshot_json FROM platform_job_checklists WHERE job_id = ?",
                String.class, jobId);
        ObjectNode tree = (ObjectNode) objectMapper.readTree(snapshot);
        ArrayNode configs = (ArrayNode) tree.get("itemConfigs");
        for (JsonNode entry : configs) {
            if (!itemCode.equals(entry.path("item").path("itemCode").asText())) {
                continue;
            }
            for (JsonNode rule : entry.path("evidenceRules")) {
                if (result.equals(rule.path("resultCode").asText())) {
                    ((ObjectNode) rule).put("minPhotos", minPhotos);
                    ((ObjectNode) rule).put("minVideos", minVideos);
                    if (nullRequiredType) {
                        ((ObjectNode) rule).putNull("requiredEvidenceType");
                    }
                }
            }
        }
        String rewritten = objectMapper.writeValueAsString(tree);
        // M1-12: the pin is hash-checked, so a deliberate rewrite keeps the
        // stored hash consistent with its content.
        jdbc.update("UPDATE platform_job_checklists SET snapshot_json = ?, snapshot_hash = ? WHERE job_id = ?",
                rewritten, sha256Hex(rewritten), jobId);
    }

    @Test
    void publishedMinimumsAreEnforcedExactly() throws Exception {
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
        adminBody.put("displayName", "FX3 Admin");
        adminBody.put("temporaryPassword", PW);
        adminBody.put("role", "WORKSHOP_ADMIN");
        adminBody.put("workshopId", workshopId);
        post("/api/v1/platform/users", platTok, adminBody, "fx3-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        Map<String, Object> techBody = new LinkedHashMap<>();
        techBody.put("email", TECH_E);
        techBody.put("displayName", "FX3 Technician");
        techBody.put("initialPassword", PW);
        JsonNode techCreated = post("/api/v1/workshop/technicians", admTok, techBody, "fx3-" + RUN);
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);
        String techId = techCreated.get("userId").asText();

        JsonNode tpl = get("/api/v1/workshop/template-versions/available", admTok);
        String versionId = tpl.get(0).get("versionId").asText();

        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "FX3 Owner");
        job.put("customerPhone", "+971500000099");
        job.put("customerEmail", "fx3@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "VT123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Yaris");
        job.put("vehicleYear", 2022);
        job.put("vehiclePlate", "FX3-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 10);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("scheduledAt", null);
        job.put("assignedTechnicianId", techId);
        JsonNode created = post("/api/v1/workshop/jobs", admTok, job, null);
        jobId = created.get("id").asText();
        post("/api/v1/technician/jobs/" + jobId + "/accept", techTok,
                Map.of("version", created.get("version").asInt()), null);

        // Persist the pinned snapshot, then publish exact per-result rules.
        get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        rewriteRule("BRK-PAD-01", "DEFECT_FOUND", 2, 0, false);
        rewriteRule("TYRE-SET-01", "ATTENTION_RECOMMENDED", 0, 0, true);
        rewriteRule("ENG-OIL-01", "DEFECT_FOUND", 2, 1, false);

        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        JsonNode brk = null;
        JsonNode tyre = null;
        JsonNode eng = null;
        for (JsonNode it : cl.get("items")) {
            switch (it.get("itemCode").asText()) {
                case "BRK-PAD-01" -> brk = it;
                case "TYRE-SET-01" -> tyre = it;
                case "ENG-OIL-01" -> eng = it;
                default -> { }
            }
        }
        assertNotNull(brk);
        assertNotNull(tyre);
        assertNotNull(eng);

        // minVideos=0 + 2 photos -> accepted (previously demanded a video).
        addEvidence(techTok, "BRK-PAD-01", jpeg(11), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, "BRK-PAD-01", jpeg(12), "image/jpeg", "PHOTO", 640, 480, null);
        JsonNode savedBrk = putAssessment(techTok, brk, "DEFECT_FOUND", 2.0);
        assertEquals("DEFECT_FOUND", savedBrk.get("resultCode").asText());

        // minPhotos=0 + minVideos=0 -> accepted with no evidence at all.
        JsonNode savedTyre = putAssessment(techTok, tyre, "ATTENTION_RECOMMENDED", 4.0);
        assertEquals("ATTENTION_RECOMMENDED", savedTyre.get("resultCode").asText());

        // minVideos=1 without a video -> 422 with a videos-field issue.
        addEvidence(techTok, "ENG-OIL-01", jpeg(21), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, "ENG-OIL-01", jpeg(22), "image/jpeg", "PHOTO", 640, 480, null);
        try {
            putAssessment(techTok, eng, "DEFECT_FOUND", 2.0);
            fail("missing required video must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value());
            String body = e.getResponseBodyAsString();
            assertTrue(body.contains("\"videos\""), body);
            assertTrue(body.contains("More video evidence is required"), body);
        }

        // minPhotos=3 with 2 photos -> 422 with a photos-field issue: the photo
        // gate blocks the save exactly like the video gate above (still the
        // same unsaved revision, so no sync conflict).
        rewriteRule("ENG-OIL-01", "DEFECT_FOUND", 3, 0, true);
        try {
            putAssessment(techTok, eng, "DEFECT_FOUND", 2.0);
            fail("missing required photos must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value());
            String body = e.getResponseBodyAsString();
            assertTrue(body.contains("\"photos\""), body);
            assertTrue(body.contains("More photo evidence is required"), body);
        }

        // Adding the missing photo and video satisfies the published rule.
        addEvidence(techTok, "ENG-OIL-01", jpeg(24), "image/jpeg", "PHOTO", 640, 480, null);
        rewriteRule("ENG-OIL-01", "DEFECT_FOUND", 2, 1, false);
        addEvidence(techTok, "ENG-OIL-01", mp4(23), "video/mp4", "VIDEO", 320, 240, 6000);
        JsonNode savedEng = putAssessment(techTok, eng, "DEFECT_FOUND", 2.0);
        assertEquals("DEFECT_FOUND", savedEng.get("resultCode").asText());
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
