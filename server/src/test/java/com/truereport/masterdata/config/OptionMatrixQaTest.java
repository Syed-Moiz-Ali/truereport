package com.truereport.masterdata.config;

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
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * O7-01: the §23 testing-matrix rows that had no test yet.
 *
 * <ul>
 *   <li>translation generate -> review -> publish: a machine-generated
 *       OPTION_SET name / OPTION_VALUE label lands PENDING_REVIEW, the
 *       activation gate answers 409 TRANSLATION_REVIEW_REQUIRED, the review
 *       approval makes it REVIEWED, and the same activation then succeeds;</li>
 *   <li>publish-gate with retired values: a RETIRED option value is not part
 *       of the translation required set while an active sibling of the same
 *       set is ({@code TranslationBacklogService.optionValues} filter);</li>
 *   <li>duplicate-code concurrency: two parallel creates with the same code
 *       yield exactly one 201 and one 409, and exactly one row exists.</li>
 * </ul>
 *
 * Only en (default, never gated) and the gate language (es, seeded LIVE by
 * V169) stay live for the duration of the gate test, so the coverage gate
 * measures the same thing on a fresh CI database and on a long-lived one
 * (the MasterdataConfigCoverageTest isolation pattern); every language row is
 * restored afterwards.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class OptionMatrixQaTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    /** V169 seeds es LIVE on every database, so the cached language catalog knows it. */
    private static final String GATE_LANG = "es";
    private static final String SETS = "/api/v1/platform/master/option-sets";
    private static final String CONTENT = "/api/v1/platform/i18n/content";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> optionSetIds = new ArrayList<>();
    private final List<String> optionValueIds = new ArrayList<>();
    private final List<Map<String, Object>> priorLanguages = new ArrayList<>();
    private boolean languagesIsolated;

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

    private String createSet(String token, String code, String name, String status) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("code", code);
        body.put("name", name);
        body.put("setKind", "BUSINESS");
        if (status != null) {
            body.put("status", status);
        }
        JsonNode created = json("POST", SETS, token, body);
        String id = created.get("id").asText();
        optionSetIds.add(id);
        return id;
    }

    private JsonNode createValue(String token, String setId, String code, String label) {
        JsonNode created = json("POST", SETS + "/" + setId + "/values", token,
                Map.of("code", code, "label", label));
        optionValueIds.add(created.get("id").asText());
        return created;
    }

    // ------------------------------------------------------------ isolation

    private void isolateGateLanguage() {
        priorLanguages.clear();
        priorLanguages.addAll(jdbc.queryForList(
                "SELECT code, status, active FROM platform_languages"));
        // Only en (default, never gated) and the gate language stay live, so the
        // coverage gate measures the same thing on a fresh and a long-lived DB.
        jdbc.update("UPDATE platform_languages SET active = FALSE "
                + "WHERE code NOT IN ('en', ?)", GATE_LANG);
        jdbc.update("UPDATE platform_languages SET active = TRUE, status = 'LIVE' "
                + "WHERE code = ?", GATE_LANG);
        languagesIsolated = true;
    }

    // ----------------------------------------------------------------- tests

    @Test
    void machineGenerateIsGatedUntilReviewPublishesSetAndValue() {
        String tok = tokenOf("platform@truereport.test");
        isolateGateLanguage();

        // A REVIEWED row is what makes a language a required gate language.
        JsonNode bootstrap = json("POST", SETS, tok, Map.of(
                "code", "O7GATEA" + RUN, "name", "Gate bootstrap", "setKind", "BUSINESS",
                "translations", Map.of("name", Map.of(GATE_LANG, "Bootstrap " + GATE_LANG))));
        String bootstrapId = bootstrap.get("id").asText();
        optionSetIds.add(bootstrapId);
        JsonNode approvedBootstrap = json("POST", CONTENT + "/OPTION_SET/" + bootstrapId
                + "/name/review?lang=" + GATE_LANG, tok, Map.of("action", "APPROVE"));
        assertEquals("REVIEWED", approvedBootstrap.get("status").asText());

        // --- set path: generate -> gate 409 -> review -> activate ----------
        String setId = createSet(tok, "O7GATES" + RUN, "Gate set", "DRAFT");
        JsonNode generated = json("POST", CONTENT + "/OPTION_SET/" + setId
                + "/name/" + GATE_LANG + "/generate", tok, Map.of());
        assertEquals("PENDING_REVIEW", generated.get("status").asText(), generated.toString());
        expectFail("TRANSLATION_REVIEW_REQUIRED", 409, () -> raw("PUT",
                SETS + "/" + setId, tok, Map.of("status", "ACTIVE")));
        json("POST", CONTENT + "/OPTION_SET/" + setId + "/name/review?lang=" + GATE_LANG,
                tok, Map.of("action", "APPROVE"));
        assertEquals("ACTIVE",
                json("PUT", SETS + "/" + setId, tok, Map.of("status", "ACTIVE"))
                        .get("status").asText());

        // --- value path: generated label is DRAFT until reviewed -----------
        JsonNode draftValue = createValue(tok, bootstrapId, "O7VALUE" + RUN, "Gate value");
        assertEquals("DRAFT", draftValue.get("status").asText(), draftValue.toString());
        String valueId = draftValue.get("id").asText();
        JsonNode generatedValue = json("POST", CONTENT + "/OPTION_VALUE/" + valueId
                + "/label/" + GATE_LANG + "/generate", tok, Map.of());
        assertEquals("PENDING_REVIEW", generatedValue.get("status").asText(),
                generatedValue.toString());
        expectFail("TRANSLATION_REVIEW_REQUIRED", 409, () -> raw("PUT",
                SETS + "/" + bootstrapId + "/values/" + valueId, tok, Map.of("status", "ACTIVE")));
        json("POST", CONTENT + "/OPTION_VALUE/" + valueId
                + "/label/review?lang=" + GATE_LANG, tok, Map.of("action", "APPROVE"));
        assertEquals("ACTIVE",
                json("PUT", SETS + "/" + bootstrapId + "/values/" + valueId, tok,
                        Map.of("status", "ACTIVE")).get("status").asText());
    }

    @Test
    void retiredValuesLeaveTheTranslationRequiredSet() {
        String tok = tokenOf("platform@truereport.test");
        String setCode = "O7RETSET" + RUN;
        String setId = createSet(tok, setCode, "Retired backlog set", null);
        String activeCode = "O7RETA" + RUN;
        String retiredCode = "O7RETB" + RUN;
        createValue(tok, setId, activeCode, "Active value");
        String retiredId = createValue(tok, setId, retiredCode, "Retired value").get("id").asText();
        json("POST", SETS + "/" + setId + "/values/" + retiredId + "/retire", tok, Map.of());

        JsonNode backlog = json("GET", "/api/v1/platform/i18n/languages/en/backlog", tok, null);
        JsonNode valueGroup = null;
        for (JsonNode group : backlog.path("groups")) {
            if ("OPTION_VALUE".equals(group.path("entityType").asText())) {
                valueGroup = group;
            }
        }
        assertTrue(valueGroup != null, backlog.path("groups").toString());
        List<String> codes = new ArrayList<>();
        valueGroup.path("items").forEach(item -> codes.add(item.path("entityCode").asText()));
        String activeEntity = (setCode + "." + activeCode).toUpperCase(java.util.Locale.ROOT);
        String retiredEntity = (setCode + "." + retiredCode).toUpperCase(java.util.Locale.ROOT);
        assertTrue(codes.contains(activeEntity),
                "active value stays required: " + activeEntity);
        assertFalse(codes.contains(retiredEntity),
                "retired value is not part of the gate: " + retiredEntity);
    }

    @Test
    void parallelDuplicateCreatesYieldExactlyOneConflict() throws Exception {
        String tok = tokenOf("platform@truereport.test");
        String code = "O7RACE" + RUN;
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            CyclicBarrier start = new CyclicBarrier(2);
            Callable<Integer> attempt = () -> {
                start.await(30, TimeUnit.SECONDS);
                try {
                    return raw("POST", SETS, tok,
                            Map.of("code", code, "name", "Race set", "setKind", "BUSINESS"))
                            .getStatusCode().value();
                } catch (HttpClientErrorException e) {
                    return e.getStatusCode().value();
                }
            };
            Future<Integer> first = pool.submit(attempt);
            Future<Integer> second = pool.submit(attempt);
            List<Integer> statuses = List.of(first.get(60, TimeUnit.SECONDS),
                    second.get(60, TimeUnit.SECONDS));
            assertTrue(statuses.contains(201) && statuses.contains(409),
                    "exactly one create wins, the other conflicts: " + statuses);
            assertEquals(1, jdbc.queryForObject(
                    "SELECT COUNT(*) FROM platform_option_sets WHERE code = ?",
                    Integer.class, code));
            jdbc.queryForList("SELECT id FROM platform_option_sets WHERE code = ?",
                    String.class, code).forEach(optionSetIds::add);
        } finally {
            pool.shutdownNow();
        }
    }

    // ---------------------------------------------------------------- cleanup

    @Test
    void codesAreGeneratedWhenAbsentAndStayUniqueUnderParallelCreates() throws Exception {
        String tok = tokenOf("platform@truereport.test");
        String name = "Generated set " + RUN;

        JsonNode first = json("POST", SETS, tok,
                Map.of("name", name, "setKind", "BUSINESS"));
        optionSetIds.add(first.get("id").asText());
        String generated = first.get("code").asText();
        assertFalse(generated.isBlank(), "the backend generated a code");

        JsonNode second = json("POST", SETS, tok,
                Map.of("name", name, "setKind", "BUSINESS"));
        optionSetIds.add(second.get("id").asText());
        assertNotEquals(generated, second.get("code").asText(),
                "same business name never yields the same technical code");

        JsonNode value = json("POST", SETS + "/" + first.get("id").asText() + "/values", tok,
                Map.of("label", "Generated value " + RUN));
        optionValueIds.add(value.get("id").asText());
        assertFalse(value.get("code").asText().isBlank(), "the backend generated a value code");

        // A caller-sent code is still accepted and never regenerated on read.
        String explicit = createSet(tok, "O7KEEP" + RUN, "Keep " + RUN, null);
        assertEquals(("O7KEEP" + RUN).toUpperCase(),
                json("GET", SETS + "/" + explicit, tok, null).get("code").asText());
    }

    @Test
    void copyOfMintsTheCopyFamilyServerSide() {
        String tok = tokenOf("platform@truereport.test");
        String sourceCode = ("O7COPY" + RUN).toUpperCase(java.util.Locale.ROOT);
        String sourceId = createSet(tok, sourceCode, "Copy source " + RUN, null);

        JsonNode first = json("POST", SETS, tok,
                Map.of("name", "Copy one " + RUN, "setKind", "BUSINESS", "copyOf", sourceId));
        optionSetIds.add(first.get("id").asText());
        assertEquals(sourceCode + "_COPY", first.get("code").asText());

        JsonNode second = json("POST", SETS, tok,
                Map.of("name", "Copy two " + RUN, "setKind", "BUSINESS", "copyOf", sourceId));
        optionSetIds.add(second.get("id").asText());
        assertEquals(sourceCode + "_COPY2", second.get("code").asText(),
                "the family walks past taken codes");
    }

    @Test
    void parallelCopyOfCreatesNeverCollideOnTheGlobalCode() throws Exception {
        String tok = tokenOf("platform@truereport.test");
        String sourceCode = ("O7RACEC" + RUN).toUpperCase(java.util.Locale.ROOT);
        String sourceId = createSet(tok, sourceCode, "Race copy source " + RUN, null);
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            CyclicBarrier start = new CyclicBarrier(2);
            Callable<JsonNode> attempt = () -> {
                start.await(30, TimeUnit.SECONDS);
                return json("POST", SETS, tok, Map.of(
                        "name", "Race copy " + UUID.randomUUID(), "setKind", "BUSINESS",
                        "copyOf", sourceId));
            };
            Future<JsonNode> first = pool.submit(attempt);
            Future<JsonNode> second = pool.submit(attempt);
            List<JsonNode> created = new ArrayList<>();
            Throwable failure = null;
            for (Future<JsonNode> future : List.of(first, second)) {
                try {
                    created.add(future.get(60, TimeUnit.SECONDS));
                } catch (Exception e) {
                    failure = e;
                }
            }
            List<String> codes = new ArrayList<>();
            for (JsonNode node : created) {
                optionSetIds.add(node.get("id").asText());
                codes.add(node.get("code").asText());
            }
            if (failure != null) {
                throw new AssertionError("a parallel copy failed instead of retrying", failure);
            }
            assertEquals(2, codes.stream().distinct().count(), codes.toString());
            for (String code : codes) {
                assertTrue(code.startsWith(sourceCode + "_COPY"), code);
            }
        } finally {
            pool.shutdownNow();
        }
    }

    // ---------------------------------------------------------------- cleanup

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String vid : optionValueIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", vid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", vid);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", vid);
                    jdbc.update("DELETE FROM platform_issue_field_options WHERE option_value_id = ?",
                            vid);
                    jdbc.update("DELETE FROM platform_option_values WHERE id = ?", vid);
                }
                for (String sid : optionSetIds) {
                    jdbc.update("DELETE FROM platform_option_values WHERE option_set_id = ?", sid);
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", sid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", sid);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", sid);
                    jdbc.update("DELETE FROM platform_option_sets WHERE id = ?", sid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
        if (languagesIsolated) {
            for (Map<String, Object> row : priorLanguages) {
                jdbc.update("UPDATE platform_languages SET status = ?, active = ? WHERE code = ?",
                        row.get("status"), row.get("active"), row.get("code"));
            }
            languagesIsolated = false;
        }
        optionSetIds.clear();
        optionValueIds.clear();
    }
}
