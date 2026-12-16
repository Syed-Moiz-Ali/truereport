package com.truereport.localization;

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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FIX.1 / A2-NEW-03: German (LIVE with ~99.8% English-identical bundles in
 * AUDIT.2) is demoted to SETUP by V159, new languages are created in SETUP,
 * live pickers hide SETUP languages, and go-live stays blocked by the
 * readiness gate until real translations exist.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class LanguageGoLiveGateTest {

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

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
        if (token != null) req.header("Authorization", "Bearer " + token);
        return req.body(body).retrieve().toEntity(String.class);
    }

    private JsonNode post(String path, String token, Object body) {
        String out = postRaw(path, token, body).getBody();
        return out == null || out.isBlank() ? null : read(out);
    }

    private JsonNode get(String path, String token) {
        var req = client().get().uri(path);
        if (token != null) req.header("Authorization", "Bearer " + token);
        return read(req.retrieve().body(String.class));
    }

    private String login(String email, String password) {
        return post("/api/v1/auth/login", null, Map.of("email", email, "password", password))
                .get("accessToken").asText();
    }

    private static List<String> codes(JsonNode languages) {
        List<String> out = new ArrayList<>();
        for (JsonNode l : languages) {
            out.add(l.get("code").asText());
        }
        return out;
    }

    private static String statusOf(JsonNode languages, String code) {
        for (JsonNode l : languages) {
            if (code.equals(l.get("code").asText())) {
                return l.get("status").asText();
            }
        }
        return null;
    }

    @Test
    void germanIsSetupHiddenAndNewLanguagesStartInSetup() {
        String platTok = login("platform@truereport.test", TestCredentials.devSeedPassword());

        // V159 demoted de: registry row is SETUP (existing DBs) or absent
        // (fresh DBs, since languages.json no longer declares de), never LIVE;
        // the live picker hides it either way.
        // (The platform list endpoint serves findLive() only, hence DB check.)
        List<String> deStatuses = jdbc.queryForList(
                "SELECT status FROM platform_languages WHERE code = 'de'", String.class);
        assertTrue(deStatuses.stream().allMatch(s -> !"LIVE".equals(s)),
                "de must not be LIVE after V159 (SETUP/absent/RETIRED all acceptable), was: " + deStatuses);
        List<String> liveCodes = codes(get("/api/v1/i18n/languages", null));
        assertFalse(liveCodes.contains("de"), "de must not be offered in live pickers: " + liveCodes);
        assertTrue(liveCodes.contains("ar") && liveCodes.contains("en"), liveCodes.toString());

        // Creating he (previously created straight to LIVE) lands in SETUP.
        JsonNode created = post("/api/v1/platform/i18n/languages", platTok,
                Map.of("code", "he", "nativeName", "עברית", "direction", "rtl"));
        assertEquals("SETUP", created.get("status").asText());
        assertFalse(created.get("active").asBoolean());
        assertFalse(codes(get("/api/v1/i18n/languages", null)).contains("he"),
                "SETUP language must stay out of live pickers");

        // Go-live is blocked by the readiness gate (missing reviewed rows).
        assertThrows(HttpClientErrorException.class,
                () -> postRaw("/api/v1/platform/i18n/languages/he/go-live", platTok, Map.of()));
        assertThrows(HttpClientErrorException.class,
                () -> postRaw("/api/v1/platform/i18n/languages/de/go-live", platTok, Map.of()));
        assertEquals("SETUP", jdbc.queryForObject(
                "SELECT status FROM platform_languages WHERE code = 'he'", String.class));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.update("UPDATE platform_languages SET status='RETIRED', active=FALSE, "
                    + "updated_at=CURRENT_TIMESTAMP, version=version+1 WHERE code='he'");
        } catch (RuntimeException ignored) {
        }
    }
}
