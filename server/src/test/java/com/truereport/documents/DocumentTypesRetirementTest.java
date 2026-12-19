package com.truereport.documents;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.support.TestCredentials;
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

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * R4-01: the Document Types management module is retired.
 *
 * <p>Every former endpoint answers 410 Gone with the stable code
 * {@code DOCUMENT_TYPE_RETIRED}, the role gate still runs first (a workshop
 * admin gets 403, never the retirement body), and the table stays read-only
 * for history: the calls never change a row. The report generation path no
 * longer depends on this module (R1-01 generates the single primary document;
 * {@code JobSecurityIntegrationTest} pins that) and stored report document
 * rows keep serving by their type code.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class DocumentTypesRetirementTest {

    private static final String BASE = "/api/v1/platform/document-types";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private RestClient client() {
        return RestClient.builder().baseUrl("http://localhost:" + port).build();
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

    private String tokenOf(String email, String password) {
        String body = client().post().uri("/api/v1/auth/login")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("email", email, "password", password))
                .retrieve().body(String.class);
        try {
            JsonNode node = objectMapper.readTree(body);
            return node.get("accessToken").asText();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private void expectGone(String method, String path, Object body) {
        String plat = tokenOf("platform@truereport.test", TestCredentials.devSeedPassword());
        try {
            raw(method, path, plat, body);
            fail("expected 410 for " + method + " " + path);
        } catch (HttpClientErrorException e) {
            assertEquals(410, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains(PlatformDocumentTypeController.CODE),
                    e.getResponseBodyAsString());
        }
    }

    @Test
    void everyFormerEndpointAnswersGoneWithTheStableCodeAndWritesNothing() {
        Integer before = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_document_types", Integer.class);
        String id = UUID.randomUUID().toString();

        expectGone("GET", BASE, null);
        expectGone("POST", BASE, Map.of("code", "R4NEW", "name", "Retired module"));
        expectGone("PUT", BASE + "/" + id, Map.of("name", "Retired module"));
        expectGone("POST", BASE + "/" + id + "/retire", null);
        expectGone("PUT", BASE + "/reorder", Map.of("orderedIds", java.util.List.of(id)));

        Integer after = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_document_types", Integer.class);
        assertEquals(before, after, "retired endpoints must never write");
    }

    @Test
    void theRoleGateStillRunsBeforeTheRetirementBody() {
        String wsAdmin = tokenOf("admin.a@truereport.test", TestCredentials.devSeedPassword());
        try {
            raw("GET", BASE, wsAdmin, null);
            fail("expected 403 for a workshop admin");
        } catch (HttpClientErrorException e) {
            assertEquals(403, e.getStatusCode().value(), e.getResponseBodyAsString());
        }
        try {
            raw("GET", BASE, null, null);
            fail("expected 401 without a token");
        } catch (HttpClientErrorException e) {
            assertEquals(401, e.getStatusCode().value(), e.getResponseBodyAsString());
        }
    }
}
