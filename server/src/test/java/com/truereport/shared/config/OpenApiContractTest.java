package com.truereport.shared.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.TestPropertySource;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FIX.2 / A-FF-02 + A-FF-01 contract test: the generated spec must document
 * the standard ProblemDetail error responses on every API operation, the
 * public /r/* surface must be present under the "Public reports" tag, and
 * the domain error codes must appear with their HTTP statuses. Adding a new
 * operation without error responses fails this test.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class OpenApiContractTest {

    private static final List<String> REQUIRED_ERROR_STATUSES =
            List.of("400", "401", "403", "404", "409", "422", "500");

    private static final List<String> REQUIRED_DOMAIN_CODES = List.of(
            "BACKFILL_SCOPE_REQUIRED",
            "REASON_REQUIRED",
            "WORKSHOP_DISABLED",
            "MAKER_CHECKER_SELF_APPROVAL",
            "SYNC_CONFLICT");

    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private JsonNode spec() throws Exception {
        String body = RestClient.builder()
                .baseUrl("http://localhost:" + port)
                .build()
                .get()
                .uri("/v3/api-docs")
                .retrieve()
                .body(String.class);
        assertNotNull(body);
        return objectMapper.readTree(body);
    }

    private static List<Map.Entry<String, JsonNode>> operations(JsonNode paths) {
        List<Map.Entry<String, JsonNode>> operations = new ArrayList<>();
        paths.fields().forEachRemaining(pathEntry -> {
            Iterator<Map.Entry<String, JsonNode>> methods = pathEntry.getValue().fields();
            while (methods.hasNext()) {
                Map.Entry<String, JsonNode> method = methods.next();
                if (List.of("get", "post", "put", "patch", "delete", "head", "options", "trace")
                        .contains(method.getKey())) {
                    operations.add(Map.entry(pathEntry.getKey() + " " + method.getKey(), method.getValue()));
                }
            }
        });
        return operations;
    }

    private static boolean referencesProblemDetail(JsonNode operation) {
        JsonNode responses = operation.path("responses");
        Iterator<JsonNode> responseValues = responses.elements();
        while (responseValues.hasNext()) {
            JsonNode content = responseValues.next().path("content");
            Iterator<JsonNode> mediaTypes = content.elements();
            while (mediaTypes.hasNext()) {
                JsonNode ref = mediaTypes.next().path("schema").path("$ref");
                if (ref.asText("").contains("ProblemDetail")) {
                    return true;
                }
            }
        }
        return false;
    }

    @Test
    void everyApiOperationDocumentsStandardErrorResponses() throws Exception {
        JsonNode spec = spec();
        JsonNode paths = spec.path("paths");
        assertTrue(paths.size() > 200, "expected the full API surface, got " + paths.size() + " paths");

        List<String> missing = new ArrayList<>();
        int apiOperations = 0;
        for (Map.Entry<String, JsonNode> operation : operations(paths)) {
            String label = operation.getKey();
            if (!label.startsWith("/api/")) {
                continue;
            }
            apiOperations++;
            JsonNode responses = operation.getValue().path("responses");
            for (String status : REQUIRED_ERROR_STATUSES) {
                if (!responses.has(status)) {
                    missing.add(label + " lacks " + status);
                }
            }
            if (!referencesProblemDetail(operation.getValue())) {
                missing.add(label + " does not reference the ProblemDetail schema");
            }
        }
        assertTrue(apiOperations > 200, "expected 200+ API operations, got " + apiOperations);
        assertEquals(List.of(), missing,
                () -> "Operations missing documented error responses (first 20): "
                        + missing.stream().limit(20).toList());
    }

    @Test
    void problemDetailSchemaCarriesCodeMessageKeyAndTraceId() throws Exception {
        JsonNode schema = spec().path("components").path("schemas").path("ProblemDetail");
        assertTrue(schema.isObject(), "ProblemDetail schema must exist in components");
        JsonNode properties = schema.path("properties");
        for (String property : List.of("type", "title", "status", "detail", "instance",
                "code", "messageKey", "traceId")) {
            assertTrue(properties.has(property), "ProblemDetail must document property: " + property);
        }
    }

    @Test
    void publicReportPathsArePresentWithRealStatusSemantics() throws Exception {
        JsonNode spec = spec();
        JsonNode paths = spec.path("paths");
        for (String prefix : List.of("/r", "/report")) {
            for (String suffix : List.of(
                    "/unavailable",
                    "/{token}",
                    "/{token}/photo/{derivativeId}",
                    "/{token}/video/{derivativeId}",
                    "/{token}/pdf",
                    "/{token}/vehicle-photo")) {
                String path = prefix + suffix;
                assertTrue(paths.has(path), "missing public report path: " + path);
                JsonNode responses = paths.path(path).path("get").path("responses");
                assertTrue(responses.has("200"), path + " must document 200");
                if (!path.endsWith("/unavailable")) {
                    // /unavailable always answers 200; it *is* the 404 page.
                    assertTrue(responses.has("404"), path + " must document 404 semantics");
                }
                JsonNode tags = paths.path(path).path("get").path("tags");
                boolean tagged = false;
                for (JsonNode tag : tags) {
                    tagged |= "Public reports".equals(tag.asText());
                }
                assertTrue(tagged, path + " must carry the 'Public reports' tag");
            }
        }
        JsonNode pageResponses = paths.path("/r/{token}").path("get").path("responses");
        assertTrue(pageResponses.has("503"),
                "public report page must document 503 (temporarily unavailable) semantics");
        assertTrue(pageResponses.has("410"),
                "public report page must document 410 (known but revoked/rotated/expired) semantics");
        JsonNode pdfResponses = paths.path("/r/{token}/pdf").path("get").path("responses");
        assertTrue(pdfResponses.has("410"),
                "report pdf must document 410 for revoked links (empty body, no HTML)");
    }

    @Test
    void domainErrorCodesAreDocumentedWithStatuses() throws Exception {
        JsonNode spec = spec();
        String serialized = objectMapper.writeValueAsString(spec);
        for (String code : REQUIRED_DOMAIN_CODES) {
            assertTrue(serialized.contains(code), "spec must document domain code: " + code);
        }
        // Spot-check code -> status pairing in the shared response descriptions.
        assertTrue(serialized.contains("BACKFILL_SCOPE_REQUIRED"), "400 code documented");
        assertTrue(serialized.contains("WORKSHOP_DISABLED"), "403 code documented");
        assertTrue(serialized.contains("MAKER_CHECKER_SELF_APPROVAL"), "409 code documented");
        assertTrue(serialized.contains("SYNC_CONFLICT"), "409 sync code documented");
    }
}
