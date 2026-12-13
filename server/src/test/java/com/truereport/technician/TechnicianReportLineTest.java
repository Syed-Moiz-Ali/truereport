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
import org.springframework.web.client.RestClient;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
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
 * J12 Phase 1 + 2: verifies ACTION/URGENCY fields on seeded items and generated
 * reportLine in GET /checklist and PUT /items/{code} in EN and AR.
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
class TechnicianReportLineTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.j12.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.j12.tech." + RUN + "@truereport.test";
    private static final String PW = "J12Test#1234";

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

    private JsonNode put(String path, String token, String lang, Object body, String idem) {
        var req = client().put().uri(path).contentType(MediaType.APPLICATION_JSON)
                .header("Authorization", "Bearer " + token);
        if (lang != null) {
            req.header("Accept-Language", lang);
        }
        if (idem != null) {
            req.header("Idempotency-Key", idem);
        }
        return read(req.body(body).retrieve().body(String.class));
    }

    private JsonNode get(String path, String token, String lang) {
        var req = client().get().uri(path).header("Authorization", "Bearer " + token);
        if (lang != null) {
            req.header("Accept-Language", lang);
        }
        return read(req.retrieve().body(String.class));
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
                tok, Map.of("captionEn", "j12 evidence"), null);
    }

    @Test
    void checklistIncludesActionUrgencyAndReturnsReportLineInEnAndAr() throws Exception {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());
        String workshopId = null;
        for (JsonNode w : get("/api/v1/platform/workshops", platTok, "en")) {
            if ("Workshop B".equals(w.get("name").asText())) {
                workshopId = w.get("id").asText();
            }
        }
        assertNotNull(workshopId);

        post("/api/v1/platform/users", platTok, Map.of(
                "email", ADMIN_E,
                "displayName", "J12 Admin",
                "temporaryPassword", PW,
                "role", "WORKSHOP_ADMIN",
                "workshopId", workshopId), "j12-adm-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        String techId = post("/api/v1/workshop/technicians", admTok, Map.of(
                "email", TECH_E,
                "displayName", "J12 Tech",
                "initialPassword", PW), "j12-t1-" + RUN).get("userId").asText();
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);

        String versionId = get("/api/v1/workshop/template-versions/available", admTok, "en")
                .get(0).get("versionId").asText();
        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "J12 Owner");
        job.put("customerPhone", "+971500000112");
        job.put("customerEmail", "j12@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "JB123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Camry");
        job.put("vehicleYear", 2023);
        job.put("vehiclePlate", "J12-" + RUN.substring(0, 4).toUpperCase());
        job.put("odometerValue", 25);
        job.put("odometerUnit", "KM");
        job.put("transmission", "AUTOMATIC");
        job.put("fuelType", "PETROL");
        job.put("preferredLanguage", "en");
        job.put("assignedTechnicianId", techId);
        JsonNode created = post("/api/v1/workshop/jobs", admTok, job, null);
        jobId = created.get("id").asText();
        post("/api/v1/technician/jobs/" + jobId + "/accept", techTok,
                Map.of("version", created.get("version").asInt()), null);

        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok, "en");
        JsonNode sampleItem = null;
        for (JsonNode it : cl.get("items")) {
            if (!it.hasNonNull("measurementUnit")) {
                sampleItem = it;
                break;
            }
        }
        assertNotNull(sampleItem);
        String itemCode = sampleItem.get("itemCode").asText();

        boolean hasAction = false;
        boolean hasUrgency = false;
        String actionCode = null;
        String urgencyCode = null;
        for (JsonNode f : sampleItem.get("issueFields")) {
            String fc = f.get("fieldCode").asText();
            if ("ACTION".equals(fc)) {
                hasAction = true;
                assertFalse(f.get("required").asBoolean());
                actionCode = f.get("allowedOptionCodes").get(0).asText();
            } else if ("URGENCY".equals(fc)) {
                hasUrgency = true;
                assertFalse(f.get("required").asBoolean());
                urgencyCode = f.get("allowedOptionCodes").get(0).asText();
            }
        }
        assertTrue(hasAction, "Seeded item must include ACTION");
        assertTrue(hasUrgency, "Seeded item must include URGENCY");
        assertNotNull(actionCode);
        assertNotNull(urgencyCode);

        addEvidence(techTok, itemCode, jpeg(), "image/jpeg", "PHOTO", 640, 480, null);
        addEvidence(techTok, itemCode, mp4(), "video/mp4", "VIDEO", 320, 240, 6000L);

        List<Map<String, Object>> issueVals = List.of(
                Map.of("fieldCode", "ISSUE_TYPE", "optionValueCode", "WORN"),
                Map.of("fieldCode", "LOCATION", "optionValueCode", "ENGINE_BAY"),
                Map.of("fieldCode", "SEVERITY", "optionValueCode", "MINOR"),
                Map.of("fieldCode", "ACTION", "optionValueCode", actionCode),
                Map.of("fieldCode", "URGENCY", "optionValueCode", urgencyCode));

        JsonNode savedEn = put("/api/v1/technician/jobs/" + jobId + "/items/" + itemCode,
                techTok, "en", Map.of(
                        "baseVersion", 0,
                        "clientRevision", 100L,
                        "resultCode", "ATTENTION_RECOMMENDED",
                        "issueValues", issueVals), "j12-save-" + RUN);
        String lineEn = savedEn.path("reportLine").asText();
        assertTrue(lineEn.contains("Engine Bay — Worn."),
                "Unexpected EN reportLine: [" + lineEn + "] savedEn=" + savedEn);
        assertTrue(lineEn.contains("Action:"), "Expected Action in EN reportLine: " + lineEn);
        assertTrue(lineEn.contains("Urgency:"), "Expected Urgency in EN reportLine: " + lineEn);
        assertFalse(lineEn.contains("Minor"), "Severity must not be in reportLine");

        JsonNode clAr = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok, "ar");
        String lineAr = null;
        for (JsonNode it : clAr.get("items")) {
            if (itemCode.equals(it.get("itemCode").asText())) {
                lineAr = it.path("assessment").path("reportLine").asText();
                break;
            }
        }
        assertNotNull(lineAr);
        assertTrue(lineAr.contains("الإجراء:"), "Expected Arabic Action in reportLine: " + lineAr);
        assertTrue(lineAr.contains("الأولوية:"), "Expected Arabic Urgency in reportLine: " + lineAr);
    }

    @AfterEach
    void cleanup() {
        try {
            if (jobId != null) {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
                try {
                    for (String t : List.of("platform_evidence_assets", "platform_assessment_issue_values",
                            "platform_assessments", "platform_job_assignments",
                            "platform_job_checklists", "platform_job_status_history")) {
                        jdbc.update("DELETE FROM " + t + " WHERE job_id = ?", jobId);
                    }
                    jdbc.update("DELETE FROM platform_jobs WHERE id = ?", jobId);
                } finally {
                    jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
                }
            }
            for (String email : createdUserEmails) {
                jdbc.update("DELETE FROM workshop_memberships WHERE user_id IN "
                        + "(SELECT id FROM users WHERE email_normalized = ?)", email);
                jdbc.update("DELETE FROM users WHERE email_normalized = ?", email);
            }
        } catch (Exception ignored) {
        }
    }
}
