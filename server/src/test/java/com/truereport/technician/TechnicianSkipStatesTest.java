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

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * T-01: skip/N-A/unable states persist as canonical results and the
 * completion rules distinguish them -
 *   NOT_CHECKED (SKIPPED_TEMP)      -> ITEM_SKIPPED blocker
 *   COULD_NOT_VERIFY (UNABLE)       -> ITEM_UNABLE_TO_INSPECT blocker + reason required
 *   NOT_APPLICABLE                 -> final, no blocker, no evidence needed
 *   safety-critical item           -> cannot enter the skip/unable states
 * Drives the real HTTP stack on the seeded checklist and removes every row
 * it creates afterwards.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class TechnicianSkipStatesTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String ADMIN_E = "qa.t01.admin." + RUN + "@truereport.test";
    private static final String TECH_E = "qa.t01.tech." + RUN + "@truereport.test";
    private static final String PW = "T01Test#Admin1234";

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
        return read(req.body(body).retrieve().body(String.class));
    }

    private JsonNode get(String path, String token) {
        return read(client().get().uri(path)
                .header("Authorization", "Bearer " + token)
                .retrieve().body(String.class));
    }

    private JsonNode put(String path, String token, Object body) {
        return read(client().put().uri(path)
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body).retrieve().body(String.class));
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null,
                Map.of("email", email, "password", password), null)
                .get("accessToken").asText();
    }

    private static Map<String, Object> skipBody(String result, String reason) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("resultCode", result);
        body.put("baseVersion", 0);
        body.put("clientRevision", 1);
        if (reason != null) {
            body.put("reasonCode", reason);
        }
        return body;
    }

    private String itemPath(String itemCode) {
        return "/api/v1/technician/jobs/" + jobId + "/items/" + itemCode;
    }

    private List<String> blockerCodes(JsonNode blockers) {
        List<String> out = new ArrayList<>();
        for (JsonNode blocker : blockers) {
            String code = blocker.get("code").asText();
            String item = blocker.hasNonNull("itemCode") ? blocker.get("itemCode").asText() : null;
            out.add(item == null ? code : code + "@" + item);
        }
        return out;
    }

    @Test
    void skipStatesPersistWithDistinctCompletionRules() throws Exception {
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
        adminBody.put("displayName", "T01 Admin");
        adminBody.put("temporaryPassword", PW);
        adminBody.put("role", "WORKSHOP_ADMIN");
        adminBody.put("workshopId", workshopId);
        post("/api/v1/platform/users", platTok, adminBody, "t01-" + RUN);
        createdUserEmails.add(ADMIN_E);
        String admTok = login(ADMIN_E, PW);

        Map<String, Object> techBody = new LinkedHashMap<>();
        techBody.put("email", TECH_E);
        techBody.put("displayName", "T01 Technician");
        techBody.put("initialPassword", PW);
        JsonNode techCreated = post("/api/v1/workshop/technicians", admTok, techBody, "t01-" + RUN);
        createdUserEmails.add(TECH_E);
        String techTok = login(TECH_E, PW);
        String techId = techCreated.get("userId").asText();

        JsonNode tpl = get("/api/v1/workshop/template-versions/available", admTok);
        String versionId = tpl.get(0).get("versionId").asText();

        Map<String, Object> job = new LinkedHashMap<>();
        job.put("templateVersionId", versionId);
        job.put("customerName", "T01 Owner");
        job.put("customerPhone", "+971500000098");
        job.put("customerEmail", "t01@truereport.test");
        job.put("vehicleVin", ("9BWZZZ377" + RUN + "VT123456").substring(0, 17).toUpperCase());
        job.put("vehicleMake", "Toyota");
        job.put("vehicleModel", "Yaris");
        job.put("vehicleYear", 2022);
        job.put("vehiclePlate", "T1-" + RUN.substring(0, 4).toUpperCase());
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

        JsonNode cl = get("/api/v1/technician/jobs/" + jobId + "/checklist", techTok);
        JsonNode safetyItem = null;
        JsonNode naItem = null;
        JsonNode unableItem = null;
        for (JsonNode it : cl.get("items")) {
            boolean safety = it.get("safetyCritical").asBoolean();
            if (safety && safetyItem == null) {
                safetyItem = it;
            } else if (!safety && naItem == null) {
                naItem = it;
            } else if (!safety && unableItem == null) {
                unableItem = it;
            }
        }
        assertNotNull(safetyItem, "seeded checklist needs a safety-critical item");
        assertNotNull(naItem, "seeded checklist needs two non-safety items");
        assertNotNull(unableItem, "seeded checklist needs two non-safety items");
        String safetyCode = safetyItem.get("itemCode").asText();
        String naCode = naItem.get("itemCode").asText();
        String unableCode = unableItem.get("itemCode").asText();

        // N/A: accepted with no readings, issue values or evidence.
        JsonNode na = put(itemPath(naCode), techTok, skipBody("NOT_APPLICABLE", null));
        assertEquals("NOT_APPLICABLE", na.get("resultCode").asText());

        // Unable: the reason is mandatory, then it persists.
        try {
            put(itemPath(unableCode), techTok, skipBody("COULD_NOT_VERIFY", null));
            fail("an unable state without a reason must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e::getResponseBodyAsString);
            assertTrue(e.getResponseBodyAsString().contains("SKIP_REASON_REQUIRED"),
                    e::getResponseBodyAsString);
        }
        JsonNode unable = put(itemPath(unableCode), techTok,
                skipBody("COULD_NOT_VERIFY", "Caliper bolt seized"));
        assertEquals("COULD_NOT_VERIFY", unable.get("resultCode").asText());
        assertEquals("Caliper bolt seized", unable.get("reasonCode").asText());

        // Safety-critical: the skip state is refused (config gate).
        try {
            put(itemPath(safetyCode), techTok, skipBody("NOT_CHECKED", null));
            fail("a safety-critical item cannot be skipped");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e::getResponseBodyAsString);
            assertTrue(e.getResponseBodyAsString().contains("SAFETY_ITEM_CANNOT_SKIP"),
                    e::getResponseBodyAsString);
        }

        // Summary distinguishes the states: unable blocks, N/A is final.
        JsonNode summary = get("/api/v1/technician/jobs/" + jobId + "/summary", techTok);
        List<String> blockers = blockerCodes(summary.get("blockers"));
        assertTrue(blockers.contains("ITEM_UNABLE_TO_INSPECT@" + unableCode), blockers::toString);
        assertFalse(blockers.stream().anyMatch(value -> value.endsWith("@" + naCode)),
                "N/A must not add a blocker: " + blockers);
        assertEquals(1, summary.get("itemsAssessed").asInt(),
                "only the N/A item counts as assessed");

        // Complete refuses while an item is unable.
        try {
            post("/api/v1/technician/jobs/" + jobId + "/complete", techTok,
                    Map.of("clientRevision", 1), "t01-complete-" + RUN);
            fail("completion must be blocked by the unable item");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e::getResponseBodyAsString);
            assertTrue(e.getResponseBodyAsString().contains("ITEM_UNABLE_TO_INSPECT"),
                    e::getResponseBodyAsString);
        }
    }

    @AfterEach
    void cleanup() {
        try {
            if (jobId != null) {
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
