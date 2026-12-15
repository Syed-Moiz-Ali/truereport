package com.truereport.shared.i18n;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentReviewService.ReviewItem;
import com.truereport.shared.i18n.ContentTranslationService.Coverage;
import com.truereport.shared.i18n.ContentTranslationService.Translation;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (translations+gate): ContentTranslationService resolver
 * semantics (only REVIEWED+current rows serve), write guards, coverage
 * buckets, review actions (approve/edit/reject), queue/summary, and
 * TranslationStatusService rollups — all DB-asserted.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.translation.worker-enabled=false",
})
class ContentTranslationStoreServiceTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String SOURCE = "Brake pedal inspection sleeve FX4";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ContentTranslationService resolver;
    @Autowired
    private ContentTranslationStore store;
    @Autowired
    private ContentReviewService reviewService;
    @Autowired
    private TranslationStatusService statusService;

    @LocalServerPort
    private int port;

    private String categoryId;

    private String createCategory() throws Exception {
        RestClient client = RestClient.builder().baseUrl("http://localhost:" + port).build();
        String token = objectMapper.readTree(client
                .post().uri("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", "platform@truereport.test",
                        "password", TestCredentials.devSeedPassword()))
                .retrieve().body(String.class)).get("accessToken").asText();
        JsonNode created = objectMapper.readTree(client
                .post().uri("/api/v1/platform/master/categories")
                .header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("code", "FX4S" + RUN, "name", SOURCE))
                .retrieve().body(String.class));
        categoryId = created.get("id").asText();
        return categoryId;
    }

    private void upsertRow(String lang, String body, String origin, String status, String hash) {
        store.upsert("CATEGORY", categoryId, "name", lang, body, origin, status,
                "en", hash, "fake", null);
        resolver.invalidate("CATEGORY", categoryId);
    }

    private ApiException thrown(Runnable action) {
        return assertThrows(ApiException.class, action::run);
    }

    @Test
    void resolverServesOnlyReviewedCurrentRows() throws Exception {
        createCategory();
        String hash = resolver.hash(SOURCE);

        // No row → English fallback.
        assertEquals(SOURCE, resolver.resolve("CATEGORY", categoryId, "name", "es", SOURCE));
        // Default language → fallback untouched.
        assertEquals(SOURCE, resolver.resolve("CATEGORY", categoryId, "name", "en", SOURCE));

        upsertRow("es", "Revisado", "AUTHORED", "REVIEWED", hash);
        assertEquals("Revisado", resolver.resolve("CATEGORY", categoryId, "name", "es", SOURCE));

        // Pending machine output never serves.
        upsertRow("es", "Pendiente", "MACHINE", "PENDING_REVIEW", hash);
        assertEquals(SOURCE, resolver.resolve("CATEGORY", categoryId, "name", "es", SOURCE));

        // Stale hash (source changed) falls back even when REVIEWED.
        upsertRow("es", "Viejo", "AUTHORED", "REVIEWED", resolver.hash("some older text"));
        assertEquals(SOURCE, resolver.resolve("CATEGORY", categoryId, "name", "es", SOURCE));

        // resolveMany: reviewed row wins, missing falls back per entity.
        upsertRow("es", "Revisado", "AUTHORED", "REVIEWED", hash);
        Map<String, Map<String, String>> many = resolver.resolveMany("CATEGORY",
                Map.of(categoryId, Map.of("name", SOURCE)), "es");
        assertEquals("Revisado", many.get(categoryId).get("name"));
    }

    @Test
    void writeGuardsAndHappyPath() throws Exception {
        String cat = createCategory();

        Translation written = resolver.write("CATEGORY", cat, "name", "es",
                "Categoría escrita", "fx4-actor");
        assertEquals("AUTHORED", written.origin());
        assertEquals("REVIEWED", written.status());
        assertEquals("Categoría escrita",
                resolver.resolve("CATEGORY", cat, "name", "es", SOURCE));

        assertEquals("BODY_REQUIRED", thrown(() ->
                resolver.write("CATEGORY", cat, "name", "fr", " ", "fx4")).code());
        assertEquals("BODY_TOO_LONG", thrown(() ->
                resolver.write("CATEGORY", cat, "name", "fr", "x".repeat(10000), "fx4")).code());
        assertEquals("FIELD_NOT_TRANSLATABLE", thrown(() ->
                resolver.write("CATEGORY", cat, "nope", "fr", "Hola", "fx4")).code());
        assertEquals("LANGUAGE_DEFAULT", thrown(() ->
                resolver.write("CATEGORY", cat, "name", "en", "English", "fx4")).code());
        assertEquals("LANGUAGE_UNKNOWN", thrown(() ->
                resolver.write("CATEGORY", cat, "name", "xx", "Hola", "fx4")).code());
        ApiException missing = thrown(() ->
                resolver.write("CATEGORY", UUID.randomUUID().toString(), "name", "fr", "Hola", "fx4"));
        assertEquals(HttpStatus.NOT_FOUND, missing.status());

        resolver.delete("CATEGORY", cat, "name", "es");
        assertEquals(SOURCE, resolver.resolve("CATEGORY", cat, "name", "es", SOURCE),
                "deleted overlay falls back to source");
    }

    @Test
    void coverageBucketsAndStatusRollup() throws Exception {
        String cat = createCategory();
        String hash = resolver.hash(SOURCE);
        upsertRow("es", "Revisado", "AUTHORED", "REVIEWED", hash);
        upsertRow("fr", "En attente", "MACHINE", "PENDING_REVIEW", hash);

        Coverage es = resolver.coverage("es", "CATEGORY").stream()
                .filter(c -> c.field().equals("name")).findFirst().orElseThrow();
        assertTrue(es.translated() >= 1, es.toString());
        assertTrue(es.total() >= es.translated(), es.toString());

        Coverage fr = resolver.coverage("fr", "CATEGORY").stream()
                .filter(c -> c.field().equals("name")).findFirst().orElseThrow();
        assertTrue(fr.pendingReview() >= 1, fr.toString());
        assertTrue(fr.blocked() >= 1, fr.toString());

        Map<String, String> rollupEs = statusService.rollup("CATEGORY", List.of(cat), "es");
        assertEquals(TranslationStatusService.OK, rollupEs.get(cat), rollupEs.toString());
        Map<String, String> fieldsFr = statusService.fieldStatuses("CATEGORY", cat, "fr");
        assertEquals(TranslationStatusService.MACHINE_PENDING_REVIEW, fieldsFr.get("name"),
                fieldsFr.toString());
    }

    @Test
    void reviewQueueSummaryAndActions() throws Exception {
        String cat = createCategory();
        String hash = resolver.hash(SOURCE);
        upsertRow("es", "Pendiente", "MACHINE", "PENDING_REVIEW", hash);

        List<ReviewItem> queue = reviewService.queue("es", "PENDING_REVIEW", "CATEGORY", 0, 50);
        assertTrue(queue.stream().anyMatch(i -> i.entityId().equals(cat)
                && i.field().equals("name")), queue.toString());
        assertTrue(reviewService.summary("es", "CATEGORY").states()
                .getOrDefault("PENDING_REVIEW", 0) >= 1);

        assertEquals("REVIEW_ACTION_INVALID", thrown(() ->
                reviewService.review("CATEGORY", cat, "name", "es", "MAYBE", null, null, "fx4")).code());

        ReviewItem edited = reviewService.review("CATEGORY", cat, "name", "es",
                "EDIT", "Editado a mano", null, "fx4-actor");
        assertEquals("REVIEWED", edited.status());
        assertEquals("Editado a mano", edited.body());

        upsertRow("es", "Otra vez", "MACHINE", "PENDING_REVIEW", hash);
        ReviewItem rejected = reviewService.review("CATEGORY", cat, "name", "es",
                "REJECT", null, "no sirve", "fx4-actor");
        assertEquals("STALE", rejected.status());

        upsertRow("es", "Tercera", "MACHINE", "PENDING_REVIEW", hash);
        ReviewItem approved = reviewService.review("CATEGORY", cat, "name", "es",
                "APPROVE", null, null, "fx4-actor");
        assertEquals("REVIEWED", approved.status());

        ApiException missing = thrown(() -> reviewService.review("CATEGORY",
                UUID.randomUUID().toString(), "name", "es", "APPROVE", null, null, "fx4"));
        assertEquals(HttpStatus.NOT_FOUND, missing.status());
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (categoryId != null) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
