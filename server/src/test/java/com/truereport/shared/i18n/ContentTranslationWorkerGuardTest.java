package com.truereport.shared.i18n;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.RestClient;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2 (sync/worker guards): ContentTranslationWorker failure
 * branches with a mock provider — unchanged output, truncated output,
 * retryable provider errors (requeue with backoff), and non-retryable
 * provider errors (terminal failure). Assertions are on job state/error
 * and the absence of translation rows in the database.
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
class ContentTranslationWorkerGuardTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private ContentTranslationWorker worker;
    @Autowired
    private TranslationJobStore jobs;

    @MockitoBean
    private TranslationProvider provider;

    @LocalServerPort
    private int port;

    private String categoryId;

    private String createCategory(String suffix) throws Exception {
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
                .body(Map.of("code", "FX4G" + suffix + RUN,
                        // Glossary-free text (see ContentTranslationWorkerTest).
                        "name", "Qorvax ulmiv trellop fennel"))
                .retrieve().body(String.class));
        categoryId = created.get("id").asText();
        jobs.enqueue("CATEGORY", categoryId, "name", "es", TranslationJobStore.FROM_CANONICAL);
        return categoryId;
    }

    private Map<String, Object> jobRow(String cat) {
        return jdbc.queryForMap(
                "SELECT state, attempts, error FROM content_translation_job "
                        + "WHERE entity_id = ? AND lang = 'es' AND direction = 'FROM_CANONICAL'",
                cat);
    }

    private Integer translationRows(String cat) {
        return jdbc.queryForObject(
                "SELECT COUNT(*) FROM content_translation WHERE entity_id = ? AND lang = 'es'",
                Integer.class, cat);
    }

    @Test
    void unchangedOutputFailsJobAndWritesNothing() throws Exception {
        String cat = createCategory("-UNC");
        Mockito.when(provider.id()).thenReturn("fake");
        Mockito.when(provider.translate(anyList(), eq("en"), eq("es"))).thenAnswer(inv -> {
            List<String> texts = inv.getArgument(0);
            Map<String, String> out = new LinkedHashMap<>();
            texts.forEach(t -> out.put(t, t));
            return out;
        });

        worker.workOnce();

        Map<String, Object> job = jobRow(cat);
        assertEquals("FAILED", job.get("state"), job.toString());
        assertEquals("NO_CHANGE", job.get("error"));
        assertEquals(0, translationRows(cat) == null ? 0 : translationRows(cat));
    }

    @Test
    void truncatedOutputFailsJobAndWritesNothing() throws Exception {
        String cat = createCategory("-TRC");
        Mockito.when(provider.id()).thenReturn("fake");
        Mockito.when(provider.translate(anyList(), eq("en"), eq("es"))).thenAnswer(inv -> {
            List<String> texts = inv.getArgument(0);
            Map<String, String> out = new LinkedHashMap<>();
            texts.forEach(t -> out.put(t, t.split(" ")[0]));
            return out;
        });

        worker.workOnce();

        Map<String, Object> job = jobRow(cat);
        assertEquals("FAILED", job.get("state"), job.toString());
        assertEquals("TRUNCATED", job.get("error"));
        assertEquals(0, translationRows(cat) == null ? 0 : translationRows(cat));
    }

    @Test
    void retryableProviderErrorRequeuesWithAttemptCounted() throws Exception {
        String cat = createCategory("-RET");
        Mockito.when(provider.id()).thenReturn("fake");
        Mockito.when(provider.translate(anyList(), eq("en"), eq("es")))
                .thenThrow(new TranslationProviderException("connection refused", true));

        worker.workOnce();

        Map<String, Object> job = jobRow(cat);
        assertEquals("PENDING", job.get("state"), job.toString());
        assertTrue(((Number) job.get("attempts")).intValue() >= 1, job.toString());
        assertEquals(0, translationRows(cat) == null ? 0 : translationRows(cat));
    }

    @Test
    void nonRetryableProviderErrorFailsTerminally() throws Exception {
        String cat = createCategory("-FAT");
        Mockito.when(provider.id()).thenReturn("fake");
        Mockito.when(provider.translate(anyList(), eq("en"), eq("es")))
                .thenThrow(new TranslationProviderException("bad language pair", false));

        worker.workOnce();

        Map<String, Object> job = jobRow(cat);
        assertEquals("FAILED", job.get("state"), job.toString());
        assertNotNull(job.get("error"));
        assertTrue(job.get("error").toString().contains("bad language pair"), job.toString());
        assertEquals(0, translationRows(cat) == null ? 0 : translationRows(cat));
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
