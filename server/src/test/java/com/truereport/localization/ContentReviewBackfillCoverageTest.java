package com.truereport.localization;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.i18n.ContentReviewService;
import com.truereport.shared.i18n.ContentTranslationService;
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
 * FULLTEST F2 (i18n review + backfill): ContentReviewService queue/
 * summary/actions (APPROVE/EDIT/REJECT + validation), bulk approve
 * dry-run vs real (safety-critical rows stay queued), approve-selected
 * skipping malformed items, failed-job listing + retry, and
 * ContentBackfillService scope guards, dry-run purity, enqueue-once
 * semantics and the AUTHORED-row skip.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.translation.provider=fake",
        "truereport.i18n.translation.worker-enabled=false",
})
class ContentReviewBackfillCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String BASE = "/api/v1/platform/i18n/content";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ContentTranslationService translationService;
    @Autowired
    private ContentReviewService reviewService;

    @LocalServerPort
    private int port;

    private final List<String> categoryIds = new ArrayList<>();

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

    private String createCategory(String plat) {
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, Map.of(
                "code", "FX4RB" + RUN + categoryIds.size(),
                "name", "Review fixture " + RUN));
        String id = created.get("id").asText();
        categoryIds.add(id);
        return id;
    }

    private void insertTranslation(String entityType, String entityId, String field, String lang,
                                   String body, String origin, String status) {
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status,
                     provider, source_hash, source_lang, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'fake', ?, 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                ON DUPLICATE KEY UPDATE body = VALUES(body), origin = VALUES(origin),
                    status = VALUES(status), updated_at = CURRENT_TIMESTAMP
                """,
                UUID.randomUUID().toString(), entityType, entityId, field, lang, body, origin,
                status, translationService.hash("Review fixture " + RUN));
    }

    private String statusOf(String entityType, String entityId, String field, String lang) {
        return jdbc.queryForObject("""
                SELECT status FROM content_translation
                WHERE entity_type = ? AND entity_id = ? AND field_name = ? AND lang = ?
                """, String.class, entityType, entityId, field, lang);
    }

    private int jobCount(String entityId, String lang) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM content_translation_job
                WHERE entity_id = ? AND lang = ? AND direction = 'FROM_CANONICAL'
                """, Integer.class, entityId, lang);
        return count == null ? 0 : count;
    }

    @Test
    void reviewQueueSummaryAndActions() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat);
        insertTranslation("CATEGORY", categoryId, "name", "es", "[[es]] machine",
                "MACHINE", "PENDING_REVIEW");
        insertTranslation("CATEGORY", categoryId, "name", "fr", "Machine FR",
                "MACHINE", "STALE");

        JsonNode queue = json("GET", BASE + "/review?lang=es&state=PENDING_REVIEW", plat, null);
        assertTrue(queue.toString().contains(categoryId), queue.toString());
        JsonNode filtered = json("GET", BASE + "/review?lang=es&state=PENDING_REVIEW"
                + "&entityType=CATEGORY", plat, null);
        assertTrue(filtered.toString().contains(categoryId));
        expectFail("REVIEW_STATE_INVALID", 422,
                () -> raw("GET", BASE + "/review?lang=es&state=BOGUS", plat, null));
        expectFail("LANGUAGE_UNKNOWN", 422,
                () -> raw("GET", BASE + "/review?lang=xx", plat, null));

        JsonNode summary = json("GET", BASE + "/review/summary?lang=es", plat, null);
        assertTrue(summary.path("states").path("PENDING_REVIEW").asInt() >= 1,
                summary.toString());

        String reviewPath = BASE + "/CATEGORY/" + categoryId + "/name/review?lang=es";
        expectFail("REVIEW_ACTION_INVALID", 422, () -> raw("POST", reviewPath, plat,
                Map.of("action", "MAYBE")));
        expectFail("BODY_REQUIRED", 422, () -> raw("POST", reviewPath, plat,
                Map.of("action", "EDIT", "body", " ")));
        expectFail("BODY_TOO_LONG", 422, () -> raw("POST", reviewPath, plat,
                Map.of("action", "EDIT", "body", "x".repeat(201))));

        JsonNode edited = json("POST", reviewPath, plat,
                Map.of("action", "EDIT", "body", "Texto editado", "note", "fx4 edit"));
        assertEquals("Texto editado", edited.path("body").asText());
        assertEquals("es", edited.path("lang").asText());

        JsonNode approved = json("POST", reviewPath, plat, Map.of("action", "APPROVE"));
        assertEquals("REVIEWED", approved.path("status").asText());

        JsonNode rejected = json("POST", BASE + "/CATEGORY/" + categoryId
                + "/name/review?lang=fr", plat, Map.of("action", "REJECT"));
        assertEquals("STALE", rejected.path("status").asText());

        expectFail("NOT_FOUND", 404, () -> raw("POST",
                BASE + "/CATEGORY/" + UUID.randomUUID() + "/name/review?lang=es",
                plat, Map.of("action", "APPROVE")));
    }

    @Test
    void bulkApproveDryRunSafetySkipAndApproveSelectedSkips() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat);
        insertTranslation("CATEGORY", categoryId, "name", "es", "[[es]] machine",
                "MACHINE", "PENDING_REVIEW");

        String itemVersionId = jdbc.queryForObject(
                "SELECT id FROM platform_item_versions LIMIT 1", String.class);
        insertTranslation("ITEM", itemVersionId, "standardSpec", "es", "Spec ES",
                "MACHINE", "PENDING_REVIEW");

        JsonNode dry = json("POST", BASE + "/review/bulk-approve", plat,
                Map.of("lang", "es", "entityTypes", List.of("CATEGORY", "ITEM"), "dryRun", true));
        assertTrue(dry.path("approved").asInt() >= 1, dry.toString());
        assertEquals("PENDING_REVIEW", statusOf("CATEGORY", categoryId, "name", "es"),
                "dry run changes nothing");

        JsonNode real = json("POST", BASE + "/review/bulk-approve", plat,
                Map.of("lang", "es", "entityTypes", List.of("CATEGORY", "ITEM"), "dryRun", false));
        assertTrue(real.path("approved").asInt() >= 1, real.toString());
        assertEquals("REVIEWED", statusOf("CATEGORY", categoryId, "name", "es"));
        assertEquals("PENDING_REVIEW", statusOf("ITEM", itemVersionId, "standardSpec", "es"),
                "safety-critical rows stay queued for manual review");

        expectFail("ENTITY_TYPE_UNKNOWN", 422, () -> raw("POST", BASE + "/review/bulk-approve",
                plat, Map.of("lang", "es", "entityTypes", List.of("BOGUS_TYPE"))));

        // approve-selected: malformed items skipped, safety row approvable explicitly.
        var result = reviewService.approveSelected("es", java.util.Arrays.asList(
                null,
                new ContentReviewService.BulkSelectionItem(null, "x", "name"),
                new ContentReviewService.BulkSelectionItem("ITEM", itemVersionId, "standardSpec"),
                new ContentReviewService.BulkSelectionItem("ITEM", itemVersionId, "bogusField"),
                new ContentReviewService.BulkSelectionItem("ITEM", null, "standardSpec")),
                "fx4-actor");
        assertEquals(1, result.approved());
        assertEquals("REVIEWED", statusOf("ITEM", itemVersionId, "standardSpec", "es"));

        var empty = reviewService.approveSelected("es", List.of(), "fx4-actor");
        assertEquals(0, empty.approved());
    }

    @Test
    void failedJobsListingAndRetry() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat);
        // Authoring may or may not have enqueued the es job depending on
        // DB history; normalize to exactly one FAILED row.
        jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ? AND lang = 'es'",
                categoryId);
        jdbc.update("""
                INSERT INTO content_translation_job
                    (id, entity_type, entity_id, field_name, lang, direction, state,
                     attempts, error, next_attempt_at, created_at, updated_at)
                VALUES (?, 'CATEGORY', ?, 'name', 'es', 'FROM_CANONICAL', 'FAILED',
                        3, 'provider boom', DATE_SUB(UTC_TIMESTAMP(6), INTERVAL 6 HOUR),
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, UUID.randomUUID().toString(), categoryId);

        JsonNode failed = json("GET", BASE + "/jobs/failed?lang=es&entityType=CATEGORY",
                plat, null);
        assertTrue(failed.toString().contains(categoryId), failed.toString());
        assertTrue(failed.toString().contains("provider boom"), failed.toString());
        assertTrue(failed.toString().contains("Review fixture " + RUN),
                "failed view carries the English source: " + failed.toString());

        JsonNode retried = json("POST", BASE + "/jobs/retry", plat,
                Map.of("lang", "es", "entityType", "CATEGORY"));
        assertTrue(retried.path("retried").asInt() >= 1, retried.toString());
        String state = jdbc.queryForObject("""
                SELECT state FROM content_translation_job WHERE entity_id = ? AND lang = 'es'
                """, String.class, categoryId);
        assertTrue("PENDING".equals(state) || "QUEUED".equals(state),
                "failed job requeued, was: " + state);
    }

    @Test
    void backfillScopeGuardsDryRunAndEnqueueOnce() {
        String plat = tokenOf("platform@truereport.test");
        String categoryId = createCategory(plat);

        expectFail("BACKFILL_SCOPE_REQUIRED", 400, () -> raw("POST", BASE + "/backfill",
                plat, Map.of()));
        expectFail("LANGUAGE_DEFAULT", 422, () -> raw("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("en"))));
        expectFail("LANGUAGE_UNKNOWN", 422, () -> raw("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("xx"))));
        expectFail("ENTITY_TYPE_UNKNOWN", 422, () -> raw("POST", BASE + "/backfill", plat,
                Map.of("entityTypes", List.of("BOGUS_TYPE"))));

        jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ?", categoryId);
        JsonNode dry = json("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("es"), "entityTypes", List.of("CATEGORY"),
                        "dryRun", true));
        assertTrue(dry.path("enqueued").asInt() >= 1, dry.toString());
        assertEquals(0, jobCount(categoryId, "es"), "dry run enqueues nothing");

        JsonNode real = json("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("es"), "entityTypes", List.of("CATEGORY")));
        assertTrue(real.path("enqueued").asInt() >= 1, real.toString());
        assertEquals(1, jobCount(categoryId, "es"), "real run enqueues the missing row once");

        JsonNode again = json("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("es"), "entityTypes", List.of("CATEGORY")));
        assertEquals(1, jobCount(categoryId, "es"),
                "second run skips the already-pending job");

        // AUTHORED stale rows are never machine-replaced.
        String authoredId = createCategory(plat);
        jdbc.update("""
                INSERT INTO content_translation
                    (id, entity_type, entity_id, field_name, lang, body, origin, status,
                     source_hash, source_lang, created_at, updated_at)
                VALUES (?, 'CATEGORY', ?, 'name', 'es', 'Texto humano', 'AUTHORED', 'STALE',
                        'deadbeef', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, UUID.randomUUID().toString(), authoredId);
        jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ?", authoredId);
        json("POST", BASE + "/backfill", plat,
                Map.of("languages", List.of("es"), "entityTypes", List.of("CATEGORY")));
        assertEquals(0, jobCount(authoredId, "es"), "authored stale rows are skipped");
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String cid : categoryIds) {
                    jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", cid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
