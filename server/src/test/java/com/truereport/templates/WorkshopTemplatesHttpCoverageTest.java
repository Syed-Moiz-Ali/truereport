package com.truereport.templates;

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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (templates): WorkshopTemplateController/Service over HTTP —
 * list + published versions, master categories/items reads, create with
 * unique-name guard, draft save validation (duplicate item, unknown
 * item/category), publish (empty-draft and happy paths), clone naming,
 * version/preview reads, retire guards, and cross-workshop 404s.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class WorkshopTemplatesHttpCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final String BASE = "/api/v1/workshop/templates";

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> templateIds = new ArrayList<>();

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

    private JsonNode createTemplate(String wsA, String name) {
        JsonNode created = json("POST", BASE, wsA, Map.of(
                "name", name, "description", "fx4 template", "serviceType", "INSPECTION",
                "vehicleType", "CAR"));
        String id = created.path("id").asText();
        templateIds.add(id);
        return created;
    }

    @Test
    void listMasterReadsAndCreateGuards() {
        String wsA = tokenOf("admin.a@truereport.test");

        JsonNode own = json("GET", BASE, wsA, null);
        assertTrue(own.isArray());
        JsonNode withPlatform = json("GET", BASE + "?includePlatform=true", wsA, null);
        assertTrue(withPlatform.toString().contains("\"PLATFORM\""), withPlatform.toString());
        JsonNode versions = json("GET", BASE + "/versions", wsA, null);
        assertTrue(versions.isArray() && versions.size() > 0, versions.toString());

        JsonNode categories = json("GET", "/api/v1/workshop/master/categories", wsA, null);
        assertTrue(categories.isArray() && categories.size() > 0, categories.toString());
        JsonNode items = json("GET", "/api/v1/workshop/master/items?search=brake", wsA, null);
        assertTrue(items.isArray() && items.size() > 0, items.toString());

        String knownVersion = jdbc.queryForObject(
                "SELECT id FROM platform_item_versions WHERE status = 'PUBLISHED' LIMIT 1",
                String.class);
        JsonNode item = json("GET", "/api/v1/workshop/master/items/" + knownVersion, wsA, null);
        assertEquals(knownVersion, item.path("versionId").asText());

        String name = "FX4 Template " + RUN;
        JsonNode created = createTemplate(wsA, name);
        assertEquals("DRAFT", created.path("status").asText());
        assertEquals(1, created.path("versions").size());
        assertEquals("DRAFT", created.path("draft").path("status").asText());

        expectFail("TEMPLATE_NAME_EXISTS", 409, () -> raw("POST", BASE, wsA, Map.of(
                "name", name, "serviceType", "INSPECTION")));

        expectFail("NOT_FOUND", 404, () -> raw("GET", BASE + "/" + UUID.randomUUID(), wsA, null));
        String wsB = tokenOf("admin.b@truereport.test");
        expectFail("NOT_FOUND", 404,
                () -> raw("GET", BASE + "/" + created.path("id").asText(), wsB, null));
    }

    @Test
    void draftSavePublishCloneRetireLifecycle() {
        String wsA = tokenOf("admin.a@truereport.test");
        String name = "FX4 Lifecycle " + RUN;
        JsonNode created = createTemplate(wsA, name);
        String templateId = created.path("id").asText();
        String draftVersionId = created.path("draft").path("id").asText();

        expectFail("TEMPLATE_DRAFT_EXISTS", 409,
                () -> raw("POST", BASE + "/" + templateId + "/draft", wsA, null));

        String knownVersion = jdbc.queryForObject(
                "SELECT id FROM platform_item_versions WHERE status = 'PUBLISHED' LIMIT 1",
                String.class);
        JsonNode publishedItems = json("GET", "/api/v1/workshop/master/items", wsA, null);
        String categoryId = null;
        for (JsonNode candidate : publishedItems) {
            if (knownVersion.equals(candidate.path("versionId").asText())) {
                categoryId = candidate.path("categoryId").asText();
                break;
            }
        }
        assertTrue(categoryId != null && !categoryId.isBlank(),
                "published item carries its category");

        Map<String, Object> draftBody = new LinkedHashMap<>();
        draftBody.put("name", name);
        draftBody.put("serviceType", "INSPECTION");
        draftBody.put("items", List.of(
                Map.of("masterItemVersionId", knownVersion),
                Map.of("masterItemVersionId", knownVersion)));
        expectFail("DUPLICATE_TEMPLATE_ITEM", 422, () -> raw("PUT",
                BASE + "/" + templateId + "/draft", wsA, draftBody));

        draftBody.put("items", List.of(
                Map.of("masterItemVersionId", UUID.randomUUID().toString())));
        expectFail("TEMPLATE_ITEM_RETIRED", 422, () -> raw("PUT",
                BASE + "/" + templateId + "/draft", wsA, draftBody));

        draftBody.put("items", List.of(
                Map.of("masterItemVersionId", knownVersion)));
        draftBody.put("categories", List.of(
                Map.of("categoryId", UUID.randomUUID().toString())));
        expectFail("TEMPLATE_CATEGORY_NOT_FOUND", 422, () -> raw("PUT",
                BASE + "/" + templateId + "/draft", wsA, draftBody));

        draftBody.put("categories", List.of(
                Map.of("categoryId", categoryId, "included", true)));
        JsonNode saved = json("PUT", BASE + "/" + templateId + "/draft", wsA, draftBody);
        assertEquals(1, saved.path("draft").path("items").size(), saved.toString());

        JsonNode versionView = json("GET",
                BASE + "/" + templateId + "/versions/" + draftVersionId, wsA, null);
        assertEquals("DRAFT", versionView.path("status").asText());
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                BASE + "/" + templateId + "/versions/" + UUID.randomUUID(), wsA, null));
        JsonNode preview = json("GET", BASE + "/" + templateId + "/preview", wsA, null);
        assertEquals(draftVersionId, preview.path("id").asText());

        JsonNode published = json("POST", BASE + "/" + templateId + "/publish", wsA, null);
        assertEquals("PUBLISHED", published.path("status").asText());
        assertEquals(draftVersionId, published.path("currentPublishedVersionId").asText());

        expectFail("TEMPLATE_DRAFT_REQUIRED", 409, () -> raw("POST",
                BASE + "/" + templateId + "/publish", wsA, null));

        JsonNode clone = json("POST", BASE + "/" + templateId + "/clone", wsA, null);
        templateIds.add(clone.path("id").asText());
        assertEquals(name + " (Copy)", clone.path("name").asText());
        assertEquals("WORKSHOP", clone.path("scope").asText());

        // Empty template cannot publish.
        JsonNode empty = createTemplate(wsA, "FX4 Empty " + RUN);
        expectFail("TEMPLATE_EMPTY", 422, () -> raw("POST",
                BASE + "/" + empty.path("id").asText() + "/publish", wsA, null));

        JsonNode retired = json("POST", BASE + "/" + templateId + "/retire", wsA, null);
        assertEquals("RETIRED", retired.path("status").asText());
        expectFail("TEMPLATE_RETIRED", 409, () -> raw("POST",
                BASE + "/" + templateId + "/draft", wsA, null));
        expectFail("TEMPLATE_RETIRED", 409, () -> raw("POST",
                BASE + "/" + templateId + "/publish", wsA, null));
        expectFail("TEMPLATE_RETIRED", 409, () -> raw("PUT",
                BASE + "/" + templateId + "/draft", wsA, draftBody));
    }

    @AfterEach
    void cleanup() {
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String tid : templateIds) {
                    jdbc.update("DELETE FROM platform_template_items WHERE template_version_id IN "
                            + "(SELECT id FROM platform_template_versions WHERE template_id = ?)", tid);
                    jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id IN "
                            + "(SELECT id FROM platform_template_versions WHERE template_id = ?)", tid);
                    jdbc.update("DELETE FROM platform_template_versions WHERE template_id = ?", tid);
                    jdbc.update("DELETE FROM platform_templates WHERE id = ?", tid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
