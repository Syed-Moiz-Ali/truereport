package com.truereport.shared.i18n;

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

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (sync/worker): ContentTranslationWorker pure guards
 * (ampersand normalization, unchanged/truncated detection) and the
 * FROM_CANONICAL happy path with the fake provider — job completes,
 * one MACHINE/PENDING_REVIEW row lands, re-runs skip as already-current.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.translation.worker-enabled=false",
        "truereport.i18n.translation.provider=fake",
})
class ContentTranslationWorkerTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ContentTranslationWorker worker;
    @Autowired
    private TranslationJobStore jobs;

    @LocalServerPort
    private int port;

    private String categoryId;

    // ------------------------------------------------------------ pure guards

    @Test
    void normalizeAmpersandsTurnsAmpersandsIntoAnd() {
        assertEquals("Salt and pepper", ContentTranslationWorker.normalizeAmpersands("Salt & pepper"));
        assertEquals("A and B", ContentTranslationWorker.normalizeAmpersands("A&B"));
        assertEquals("Fish and chips and peas",
                ContentTranslationWorker.normalizeAmpersands("Fish  &  chips & peas"));
        assertEquals("", ContentTranslationWorker.normalizeAmpersands(null));
        assertEquals("plain text", ContentTranslationWorker.normalizeAmpersands("plain text"));
    }

    @Test
    void unchangedIgnoresCaseAndWhitespace() {
        assertTrue(ContentTranslationWorker.unchanged("Brake Pads", " brake   pads "));
        assertTrue(ContentTranslationWorker.unchanged(null, " "));
        assertFalse(ContentTranslationWorker.unchanged("Brake pads", "Brake discs"));
        assertFalse(ContentTranslationWorker.unchanged("Brake pads", null));
    }

    @Test
    void truncatedDetectsContentLossUnlessShortLabelExempt() {
        assertTrue(ContentTranslationWorker.truncated("one two three four five", "", false));
        assertTrue(ContentTranslationWorker.truncated("one two three four five", "one", false));
        assertTrue(ContentTranslationWorker.truncated("Replace the worn pads", "Replace the worn pads and", false));
        assertTrue(ContentTranslationWorker.truncated("Replace the worn pads", "Remplace les plaquettes,", false));
        // Short labels compress naturally: word-ratio guard skipped when exempt.
        assertFalse(ContentTranslationWorker.truncated("Brake pads", "Freins", true));
        assertTrue(ContentTranslationWorker.truncated("Brake pads", "Freins", false));
        assertFalse(ContentTranslationWorker.truncated("Brake pads", "Pastillas de freno", false));
    }

    @Test
    void shortLabelBoundaries() {
        assertTrue(ContentTranslationWorker.shortLabel("Brake"));
        assertTrue(ContentTranslationWorker.shortLabel("Brake pads worn"));
        assertFalse(ContentTranslationWorker.shortLabel("one two three four"));
        assertFalse(ContentTranslationWorker.shortLabel(""));
        assertFalse(ContentTranslationWorker.shortLabel(null));
    }

    // ------------------------------------------------------------ worker path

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
                // Glossary-free nonsense text: a freshly seeded DB carries
                // glossary entries (e.g. inspection -> inspección) whose
                // post-edit would mutate real words and break CI parity.
                .body(Map.of("code", "FX4W" + RUN, "name", "Qorvax ulmiv trellop fennel"))
                .retrieve().body(String.class));
        categoryId = created.get("id").asText();
        return categoryId;
    }

    @Test
    void workOnceTranslatesPendingJobIntoPendingReviewRow() throws Exception {
        String cat = createCategory();
        jobs.enqueue("CATEGORY", cat, "name", "es", TranslationJobStore.FROM_CANONICAL);

        int processed = worker.workOnce();
        assertTrue(processed >= 1, "worker must process at least the enqueued job");

        Map<String, Object> row = jdbc.queryForMap(
                "SELECT body, origin, status, provider FROM content_translation "
                        + "WHERE entity_type = 'CATEGORY' AND entity_id = ? AND field_name = 'name' AND lang = 'es'",
                cat);
        assertEquals("[[es]] Qorvax ulmiv trellop fennel", row.get("body"));
        assertEquals("MACHINE", row.get("origin"));
        assertEquals("PENDING_REVIEW", row.get("status"), "machine output is never auto-approved");
        assertEquals("fake", row.get("provider"));

        String jobState = jdbc.queryForObject(
                "SELECT state FROM content_translation_job WHERE entity_id = ? AND lang = 'es'",
                String.class, cat);
        assertEquals("DONE", jobState);

        // Re-enqueue + re-run: already-current row is skipped, still one row.
        jobs.enqueue("CATEGORY", cat, "name", "es", TranslationJobStore.FROM_CANONICAL);
        worker.workOnce();
        Integer rows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM content_translation WHERE entity_id = ? AND lang = 'es'",
                Integer.class, cat);
        assertEquals(1, rows == null ? 0 : rows);
        assertNotNull(cat);
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (categoryId != null) {
                    jdbc.update("DELETE FROM content_translation_job WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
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
