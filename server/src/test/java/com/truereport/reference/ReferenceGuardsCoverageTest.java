package com.truereport.reference;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
import org.junit.jupiter.api.AfterEach;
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

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (reference): publish lifecycles for status and enum domains
 * (DRAFT -> PUBLISHED fixtures), retired-row update refusal, enum reorder,
 * dropdown labelKey-vs-literal + parentCode mapping, visibleFor client
 * filtering, enum impact, and ReferenceSeeder idempotent repair
 * (deleted set reinserted, admin-edited label preserved).
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class ReferenceGuardsCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ReferenceSeeder seeder;

    @LocalServerPort
    private int port;

    private final List<String> fixtureCodes = new ArrayList<>();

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

    private ResponseEntity<String> raw(String method, String path, String token, Object body) {
        var req = switch (method) {
            case "GET" -> client().get().uri(path);
            case "POST" -> client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
            case "PUT" -> client().put().uri(path).contentType(MediaType.APPLICATION_JSON);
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

    private String tokenOf(String email) {
        return json("POST", "/api/v1/auth/login", null,
                Map.of("email", email, "password", TestCredentials.devSeedPassword()))
                .get("accessToken").asText();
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

    private String setId(String setCode) {
        return jdbc.queryForObject("SELECT id FROM platform_option_sets WHERE code = ?",
                String.class, setCode);
    }

    private void insertValue(String setCode, String code, String label, String status,
                             String metadataJson) {
        fixtureCodes.add(code);
        jdbc.update("""
                INSERT INTO platform_option_values
                    (id, option_set_id, code, label, label_key, status, sort_order,
                     metadata_json, created_at, updated_at, version)
                VALUES (?, ?, ?, ?, ?, ?, 950, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """,
                UUID.randomUUID().toString(), setId(setCode), code, label, label, status,
                metadataJson);
    }

    private static String metadata(String visibleFor) {
        return "{\"tone\":\"neutral\",\"icon\":\"circle\",\"selectable\":true,"
                + "\"visibleFor\":[\"" + visibleFor + "\"],\"allowedNext\":[]}";
    }

    @Test
    void publishStatusAndEnumFromDraft() {
        String plat = tokenOf("platform@truereport.test");
        String draftCode = "FX4DRAFT" + RUN;
        insertValue("JOB_STATUS", draftCode, "common.cancel", "DRAFT",
                metadata("platform_admin"));

        JsonNode published = json("POST", "/api/v1/reference/statuses/job/" + draftCode + "/publish",
                plat, null);
        assertEquals("PUBLISHED", published.path("status").asText(), published.toString());

        String enumCodeReq = "FX4SEV" + RUN;
        insertValue("SEVERITY", enumCodeReq, "common.cancel", "DRAFT",
                metadata("platform_admin"));
        JsonNode enumPublished = json("POST",
                "/api/v1/reference/enums/severity/" + enumCodeReq + "/publish", plat, null);
        assertEquals("PUBLISHED", enumPublished.path("status").asText());

        JsonNode impact = json("GET", "/api/v1/reference/severity/MINOR/impact", plat, null);
        assertTrue(impact.isObject(), impact.toString());
    }

    @Test
    void retiredUpdateRefusedAndEnumCodeImmutable() {
        String plat = tokenOf("platform@truereport.test");
        String retiredCode = "FX4RET" + RUN;
        insertValue("JOB_STATUS", retiredCode, "common.cancel", "RETIRED",
                metadata("platform_admin"));

        Map<String, Object> body = Map.of(
                "labelKey", "common.cancel", "tone", "neutral", "icon", "circle",
                "order", 1, "selectable", true, "visibleFor", List.of("platform_admin"));
        expectFail("REFERENCE_RETIRED", 409, () -> raw("PUT",
                "/api/v1/reference/statuses/job/" + retiredCode, plat, body));
        expectFail("CODE_IMMUTABLE", 422, () -> raw("PUT",
                "/api/v1/reference/enums/severity/MINOR", plat,
                new java.util.HashMap<>(Map.of(
                        "labelKey", "common.cancel", "tone", "neutral", "icon", "circle",
                        "order", 1, "selectable", true,
                        "visibleFor", List.of("platform_admin"), "code", "RENAMED"))));
    }

    @Test
    void dropdownLabelMappingAndVisibleForFiltering() {
        String plat = tokenOf("platform@truereport.test");
        String tech = tokenOf("tech.a@truereport.test");
        String wsA = tokenOf("admin.a@truereport.test");

        String keyCode = "FX4KEY" + RUN;
        insertValue("ISSUE_TYPE", keyCode, "option.issueType.worn", "ACTIVE", "{}");
        String literalCode = "FX4LIT" + RUN;
        insertValue("ISSUE_TYPE", literalCode, "Plain fx4 label", "ACTIVE",
                "{\"parentCode\":\"PARENT1\"}");

        JsonNode dropdowns = json("GET", "/api/v1/reference/dropdowns/ISSUE_TYPE", plat, null);
        JsonNode keyRow = findByCode(dropdowns, keyCode);
        JsonNode literalRow = findByCode(dropdowns, literalCode);
        assertTrue(keyRow != null && literalRow != null, dropdowns.toString());
        assertEquals("option.issueType.worn", keyRow.path("labelKey").asText());
        assertEquals("Plain fx4 label", literalRow.path("label").asText());
        assertEquals("PARENT1", literalRow.path("parentCode").asText());

        String visibleCode = "FX4VIS" + RUN;
        insertValue("JOB_STATUS", visibleCode, "common.cancel", "ACTIVE",
                metadata("workshop_admin"));
        JsonNode techView = json("GET", "/api/v1/reference/statuses/job", tech, null);
        assertTrue(findByCode(techView, visibleCode) == null,
                "workshop-only status hidden from technicians");
        JsonNode wsView = json("GET", "/api/v1/reference/statuses/job", wsA, null);
        assertTrue(findByCode(wsView, visibleCode) != null,
                "workshop_admin sees its visible status");
    }

    private JsonNode findByCode(JsonNode array, String code) {
        for (JsonNode row : array) {
            if (code.equals(row.path("code").asText())) {
                return row;
            }
        }
        return null;
    }

    @Test
    void enumReorderHappyPathRestores() {
        String plat = tokenOf("platform@truereport.test");
        JsonNode enums = json("GET", "/api/v1/reference/enums/severity", plat, null);
        JsonNode first = enums.get(0);
        JsonNode second = enums.get(1);
        assertTrue(first != null && second != null, enums.toString());
        try {
            JsonNode reordered = json("PUT", "/api/v1/reference/enums/severity/reorder", plat,
                    List.of(Map.of("code", first.path("code").asText(), "order", 910),
                            Map.of("code", second.path("code").asText(), "order", 911)));
            assertEquals(910, findByCode(reordered, first.path("code").asText()).path("order").asInt());
        } finally {
            json("PUT", "/api/v1/reference/enums/severity/reorder", plat, List.of(
                    Map.of("code", first.path("code").asText(), "order", first.path("order").asInt()),
                    Map.of("code", second.path("code").asText(),
                            "order", second.path("order").asInt())));
        }
    }

    @Test
    void seederIsIdempotentAndRepairsDeletedSet() {
        // Admin-edited label survives a reseed.
        String gradeSetId = setId("GRADE");
        String gradeCode = jdbc.queryForObject("""
                SELECT code FROM platform_option_values
                WHERE option_set_id = ? ORDER BY sort_order LIMIT 1
                """, String.class, gradeSetId);
        String originalLabel = jdbc.queryForObject(
                "SELECT label FROM platform_option_values WHERE option_set_id = ? AND code = ?",
                String.class, gradeSetId, gradeCode);
        jdbc.update("UPDATE platform_option_values SET label = 'FX4 Admin Edit' "
                + "WHERE option_set_id = ? AND code = ?", gradeSetId, gradeCode);
        try {
            seeder.seed();
            String label = jdbc.queryForObject(
                    "SELECT label FROM platform_option_values WHERE option_set_id = ? AND code = ?",
                    String.class, gradeSetId, gradeCode);
            assertEquals("FX4 Admin Edit", label, "seeder never overwrites admin edits");
        } finally {
            jdbc.update("UPDATE platform_option_values SET label = ? "
                    + "WHERE option_set_id = ? AND code = ?", originalLabel, gradeSetId, gradeCode);
        }

        // Deleted set is reinserted by the next seed.
        jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
        try {
            jdbc.update("DELETE FROM platform_option_values WHERE option_set_id = ?", gradeSetId);
            jdbc.update("DELETE FROM platform_option_sets WHERE id = ?", gradeSetId);
        } finally {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
        }
        seeder.seed();
        String restoredSetId = setId("GRADE");
        assertTrue(restoredSetId != null && !restoredSetId.isBlank(), "GRADE set reinserted");
        Integer restored = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_option_values WHERE option_set_id = ?",
                Integer.class, restoredSetId);
        assertTrue(restored != null && restored > 0, "seeder restored GRADE values");
    }

    @AfterEach
    void cleanup() {
        for (String code : fixtureCodes) {
            try {
                jdbc.update("DELETE FROM platform_option_values WHERE code = ?", code);
            } catch (RuntimeException ignored) {
            }
        }
    }
}
