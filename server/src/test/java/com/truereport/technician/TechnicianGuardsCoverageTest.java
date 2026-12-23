package com.truereport.technician;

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
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (technician): TechnicianInspectionService guard branches —
 * job list filters/paging, unknown job/item, assessment validation,
 * stale-version conflicts + resolve (KEEP_LOCAL/USE_SERVER/invalid),
 * idempotent replay, sync applied/conflict split, summary/review
 * blockers, signature rules + replay, the evidence init/upload/complete
 * validation matrix (including duplicate-sha rules), assignment
 * accept/decline decisions, and the full complete happy path.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianGuardsCoverageTest {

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
    private JsonNode checklistItems;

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
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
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

    private byte[] png(int seed) throws Exception {
        BufferedImage img = new BufferedImage(320, 240, BufferedImage.TYPE_INT_RGB);
        img.setRGB(seed % 320, seed % 240, (seed * 17) | 0x224466);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(img, "png", out);
        return out.toByteArray();
    }

    private byte[] mp4(int seed) throws Exception {
        java.nio.file.Path vp = Files.createTempFile("fx4vid_" + seed + "_", ".mp4");
        new ProcessBuilder("ffmpeg", "-y", "-v", "error", "-f", "lavfi", "-i",
                "testsrc=duration=6:size=320x240:rate=10", "-vf",
                "hue=h=" + (seed * 37 % 360), "-pix_fmt", "yuv420p", vp.toString())
                .start().waitFor();
        return Files.readAllBytes(vp);
    }

    private String sha(byte[] b) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(b));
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
                issueValues.add(new LinkedHashMap<>(m));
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

    private JsonNode itemByCode(String code) {
        for (JsonNode item : checklistItems) {
            if (item.get("itemCode").asText().equals(code)) {
                return item;
            }
        }
        throw new IllegalStateException("item not in checklist: " + code);
    }

    private int evidenceSeed = 500;

    /** Adds the DTO-declared evidence minimums for one result on one item. */
    private void addEvidenceForResult(JsonNode item, String result) throws Exception {
        String code = item.get("itemCode").asText();
        JsonNode rule = null;
        for (JsonNode candidate : item.get("evidenceRules")) {
            if (result.equals(candidate.path("resultCode").asText())) {
                rule = candidate;
                break;
            }
        }
        if (rule == null) {
            return;
        }
        for (int i = 0; i < rule.path("minPhotos").asInt(0); i++) {
            addEvidence(code, jpeg(evidenceSeed++), "image/jpeg", "PHOTO", 640, 480, null);
        }
        for (int i = 0; i < rule.path("minVideos").asInt(0); i++) {
            addEvidence(code, mp4(evidenceSeed++), "video/mp4", "VIDEO", 320, 240, 6000);
        }
    }

    private JsonNode putAssessment(String itemCode, Map<String, Object> body) {
        return read(client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + itemCode)
                .header("Authorization", "Bearer " + techTok)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve().body(String.class));
    }

    private Map<String, Object> evidenceInitBody(byte[] blob, String mime, String type,
                                                   int width, int height, Integer durationMs) {
        Map<String, Object> init = new LinkedHashMap<>();
        init.put("type", type);
        init.put("mime", mime);
        init.put("bytes", blob.length);
        init.put("sha256", shaSafe(blob));
        init.put("capturedAt", java.time.Instant.now().toString());
        init.put("captureSource", "CAMERA");
        init.put("width", width);
        init.put("height", height);
        if (durationMs != null) {
            init.put("durationMs", durationMs);
        }
        return init;
    }

    private String shaSafe(byte[] blob) {
        try {
            return sha(blob);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private JsonNode initEvidence(String itemCode, Map<String, Object> init) {
        return json("POST", "/api/v1/technician/jobs/" + jobId + "/items/" + itemCode
                + "/evidence/init", techTok, init);
    }

    private String uploadEvidence(String itemCode, String evidenceId, byte[] blob) {
        return client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + itemCode
                        + "/evidence/" + evidenceId + "/content")
                .header("Authorization", "Bearer " + techTok)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(blob).retrieve().body(String.class);
    }

    private void addEvidence(String itemCode, byte[] blob, String mime, String type,
                             int width, int height, Integer durationMs) throws Exception {
        JsonNode inited = initEvidence(itemCode,
                evidenceInitBody(blob, mime, type, width, height, durationMs));
        String ev = inited.get("id").asText();
        uploadEvidence(itemCode, ev, blob);
        json("POST", "/api/v1/technician/jobs/" + jobId + "/items/" + itemCode
                + "/evidence/" + ev + "/complete", techTok, Map.of("captionEn", "fx4"), null);
    }

    private JsonNode createJob(String techId, boolean accept) {
        JsonNode tpl = json("GET", "/api/v1/workshop/template-versions/available", admTok, null);
        String versionId = tpl.get(0).get("versionId").asText();
        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "Fx4 Owner");
        job.put("customerPhone", "+971500000098");
        job.put("customerEmail", "fx4@" + RUN + ".test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "VT123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Yaris");
        job.put("vehicleYear", 2022);
        job.put("vehiclePlate", "FX4-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 10);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("scheduledAt", null);
        job.put("assignedTechnicianId", techId);
        JsonNode created = json("POST", "/api/v1/workshop/jobs", admTok, job, null);
        String id = created.get("id").asText();
        jobIds.add(id);
        if (accept) {
            json("POST", "/api/v1/technician/jobs/" + id + "/accept", techTok,
                    Map.of("version", created.get("version").asInt()), null);
        }
        return created;
    }

    private String techId;

    private String techUserId() {
        return techId;
    }

    private static String ADMIN_EMAIL;
    private static String TECH_EMAIL;

    @BeforeEach
    void setUp() {
        String suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 6);
        ADMIN_EMAIL = "qa.fx4.admin." + RUN + suffix + "@truereport.test";
        TECH_EMAIL = "qa.fx4.tech." + RUN + suffix + "@truereport.test";
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : json("GET", "/api/v1/platform/workshops", platTok, null)) {
            if (w.get("name").asText().equals("Workshop B")) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId, "Workshop B must exist");
        Map<String, Object> adminBody = new LinkedHashMap<>();
        adminBody.put("email", ADMIN_EMAIL);
        adminBody.put("displayName", "Fx4 Admin");
        adminBody.put("temporaryPassword", PW);
        adminBody.put("role", "WORKSHOP_ADMIN");
        adminBody.put("workshopId", workshopId);
        json("POST", "/api/v1/platform/users", platTok, adminBody, "fx4-" + RUN + suffix);
        createdUserEmails.add(ADMIN_EMAIL);
        admTok = login(ADMIN_EMAIL, PW);

        Map<String, Object> techBody = new LinkedHashMap<>();
        techBody.put("email", TECH_EMAIL);
        techBody.put("displayName", "Fx4 Technician");
        techBody.put("initialPassword", PW);
        JsonNode techCreated = json("POST", "/api/v1/workshop/technicians", admTok, techBody,
                "fx4-" + RUN + suffix);
        techId = techCreated.get("userId").asText();
        createdUserEmails.add(TECH_EMAIL);
        techTok = login(TECH_EMAIL, PW);

        JsonNode created = createJob(techUserId(), true);
        jobId = created.get("id").asText();
        checklistItems = json("GET", "/api/v1/technician/jobs/" + jobId + "/checklist",
                techTok, null).get("items");
    }

    @Test
    void listJobsFiltersPagingAndUnknownJobGuards() {
        expectFail("INVALID_FILTER", 400,
                () -> raw("GET", "/api/v1/technician/jobs?status=BOGUS", techTok, null));

        JsonNode page = json("GET", "/api/v1/technician/jobs?status=ASSIGNED&page=0&size=5",
                techTok, null);
        assertTrue(page.path("total").asLong() >= 1, page.toString());
        assertEquals(0, page.path("page").asInt());

        JsonNode one = json("GET", "/api/v1/technician/jobs/" + jobId, techTok, null);
        assertEquals(jobId, one.path("id").asText());

        expectFail("JOB_NOT_FOUND", 404,
                () -> raw("GET", "/api/v1/technician/jobs/" + UUID.randomUUID(), techTok, null));
        expectFail("ITEM_NOT_FOUND", 404,
                () -> raw("PUT", "/api/v1/technician/jobs/" + jobId + "/items/NOPE-99",
                        techTok, assessBody(itemByCode("BRK-PAD-01"), "DEFECT_FOUND", 2.0)));
    }

    @Test
    void assessmentValidationConflictAndResolveLifecycle() throws Exception {
        String code = "BRK-PAD-01";
        JsonNode item = itemByCode(code);

        Map<String, Object> exploded = assessBody(item, "EXPLODED", 2.0);
        expectFail("VALIDATION_FAILED", 422,
                () -> raw("PUT", "/api/v1/technician/jobs/" + jobId + "/items/" + code,
                        techTok, exploded));

        addEvidenceForResult(item, "DEFECT_FOUND");
        JsonNode saved = putAssessment(code, assessBody(item, "DEFECT_FOUND", 2.0));
        assertEquals("DEFECT_FOUND", saved.path("resultCode").asText());

        // Stale baseVersion -> recorded conflict + 409.
        Map<String, Object> stale = assessBody(item, "DEFECT_FOUND", 2.5);
        stale.put("baseVersion", 0);
        stale.put("clientRevision", 99);
        expectFail("SYNC_CONFLICT", 409,
                () -> raw("PUT", "/api/v1/technician/jobs/" + jobId + "/items/" + code,
                        techTok, stale));

        JsonNode conflicts = json("GET", "/api/v1/technician/jobs/" + jobId + "/sync/conflicts",
                techTok, null);
        assertTrue(conflicts.toString().contains(code), conflicts.toString());
        JsonNode one = json("GET", "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + code,
                techTok, null);
        assertEquals(code, one.path("itemCode").asText());
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/TYRE-SET-01", techTok, null));

        expectFail("VALIDATION_FAILED", 400, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + code + "/resolve",
                techTok, Map.of("resolution", "MAYBE")));

        JsonNode serverWins = json("POST",
                "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + code + "/resolve",
                techTok, Map.of("resolution", "USE_SERVER"));
        assertEquals("DEFECT_FOUND", serverWins.path("resultCode").asText(),
                "USE_SERVER returns the stored assessment");

        // No open conflict anymore: KEEP_LOCAL is a 404.
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + code + "/resolve",
                techTok, Map.of("resolution", "KEEP_LOCAL")));

        // Conflict again, then KEEP_LOCAL reapplies the local payload.
        expectFail("SYNC_CONFLICT", 409,
                () -> raw("PUT", "/api/v1/technician/jobs/" + jobId + "/items/" + code,
                        techTok, stale));
        JsonNode localWins = json("POST",
                "/api/v1/technician/jobs/" + jobId + "/sync/conflicts/" + code + "/resolve",
                techTok, Map.of("resolution", "KEEP_LOCAL"));
        assertEquals("DEFECT_FOUND", localWins.path("resultCode").asText());
    }

    @Test
    void scoreToleranceAndOverrideReason() throws Exception {
        String code = "BRK-PAD-01";
        String itemVersionId = itemByCode(code).get("itemVersionId").asText();
        String bandId = UUID.randomUUID().toString();
        // The pin freezes score bands at job creation, so configure one first
        // and pin a fresh job against it (removed again in the finally block).
        jdbc.update("DELETE FROM platform_score_bands WHERE item_version_id = ? AND result_code = ?",
                itemVersionId, "DEFECT_FOUND");
        jdbc.update("""
                INSERT INTO platform_score_bands
                    (id, item_version_id, result_code, min_score, max_score, default_score,
                     sort_order, created_at, updated_at)
                VALUES (?, ?, 'DEFECT_FOUND', 30, 50, 40, 0, NOW(6), NOW(6))
                """, bandId, itemVersionId);
        try {
            JsonNode created = createJob(techUserId(), true);
            jobId = created.get("id").asText();
            checklistItems = json("GET", "/api/v1/technician/jobs/" + jobId + "/checklist",
                    techTok, null).get("items");
            JsonNode item = itemByCode(code);
            addEvidenceForResult(item, "DEFECT_FOUND");

            // Exact resolved score (the band default): accepted, no reason stored.
            Map<String, Object> exact = assessBody(item, "DEFECT_FOUND", 2.0);
            exact.put("score", 40);
            JsonNode saved = putAssessment(code, exact);
            assertEquals(40, saved.path("score").asInt(), saved.toString());
            assertTrue(isAbsentOrNull(saved, "scoreOverrideReason"), saved.toString());

            // A different in-band score is an override: the reason is required.
            Map<String, Object> override = assessBody(item, "DEFECT_FOUND", 2.0);
            override.put("baseVersion", saved.path("version").asInt());
            override.put("clientRevision", 2);
            override.put("score", 45);
            expectFail("SCORE_OVERRIDE_REASON_REQUIRED", 422, () -> raw("PUT",
                    "/api/v1/technician/jobs/" + jobId + "/items/" + code, techTok, override));
            override.put("scoreOverrideReason", "   ");
            expectFail("SCORE_OVERRIDE_REASON_REQUIRED", 422, () -> raw("PUT",
                    "/api/v1/technician/jobs/" + jobId + "/items/" + code, techTok, override));

            // Outside the configured band stays rejected even with a reason.
            Map<String, Object> outOfBand = new LinkedHashMap<>(override);
            outOfBand.put("score", 60);
            outOfBand.put("scoreOverrideReason", "outside the band");
            expectFail("SCORE_OUT_OF_BAND", 422, () -> raw("PUT",
                    "/api/v1/technician/jobs/" + jobId + "/items/" + code, techTok, outOfBand));

            // Override with a reason: accepted and served back.
            override.put("scoreOverrideReason", "Pads still serviceable");
            JsonNode savedOverride = putAssessment(code, override);
            assertEquals(45, savedOverride.path("score").asInt(), savedOverride.toString());
            assertEquals("Pads still serviceable",
                    savedOverride.path("scoreOverrideReason").asText(), savedOverride.toString());

            // Back to the resolved score: the stored reason is cleared.
            Map<String, Object> back = assessBody(item, "DEFECT_FOUND", 2.0);
            back.put("baseVersion", savedOverride.path("version").asInt());
            back.put("clientRevision", 3);
            back.put("score", 40);
            JsonNode cleared = putAssessment(code, back);
            assertTrue(isAbsentOrNull(cleared, "scoreOverrideReason"), cleared.toString());
        } finally {
            jdbc.update("DELETE FROM platform_score_bands WHERE id = ?", bandId);
        }
    }

    @Test
    void idempotentReplayAndSyncEndpointSplit() throws Exception {
        String code = "TYRE-SET-01";
        JsonNode item = itemByCode(code);
        addEvidenceForResult(item, "ATTENTION_RECOMMENDED");
        Map<String, Object> body = assessBody(item, "ATTENTION_RECOMMENDED", 4.0);
        String key = "fx4-idem-" + RUN;
        JsonNode first = read(client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code)
                .header("Authorization", "Bearer " + techTok)
                .header("Idempotency-Key", key)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve().body(String.class));
        JsonNode replay = read(client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code)
                .header("Authorization", "Bearer " + techTok)
                .header("Idempotency-Key", key)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve().body(String.class));
        assertEquals(first.path("version").asInt(), replay.path("version").asInt(),
                "idempotent replay returns the stored response");

        addEvidenceForResult(itemByCode("BRK-PAD-01"), "DEFECT_FOUND");
        Map<String, Object> good = new LinkedHashMap<>(assessBody(itemByCode("BRK-PAD-01"),
                "DEFECT_FOUND", 2.0));
        good.put("itemCode", "BRK-PAD-01");
        good.put("idempotencyKey", "fx4-sync-1-" + RUN);
        Map<String, Object> stale = new LinkedHashMap<>(assessBody(item, "ATTENTION_RECOMMENDED", 4.0));
        stale.put("itemCode", code);
        stale.put("baseVersion", 0);
        stale.put("clientRevision", 42);
        Map<String, Object> blank = new LinkedHashMap<>();
        blank.put("itemCode", " ");
        JsonNode sync = json("POST", "/api/v1/technician/jobs/" + jobId + "/sync", techTok,
                Map.of("mutations", List.of(blank, good, stale)));
        assertEquals(1, sync.path("applied").size(), sync.toString());
        assertEquals(1, sync.path("conflicts").size(), sync.toString());
        assertEquals(code, sync.path("conflicts").get(0).path("itemCode").asText());
    }

    @Test
    void summaryReviewBlockersAndCompleteBlocked() {
        JsonNode summary = json("GET", "/api/v1/technician/jobs/" + jobId + "/summary",
                techTok, null);
        assertTrue(summary.path("blockers").toString().contains("ITEM_NOT_ASSESSED"),
                summary.toString());
        assertTrue(summary.path("blockers").toString().contains("SIGNATURE_MISSING"),
                summary.toString());
        assertEquals(0, summary.path("assessedCount").asInt());

        JsonNode review = json("GET", "/api/v1/technician/jobs/" + jobId + "/review",
                techTok, null);
        assertTrue(review.path("blockers").toString().contains("ITEM_NOT_ASSESSED"));

        expectFail("COMPLETION_BLOCKED", 422,
                () -> raw("POST", "/api/v1/technician/jobs/" + jobId + "/complete",
                        techTok, Map.of("clientRevision", 1)));
    }

    @Test
    void signatureRulesReplayAndMethodGuard() throws Exception {
        String pngB64 = Base64.getEncoder().encodeToString(png(7));
        Map<String, Object> valid = Map.of(
                "signerName", "Fx4 Tech", "deviceId", "fx4-device",
                "mime", "image/png", "signatureBase64", pngB64);

        expectFail("SIGNATURE_INVALID", 422, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/signature", techTok,
                Map.of("signerName", "", "deviceId", "fx4-device",
                        "mime", "image/png", "signatureBase64", pngB64)));

        JsonNode signed = json("POST", "/api/v1/technician/jobs/" + jobId + "/signature",
                techTok, valid, "fx4-sig-" + RUN);
        assertEquals("DRAWN", signed.path("method").asText());
        assertTrue(signed.path("signatureHash").asText().length() == 64);

        JsonNode replay = json("POST", "/api/v1/technician/jobs/" + jobId + "/signature",
                techTok, Map.of("signerName", "Someone Else", "deviceId", "other",
                        "mime", "image/png", "signatureBase64", pngB64), "fx4-sig-" + RUN);
        assertEquals(signed.path("signatureHash").asText(), replay.path("signatureHash").asText(),
                "idempotent replay returns the stored signature");

        Map<String, Object> badMethod = new LinkedHashMap<>(valid);
        badMethod.put("method", "SMOKE_SIGNAL");
        expectFail("SIGNATURE_INVALID", 422, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/signature", techTok, badMethod));
    }

    @Test
    void evidenceValidationUploadCompleteDeleteMatrix() throws Exception {
        String code = "BRK-PAD-01";
        byte[] jpeg = jpeg(31);

        // Init validation matrix.
        Map<String, Object> bad = evidenceInitBody(jpeg, "audio/mpeg", "AUDIO", 640, 480, null);
        expectFail("EVIDENCE_INVALID", 422, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/init",
                techTok, bad));
        assertTrue(invalidInitContains(code, evidenceInitBody(jpeg, "image/gif", "PHOTO", 640, 480, null),
                "MIME_NOT_ALLOWED"));
        Map<String, Object> zeroBytes = evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null);
        zeroBytes.put("bytes", 0);
        assertTrue(invalidInitContains(code, zeroBytes, "BYTES_INVALID"));
        Map<String, Object> badSha = evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null);
        badSha.put("sha256", "xyz");
        assertTrue(invalidInitContains(code, badSha, "SHA_INVALID"));
        Map<String, Object> noCapture = evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null);
        noCapture.remove("capturedAt");
        assertTrue(invalidInitContains(code, noCapture, "CAPTURED_AT_REQUIRED"));
        Map<String, Object> staleCapture = evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null);
        staleCapture.put("capturedAt", "2000-01-01T00:00:00Z");
        assertTrue(invalidInitContains(code, staleCapture, "CAPTURED_AT_OUT_OF_WINDOW"));
        assertTrue(invalidInitContains(code,
                evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 100, 100, null), "RESOLUTION_TOO_LOW"));
        assertTrue(invalidInitContains(code,
                evidenceInitBody(jpeg, "video/mp4", "VIDEO", 320, 240, 1000), "DURATION_INVALID"));
        // DOCUMENT evidence: PDF is the displayable type; a non-document mime or
        // a body over the 20 MB document cap is rejected before any upload.
        byte[] pdf = "%PDF-1.4\n1 0 obj\n<<>>\nendobj\n%%EOF\n"
                .getBytes(java.nio.charset.StandardCharsets.US_ASCII);
        assertTrue(invalidInitContains(code,
                evidenceInitBody(pdf, "text/plain", "DOCUMENT", 0, 0, null), "MIME_NOT_ALLOWED"));
        Map<String, Object> oversizedDocument =
                evidenceInitBody(pdf, "application/pdf", "DOCUMENT", 0, 0, null);
        oversizedDocument.put("bytes", 20L * 1024 * 1024 + 1);
        assertTrue(invalidInitContains(code, oversizedDocument, "BYTES_INVALID"));

        // Valid init -> PENDING; re-init with same sha returns the same row.
        JsonNode inited = initEvidence(code, evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null));
        String evId = inited.get("id").asText();
        assertEquals("PENDING", inited.path("status").asText());
        JsonNode again = initEvidence(code, evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null));
        assertEquals(evId, again.get("id").asText(), "pending duplicate init is idempotent");

        // Upload guards.
        expectFail("EVIDENCE_SIZE_MISMATCH", 422, () -> uploadEvidenceRaw(code, evId,
                new byte[]{1, 2, 3}));
        byte[] sameSizeWrong = jpeg.clone();
        sameSizeWrong[sameSizeWrong.length - 1] ^= 0x5A;
        expectFail("EVIDENCE_HASH_MISMATCH", 422, () -> uploadEvidenceRaw(code, evId, sameSizeWrong));

        // Complete before upload -> conflict; content before upload -> 404.
        expectFail("EVIDENCE_NOT_COMPLETABLE", 409, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId
                        + "/complete", techTok, Map.of()));
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId
                        + "/content", techTok, null));

        uploadEvidence(code, evId, jpeg);
        expectFail("EVIDENCE_NOT_UPLOADABLE", 409, () -> uploadEvidenceRaw(code, evId, jpeg));

        String posterB64 = Base64.getEncoder().encodeToString(png(9));
        expectFail("EVIDENCE_INVALID", 422, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId
                        + "/complete", techTok, Map.of("posterBase64", "%%%not-base64%%%")));
        JsonNode completed = json("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId
                        + "/complete", techTok, Map.of("posterBase64", posterB64));
        assertEquals("VERIFIED", completed.path("status").asText());

        ResponseEntity<byte[]> content = client().get()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId
                        + "/content")
                .header("Authorization", "Bearer " + techTok)
                .retrieve().toEntity(byte[].class);
        assertTrue(java.util.Arrays.equals(jpeg, content.getBody()));

        // DOCUMENT evidence: a real PDF uploads, completes, and reads back byte-identical.
        JsonNode docInit = initEvidence(code,
                evidenceInitBody(pdf, "application/pdf", "DOCUMENT", 0, 0, null));
        String docId = docInit.get("id").asText();
        uploadEvidence(code, docId, pdf);
        JsonNode docCompleted = json("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + docId
                        + "/complete", techTok, Map.of(), null);
        assertEquals("VERIFIED", docCompleted.path("status").asText());
        ResponseEntity<byte[]> docContent = client().get()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + docId
                        + "/content")
                .header("Authorization", "Bearer " + techTok)
                .retrieve().toEntity(byte[].class);
        assertTrue(java.util.Arrays.equals(pdf, docContent.getBody()));

        // Verified sha cannot be re-inited on same or another item.
        expectFail("DUPLICATE_EVIDENCE", 409, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/init",
                techTok, evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null)));
        expectFail("DUPLICATE_EVIDENCE", 409, () -> raw("POST",
                "/api/v1/technician/jobs/" + jobId + "/items/TYRE-SET-01/evidence/init",
                techTok, evidenceInitBody(jpeg, "image/jpeg", "PHOTO", 640, 480, null)));

        // Garbage bytes rejected by the content inspector (fresh init).
        byte[] garbage = "definitely not a jpeg file".getBytes(java.nio.charset.StandardCharsets.UTF_8);
        JsonNode garbageInit = initEvidence(code,
                evidenceInitBody(garbage, "image/jpeg", "PHOTO", 640, 480, null));
        expectFail("EVIDENCE_CONTENT_REJECTED", 422,
                () -> uploadEvidenceRaw(code, garbageInit.get("id").asText(), garbage));

        // Delete lifecycle.
        raw("DELETE", "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/"
                + evId, techTok, null);
        JsonNode listed = json("GET", "/api/v1/technician/jobs/" + jobId + "/items/" + code
                + "/evidence", techTok, null);
        assertTrue(!listed.toString().contains(evId), "deleted evidence leaves the list");
        expectFail("NOT_FOUND", 404, () -> raw("DELETE",
                "/api/v1/technician/jobs/" + jobId + "/items/" + code + "/evidence/" + evId,
                techTok, null));
    }

    private static boolean isAbsentOrNull(JsonNode node, String field) {
        JsonNode value = node.get(field);
        return value == null || value.isNull();
    }

    private boolean invalidInitContains(String itemCode, Map<String, Object> body, String fragment) {
        try {
            initEvidence(itemCode, body);
            return false;
        } catch (HttpClientErrorException e) {
            return e.getStatusCode().value() == 422
                    && e.getResponseBodyAsString().contains(fragment);
        }
    }

    private String uploadEvidenceRaw(String itemCode, String evidenceId, byte[] blob) {
        return client().put()
                .uri("/api/v1/technician/jobs/" + jobId + "/items/" + itemCode
                        + "/evidence/" + evidenceId + "/content")
                .header("Authorization", "Bearer " + techTok)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(blob).retrieve().body(String.class);
    }

    @Test
    void assignmentAcceptDeclineDecisions() {
        JsonNode job2 = createJob(techUserId(), false);
        String job2Id = job2.get("id").asText();
        int v2 = job2.get("version").asInt();

        expectFail("DECLINE_REASON_REQUIRED", 422, () -> raw("POST",
                "/api/v1/technician/jobs/" + job2Id + "/decline", techTok, Map.of("version", v2)));
        expectFail("VERSION_CONFLICT", 409, () -> raw("POST",
                "/api/v1/technician/jobs/" + job2Id + "/accept", techTok,
                Map.of("version", v2 + 99)));

        JsonNode accepted = json("POST", "/api/v1/technician/jobs/" + job2Id + "/accept",
                techTok, Map.of("version", v2));
        assertEquals("ACCEPTED", accepted.path("assignmentStatus").asText());

        JsonNode acceptedAgain = json("POST", "/api/v1/technician/jobs/" + job2Id + "/accept",
                techTok, Map.of("version", 0));
        assertEquals("ACCEPTED", acceptedAgain.path("assignmentStatus").asText(),
                "re-accept is idempotent");

        expectFail("ASSIGNMENT_NOT_INVITED", 409, () -> raw("POST",
                "/api/v1/technician/jobs/" + job2Id + "/decline", techTok,
                Map.of("version", 0, "reason", "too late")));

        JsonNode job3 = createJob(techUserId(), false);
        String job3Id = job3.get("id").asText();
        ResponseEntity<String> declined = raw("POST",
                "/api/v1/technician/jobs/" + job3Id + "/decline", techTok,
                Map.of("version", job3.get("version").asInt(), "reason", "Too far away"));
        assertEquals(204, declined.getStatusCode().value(), "decline returns No Content");
        expectFail("JOB_NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/technician/jobs/" + job3Id + "/decline", techTok,
                Map.of("version", 0, "reason", "again")));
    }

    /** Saves one band-consistent assessment (with its evidence) for every item. */
    private void assessEveryItem() throws Exception {
        String[][] trials = {
                {"NO_ISSUE_OBSERVED", "9.0"},
                {"NO_ISSUE_OBSERVED", "5.0"},
                {"ATTENTION_RECOMMENDED", "5.0"},
                {"ATTENTION_RECOMMENDED", "4.0"},
                {"DEFECT_FOUND", "2.0"},
                {"DEFECT_FOUND", "9.0"},
                {"DEFECT_FOUND", "5.0"},
        };
        for (JsonNode item : checklistItems) {
            String code = item.get("itemCode").asText();
            boolean saved = false;
            for (String[] trial : trials) {
                addEvidenceForResult(item, trial[0]);
                Map<String, Object> body = assessBody(item, trial[0],
                        Double.parseDouble(trial[1]));
                JsonNode rule = null;
                for (JsonNode candidate : item.get("evidenceRules")) {
                    if (trial[0].equals(candidate.path("resultCode").asText())) {
                        rule = candidate;
                        break;
                    }
                }
                int minNotes = rule == null ? 0 : rule.path("minNotesChars").asInt(0);
                if (minNotes > 0 && item.path("allowFreeTextNote").asBoolean(true)) {
                    body.put("notesEn", "x".repeat(minNotes));
                }
                try {
                    putAssessment(code, body);
                    saved = true;
                    break;
                } catch (HttpClientErrorException e) {
                    if (e.getStatusCode().value() != 422) {
                        throw e;
                    }
                }
            }
            assertTrue(saved, "some band-consistent assessment accepted for " + code);
        }
    }

    /** Captures the customer signature, then completes with the given revision. */
    private JsonNode signAndComplete(long clientRevision, String idempotencyKey)
            throws Exception {
        String pngB64 = Base64.getEncoder().encodeToString(png(3));
        json("POST", "/api/v1/technician/jobs/" + jobId + "/signature", techTok,
                Map.of("signerName", "Fx4 Tech", "deviceId", "fx4-device",
                        "mime", "image/png", "signatureBase64", pngB64), null);
        return json("POST", "/api/v1/technician/jobs/" + jobId + "/complete",
                techTok, Map.of("clientRevision", clientRevision), idempotencyKey);
    }

    @Test
    void completeHappyPathThenJobIsNotEditable() throws Exception {
        assessEveryItem();
        JsonNode completed = signAndComplete(1L, "fx4-complete-" + RUN);
        assertEquals("PENDING_REVIEW", completed.path("status").asText(), completed.toString());
        assertTrue(completed.path("score").isNumber(), completed.toString());

        JsonNode replay = json("POST", "/api/v1/technician/jobs/" + jobId + "/complete",
                techTok, Map.of("clientRevision", 1), "fx4-complete-" + RUN);
        assertEquals(completed.path("score").asInt(), replay.path("score").asInt());

        expectFail("JOB_NOT_EDITABLE", 409, () -> raw("PUT",
                "/api/v1/technician/jobs/" + jobId + "/items/BRK-PAD-01", techTok,
                assessBody(itemByCode("BRK-PAD-01"), "NO_ISSUE_OBSERVED", 9.0)));
    }

    /**
     * REC-22: the technician lifecycle end to end over HTTP - invitation,
     * accept, explicit Start (idempotent), execution, sign-off/complete,
     * workshop approval, consent and publication of the report.
     */
    @Test
    void assignedJobLifecycleFromInvitationToPublishedReport() throws Exception {
        JsonNode invited = createJob(techUserId(), false);
        jobId = invited.get("id").asText();
        expectFail("ASSIGNMENT_NOT_ACCEPTED", 409,
                () -> raw("POST", "/api/v1/technician/jobs/" + jobId + "/start", techTok, null));

        json("POST", "/api/v1/technician/jobs/" + jobId + "/accept", techTok,
                Map.of("version", invited.get("version").asInt()), null);

        JsonNode started = json("POST", "/api/v1/technician/jobs/" + jobId + "/start",
                techTok, null);
        assertEquals("IN_PROGRESS", started.path("status").asText(), started.toString());
        assertFalse(started.path("startedAt").isNull(), started.toString());
        JsonNode restarted = json("POST", "/api/v1/technician/jobs/" + jobId + "/start",
                techTok, null);
        assertEquals(started.path("version").asInt(), restarted.path("version").asInt(),
                "a second Start is a no-op");
        assertEquals(started.path("startedAt").asText(), restarted.path("startedAt").asText());

        checklistItems = json("GET", "/api/v1/technician/jobs/" + jobId + "/checklist",
                techTok, null).get("items");
        assessEveryItem();
        JsonNode completed = signAndComplete(1L, "fx4-life-complete-" + RUN);
        assertEquals("PENDING_REVIEW", completed.path("status").asText(), completed.toString());

        JsonNode job = json("GET", "/api/v1/workshop/jobs/" + jobId, admTok, null);
        JsonNode approved = json("POST", "/api/v1/workshop/jobs/" + jobId + "/approve", admTok,
                Map.of("version", job.path("version").asInt()), "fx4-life-approve-" + RUN);
        assertEquals("APPROVED", approved.path("status").asText(), approved.toString());

        JsonNode consented = json("PUT", "/api/v1/workshop/jobs/" + jobId + "/consent", admTok,
                Map.of("consentGranted", true, "reason", "Customer granted consent",
                        "version", approved.path("version").asInt()));
        assertTrue(consented.path("consentGranted").asBoolean(), consented.toString());

        JsonNode published = json("POST", "/api/v1/workshop/jobs/" + jobId + "/publish", admTok,
                Map.of(), "fx4-life-publish-" + RUN);
        assertEquals("ACTIVE", published.path("status").asText(), published.toString());
        assertFalse(published.path("token").asText().isBlank(), published.toString());
    }

    @AfterEach
    void cleanup() {
        try {
            for (String targetJob : jobIds) {
                for (String k : jdbc.queryForList(
                        "SELECT normalized_key FROM platform_evidence_assets WHERE job_id = ?",
                        String.class, targetJob)) {
                    try {
                        storage.delete(k);
                    } catch (RuntimeException ignored) {
                    }
                }
                for (String k : jdbc.queryForList(
                        "SELECT d.storage_key FROM platform_report_documents d"
                                + " JOIN platform_report_versions v ON v.id = d.report_version_id"
                                + " WHERE v.job_id = ?",
                        String.class, targetJob)) {
                    if (k == null) {
                        continue;
                    }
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
                            "platform_job_submissions", "platform_public_links",
                            "platform_report_documents", "platform_report_versions",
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
                jdbc.update("DELETE FROM totp_recovery_codes WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
            }
        } catch (RuntimeException ignored) {
        }
    }
}
