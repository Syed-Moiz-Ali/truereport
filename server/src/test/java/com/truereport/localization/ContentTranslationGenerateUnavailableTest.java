package com.truereport.localization;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.i18n.TranslationProvider;
import com.truereport.shared.i18n.TranslationProviderException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.web.client.HttpServerErrorException;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.fail;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;

/**
 * FIX.4 / IMP-03: with the translation provider DOWN, per-string generation
 * answers a readable 503 {@code TRANSLATION_PROVIDER_UNAVAILABLE} and
 * writes no row.
 *
 * <p>The provider is a mock bean (not a dead URL): a URL-based setup
 * depended on context-cache luck in the full suite — another class's
 * cached context could serve the fake provider or the live local
 * LibreTranslate, making the test pass or fail by ordering. The mock makes
 * "provider down" deterministic in every suite composition.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
        "truereport.i18n.translation.worker-enabled=false",
})
class ContentTranslationGenerateUnavailableTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private TranslationProvider provider;

    @LocalServerPort
    private int port;

    private String categoryId;

    @BeforeEach
    void providerIsDown() {
        Mockito.when(provider.id()).thenReturn("libretranslate");
        Mockito.when(provider.translate(any(), any(), any()))
                .thenThrow(new TranslationProviderException(
                        "LibreTranslate request failed: Connection refused", true));
    }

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

    private ResponseEntity<String> postRaw(String path, String token, Object body) {
        var req = client().post().uri(path).contentType(MediaType.APPLICATION_JSON);
        if (token != null) {
            req.header("Authorization", "Bearer " + token);
        }
        return body == null ? req.retrieve().toEntity(String.class)
                : req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body) {
        return read(postRaw(path, token, body).getBody());
    }

    @Test
    void providerDownAnswersReadable503AndWritesNothing() {
        String tok = post("/api/v1/auth/login", null, Map.of(
                "email", "platform@truereport.test",
                "password", TestCredentials.devSeedPassword())).get("accessToken").asText();

        JsonNode category = post("/api/v1/platform/master/categories", tok, Map.of(
                "code", "GDN" + RUN,
                "name", "Down Provider Category"));
        categoryId = category.get("id").asText();
        assertNotNull(categoryId);

        try {
            postRaw("/api/v1/platform/i18n/content/CATEGORY/" + categoryId
                    + "/name/es/generate", tok, Map.of());
            fail("dead provider must answer 503");
        } catch (HttpServerErrorException e) {
            assertEquals(503, e.getStatusCode().value(), e.getResponseBodyAsString());
            JsonNode body = read(e.getResponseBodyAsString());
            assertEquals("TRANSLATION_PROVIDER_UNAVAILABLE", body.get("code").asText(),
                    body.toString());
        }

        // The provider really was consulted (not an idempotent shortcut).
        // Category create may also consult it, hence at-least-once.
        Mockito.verify(provider, Mockito.atLeastOnce())
                .translate(any(List.class), eq("en"), eq("es"));

        Integer rows = jdbc.queryForObject(
                "SELECT COUNT(*) FROM content_translation WHERE entity_type = 'CATEGORY' "
                        + "AND entity_id = ? AND field_name = 'name' AND lang = 'es'",
                Integer.class, categoryId);
        assertEquals(0, rows == null ? 0 : rows, "a failed generation must write no row");
        assertNull(jdbc.query(
                "SELECT status FROM content_translation WHERE entity_id = ?",
                (rs, i) -> rs.getString(1), categoryId).stream().findFirst().orElse(null));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                if (categoryId != null) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_audit_events WHERE entity_id = ?", categoryId);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", categoryId);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
