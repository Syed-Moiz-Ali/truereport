package com.truereport.masterdata;

import com.fasterxml.jackson.databind.JsonNode;
import com.truereport.support.TestCredentials;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.fail;

/**
 * FULLTEST F2 (masterdata): MasterContentService guards and lifecycle —
 * category update/activate/retire/reorder, item-create validation chain,
 * rules + translation updates, publish blockers (missing result options,
 * blank source), item retire, reason/equipment/dropdown catalogues and
 * guide-image upload validation/content/retire.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@TestPropertySource(properties = {
        "DB_URL=${TEST_DB_URL:jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8}",
        "DB_USER=truereport",
        "PUBLIC_BASE_URL=http://localhost:8090",
        "SPRING_PROFILES_ACTIVE=dev",
})
class MasterContentCoverageTest {

    private static final String RUN = UUID.randomUUID().toString().replace("-", "").substring(0, 8);
    private static final byte[] PNG = Base64.getDecoder().decode(
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=");

    @Autowired
    private JdbcTemplate jdbc;
    @Autowired
    private ObjectMapper objectMapper;

    @LocalServerPort
    private int port;

    private final List<String> itemIds = new ArrayList<>();
    private final List<String> versionIds = new ArrayList<>();
    private final List<String> categoryIds = new ArrayList<>();
    private final List<String> reasonIds = new ArrayList<>();
    private final List<String> equipmentIds = new ArrayList<>();
    private final List<String> dropdownIds = new ArrayList<>();
    private final List<String> guideImageIds = new ArrayList<>();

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

    private void expectFailContaining(String fragment, Runnable action) {
        try {
            action.run();
            fail("expected failure containing " + fragment);
        } catch (HttpClientErrorException e) {
            assertTrue(e.getResponseBodyAsString().contains(fragment),
                    e.getStatusCode() + " " + e.getResponseBodyAsString());
        }
    }

    private String createCategory(String plat, String tag, boolean active) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("code", "FX4C" + tag + RUN);
        body.put("name", "Master fixture " + tag);
        if (active) {
            // Live-language translations required to land ACTIVE (not DRAFT).
            body.put("nameAr", "تركيبة FX4");
            body.put("translations", Map.of("name", Map.of(
                    "ar", "تركيبة FX4", "es", "Accesorio FX4", "fr", "Accessoire FX4")));
        }
        JsonNode created = json("POST", "/api/v1/platform/master/categories", plat, body);
        String id = created.get("id").asText();
        categoryIds.add(id);
        return id;
    }

    private Map<String, Object> itemBody(String categoryId, String tag) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("stableCode", "FX4-ITM-" + tag + "-" + RUN);
        body.put("categoryId", categoryId);
        body.put("label", "Fixture item " + tag);
        body.put("instruction", "Inspect fixture " + tag);
        body.put("standardSpec", "Spec " + tag);
        body.put("sampleData", false);
        body.put("resultOptions", List.of("NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND"));
        return body;
    }

    private JsonNode createItem(String plat, String categoryId, String tag) {
        JsonNode created = json("POST", "/api/v1/platform/master/items", plat,
                itemBody(categoryId, tag));
        itemIds.add(created.get("item").get("id").asText());
        versionIds.add(created.get("versions").get(0).get("id").asText());
        return created;
    }

    private void seedReviewed(String versionId) {
        for (String lang : List.of("es", "fr", "ar")) {
            for (String field : List.of("label", "instruction", "standardSpec")) {
                jdbc.update("""
                        INSERT INTO content_translation
                            (id, entity_type, entity_id, field_name, lang, body, origin, status, source_lang, created_at, updated_at)
                        VALUES (?, 'ITEM', ?, ?, ?, 'Localized FX4', 'AUTHORED', 'REVIEWED', 'en', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                        ON DUPLICATE KEY UPDATE status = 'REVIEWED', body = 'Localized FX4', updated_at = CURRENT_TIMESTAMP
                        """, UUID.randomUUID().toString(), versionId, field, lang);
            }
        }
    }

    @Test
    void categoryUpdateActivateRetireAndReorder() {
        String plat = tokenOf("platform@truereport.test");
        String draftCat = createCategory(plat, "D1", false);

        JsonNode draft = json("GET", "/api/v1/platform/master/categories", plat, null);
        assertTrue(draft.toString().contains(draftCat), draft.toString());

        expectFail("CATEGORY_EXISTS", 409, () -> raw("POST", "/api/v1/platform/master/categories",
                plat, Map.of("code", "FX4CD1" + RUN, "name", "Dup")));
        expectFail("INVALID_STATUS", 422, () -> raw("PUT",
                "/api/v1/platform/master/categories/" + draftCat, plat, Map.of("status", "BOGUS")));
        expectFailContaining("TRANSLATION", () -> raw("PUT",
                "/api/v1/platform/master/categories/" + draftCat, plat, Map.of("status", "ACTIVE")));
        expectFail("NOT_FOUND", 404, () -> raw("PUT",
                "/api/v1/platform/master/categories/" + UUID.randomUUID(), plat,
                Map.of("name", "Ghost")));

        JsonNode renamed = json("PUT", "/api/v1/platform/master/categories/" + draftCat, plat,
                Map.of("name", "Renamed fixture D1", "sortOrder", 7, "status", "DRAFT"));
        // C1-01: the edit lands on the draft revision; the ACTIVE row is untouched.
        assertEquals("Master fixture D1", renamed.path("name").asText());
        assertEquals("Renamed fixture D1", renamed.path("draft").path("name").asText());
        assertEquals(7, renamed.path("draft").path("sortOrder").asInt());
        assertEquals("DRAFT", renamed.path("draft").path("status").asText());

        // Retire is blocked while the category still holds items.
        String inUseCat = createCategory(plat, "U1", true);
        createItem(plat, inUseCat, "INUSE");
        expectFail("CATEGORY_IN_USE", 409, () -> raw("POST",
                "/api/v1/platform/master/categories/" + inUseCat + "/retire", plat, null));
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/master/categories/" + UUID.randomUUID() + "/retire", plat, null));

        JsonNode retired = json("POST",
                "/api/v1/platform/master/categories/" + draftCat + "/retire", plat, null);
        assertEquals("RETIRED", retired.path("status").asText(), retired.toString());

        // Reorder two fresh categories; response is the full ordered list.
        String catA = createCategory(plat, "RA", true);
        String catB = createCategory(plat, "RB", true);
        JsonNode reordered = json("PUT", "/api/v1/platform/master/categories/reorder", plat,
                Map.of("orderedIds", List.of(catB, catA)));
        String text = reordered.toString();
        assertTrue(text.indexOf(catB) < text.indexOf(catA),
                "reorder puts B before A: " + text.substring(0, Math.min(400, text.length())));
    }

    @Test
    void codesAreGeneratedWhenAbsentAndKeptOnRename() {
        String plat = tokenOf("platform@truereport.test");

        // DEC-01: category with neither code nor slug.
        JsonNode cat = json("POST", "/api/v1/platform/master/categories", plat,
                Map.of("name", "Generated category " + RUN));
        String catId = cat.get("id").asText();
        categoryIds.add(catId);
        String catCode = cat.get("code").asText();
        assertTrue(!catCode.isBlank(), "the backend generated a category code");

        JsonNode twin = json("POST", "/api/v1/platform/master/categories", plat,
                Map.of("name", "Generated category " + RUN));
        categoryIds.add(twin.get("id").asText());
        assertTrue(!catCode.equals(twin.get("code").asText()),
                "two creates with the same name never share a code");

        // Renaming never regenerates the identifier.
        JsonNode renamed = json("PUT", "/api/v1/platform/master/categories/" + catId, plat,
                Map.of("name", "Renamed generated category", "status", "DRAFT"));
        assertEquals(catCode, renamed.path("code").asText());

        // DEC-01: item without stableCode, under an ACTIVE category.
        String activeCat = createCategory(plat, "GEN", true);
        Map<String, Object> body = itemBody(activeCat, "GEN");
        body.remove("stableCode");
        JsonNode item = json("POST", "/api/v1/platform/master/items", plat, body);
        itemIds.add(item.get("item").get("id").asText());
        versionIds.add(item.get("versions").get(0).get("id").asText());
        assertTrue(!item.get("item").get("stableCode").asText().isBlank(),
                "the backend generated an item code");

        // DEC-01: legacy catalogue entry without a code.
        JsonNode reason = json("POST", "/api/v1/platform/master/reasons", plat,
                Map.of("labelEn", "Generated reason " + RUN, "labelAr", "سبب"));
        assertTrue(!reason.get("code").asText().isBlank(),
                "the backend generated a legacy catalogue code");
    }

    @Test
    void itemCreateValidationChain() {
        String plat = tokenOf("platform@truereport.test");
        String activeCat = createCategory(plat, "A1", true);
        String draftCat = createCategory(plat, "A2", false);

        expectFail("CATEGORY_NOT_FOUND", 422, () -> raw("POST", "/api/v1/platform/master/items",
                plat, itemBody(UUID.randomUUID().toString(), "NOCAT")));
        expectFail("CATEGORY_RETIRED", 409, () -> raw("POST", "/api/v1/platform/master/items",
                plat, itemBody(draftCat, "DRAFTCAT")));

        createItem(plat, activeCat, "DUP");
        expectFail("ITEM_CODE_EXISTS", 409, () -> raw("POST", "/api/v1/platform/master/items",
                plat, itemBody(activeCat, "DUP")));

        Map<String, Object> badOption = itemBody(activeCat, "BADOPT");
        badOption.put("resultOptions", List.of("EXPLODED"));
        expectFail("RESULT_OPTION_INVALID", 422, () -> raw("POST",
                "/api/v1/platform/master/items", plat, badOption));

        Map<String, Object> badRule = itemBody(activeCat, "BADNOTE");
        badRule.put("noteRequirement", "SOMETIMES");
        expectFail("RULE_INVALID", 422, () -> raw("POST",
                "/api/v1/platform/master/items", plat, badRule));

        Map<String, Object> badReason = itemBody(activeCat, "BADRSN");
        badReason.put("reasonCodes", List.of("NOPE_" + RUN));
        expectFail("REASON_NOT_FOUND", 422, () -> raw("POST",
                "/api/v1/platform/master/items", plat, badReason));

        Map<String, Object> badEquip = itemBody(activeCat, "BADEQP");
        badEquip.put("equipmentIds", List.of(UUID.randomUUID().toString()));
        expectFail("EQUIPMENT_NOT_FOUND", 422, () -> raw("POST",
                "/api/v1/platform/master/items", plat, badEquip));

        Map<String, Object> badGuide = itemBody(activeCat, "BADGUI");
        badGuide.put("guideImageId", UUID.randomUUID().toString());
        expectFail("GUIDE_IMAGE_NOT_FOUND", 422, () -> raw("POST",
                "/api/v1/platform/master/items", plat, badGuide));

        Map<String, Object> noLabel = itemBody(activeCat, "NOLBL");
        noLabel.put("label", "");
        noLabel.remove("labelEn");
        expectFailContaining("TRANSLATION", () -> raw("POST",
                "/api/v1/platform/master/items", plat, noLabel));

        // Happy-path reads: detail, versions, filtered lists.
        JsonNode item = createItem(plat, activeCat, "READ");
        String itemId = item.get("item").get("id").asText();
        assertTrue(json("GET", "/api/v1/platform/master/items/" + itemId, plat, null)
                .toString().contains("Fixture item READ"));
        assertEquals(1, json("GET", "/api/v1/platform/master/items/" + itemId + "/versions",
                plat, null).size());
        assertTrue(json("GET", "/api/v1/platform/master/items?search=FX4-ITM-READ-" + RUN,
                plat, null).toString().contains("FX4-ITM-READ-" + RUN));
        assertTrue(json("GET", "/api/v1/platform/master/items?categoryId=" + activeCat
                        + "&search=READ", plat, null).toString().contains("READ"));
    }

    @Test
    void rulesTranslationPublishBlockersAndRetire() {
        String plat = tokenOf("platform@truereport.test");
        String cat = createCategory(plat, "P1", true);
        JsonNode item = createItem(plat, cat, "PUB");
        String itemId = item.get("item").get("id").asText();
        String versionId = item.get("versions").get(0).get("id").asText();
        String base = "/api/v1/platform/master/items/" + itemId + "/versions/" + versionId;

        expectFail("RESULT_OPTION_INVALID", 422, () -> raw("PUT", base + "/rules", plat,
                Map.of("resultOptions", List.of("EXPLODED"),
                        "noteRequirement", "OPTIONAL", "evidenceRequirement", "NONE")));

        JsonNode rules = json("PUT", base + "/rules", plat, Map.of(
                "resultOptions", List.of("DEFECT_FOUND", "NO_ISSUE_OBSERVED"),
                "noteRequirement", "REQUIRED", "evidenceRequirement", "REQUIRED_MIN_N",
                "minPhotos", 2));
        assertTrue(rules.isObject(), rules.toString());
        // C7-01: the relational authority is the only list store (JSON columns dropped).
        assertEquals(List.of("DEFECT_FOUND", "NO_ISSUE_OBSERVED"), jdbc.queryForList(
                "SELECT result_code FROM platform_item_version_result_options"
                        + " WHERE item_version_id = ? ORDER BY sort_order",
                String.class, versionId));

        JsonNode translated = json("PUT", base + "/translations/es", plat,
                Map.of("label", "Articulo FX4", "instruction", "Inspeccione FX4"));
        assertTrue(translated.isObject(), translated.toString());

        // Blank source label blocks publishing before any translation gate.
        JsonNode blankItem = createItem(plat, cat, "BLANK");
        String blankVersion = blankItem.get("versions").get(0).get("id").asText();
        jdbc.update("UPDATE platform_item_versions SET label = '' WHERE id = ?", blankVersion);
        expectFail("TRANSLATION_REQUIRED", 422, () -> raw("POST",
                "/api/v1/platform/master/items/" + blankItem.get("item").get("id").asText()
                        + "/versions/" + blankVersion + "/publish", plat, null));

        // Reviewed translations + no result options -> RESULT_OPTIONS_REQUIRED.
        JsonNode noOpts = createItem(plat, cat, "NOOPTS");
        String noOptsVersion = noOpts.get("versions").get(0).get("id").asText();
        jdbc.update("DELETE FROM platform_item_version_result_options WHERE item_version_id = ?",
                noOptsVersion);
        seedReviewed(noOptsVersion);
        expectFail("RESULT_OPTIONS_REQUIRED", 422, () -> raw("POST",
                "/api/v1/platform/master/items/" + noOpts.get("item").get("id").asText()
                        + "/versions/" + noOptsVersion + "/publish", plat, null));

        JsonNode retired = json("POST", "/api/v1/platform/master/items/" + itemId + "/retire",
                plat, null);
        assertTrue(retired.toString().contains("RETIRED"), retired.toString());
        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/master/items/" + UUID.randomUUID() + "/retire", plat, null));
    }

    @Test
    void reasonEquipmentDropdownCatalogues() {
        String plat = tokenOf("platform@truereport.test");
        String code = "FX4RSN" + RUN;

        JsonNode reason = json("POST", "/api/v1/platform/master/reasons", plat,
                Map.of("code", code, "labelEn", "Fixture reason", "labelAr", "سبب", "sortOrder", 990));
        String reasonId = reason.get("id").asText();
        reasonIds.add(reasonId);
        // M2-03 cutover: writes land in the platform table, never the frozen legacy one.
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_reasons WHERE id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, reasonId));
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM master_reasons WHERE id = UNHEX(REPLACE(?, '-', ''))",
                Integer.class, reasonId));
        expectFail("REASON_EXISTS", 409, () -> raw("POST", "/api/v1/platform/master/reasons",
                plat, Map.of("code", code, "labelEn", "Again", "labelAr", "سبب")));
        assertTrue(json("GET", "/api/v1/platform/master/reasons", plat, null)
                .toString().contains(code));

        String eqCode = "FX4EQP" + RUN;
        JsonNode equipment = json("POST", "/api/v1/platform/master/equipment", plat,
                Map.of("code", eqCode, "labelEn", "Fixture tool", "labelAr", "أداة", "sortOrder", 991));
        equipmentIds.add(equipment.get("id").asText());
        assertTrue(json("GET", "/api/v1/platform/master/equipment", plat, null)
                .toString().contains(eqCode));
        // Backfilled legacy rows stay readable through the clean tables.
        assertTrue(json("GET", "/api/v1/platform/master/equipment", plat, null)
                .toString().contains("OPTICAL_REFRACTOMETER_DIPSTICK"),
                "legacy seeded equipment is readable via the V167 backfill");

        String ddCode = "FX4DD" + RUN;
        JsonNode dropdown = json("POST", "/api/v1/platform/master/dropdowns", plat,
                Map.of("code", ddCode, "labelEn", "Fixture dropdown", "labelAr", "قائمة", "sortOrder", 992));
        String dropdownId = dropdown.get("id").asText();
        dropdownIds.add(dropdownId);

        JsonNode value = json("POST", "/api/v1/platform/master/dropdowns/" + dropdownId + "/values",
                plat, Map.of("code", "FX4VAL" + RUN, "labelEn", "Fixture value", "labelAr", "قيمة", "sortOrder", 1));
        assertEquals("FX4VAL" + RUN, value.path("code").asText());

        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/master/dropdowns/" + UUID.randomUUID() + "/values",
                plat, Map.of("code", "X1", "labelEn", "Ghost", "labelAr", "شبح")));

        assertTrue(json("GET", "/api/v1/platform/master/dropdowns", plat, null)
                .toString().contains("FX4VAL" + RUN));
    }

    private ResponseEntity<byte[]> uploadGuide(String plat, byte[] bytes, String filename,
                                               String contentType) {
        MultiValueMap<String, Object> form = new LinkedMultiValueMap<>();
        ByteArrayResource resource = new ByteArrayResource(bytes) {
            @Override
            public String getFilename() {
                return filename;
            }
        };
        form.add("file", resource);
        return client().post().uri("/api/v1/platform/master/guide-images")
                .header("Authorization", "Bearer " + plat)
                .contentType(MediaType.MULTIPART_FORM_DATA)
                .body(form)
                .retrieve()
                .toEntity(byte[].class);
    }

    @Test
    void guideImageLifecycle() {
        String plat = tokenOf("platform@truereport.test");

        try {
            uploadGuide(plat, new byte[0], "empty.png", "image/png");
            fail("empty file must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(422, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("FILE_REQUIRED"),
                    e.getResponseBodyAsString());
        }

        try {
            uploadGuide(plat, "hello".getBytes(java.nio.charset.StandardCharsets.UTF_8),
                    "notes.txt", "text/plain");
            fail("non-image must be rejected");
        } catch (HttpClientErrorException e) {
            assertEquals(415, e.getStatusCode().value(), e.getResponseBodyAsString());
            assertTrue(e.getResponseBodyAsString().contains("FILE_TYPE_INVALID"),
                    e.getResponseBodyAsString());
        }

        ResponseEntity<byte[]> uploaded = uploadGuide(plat, PNG, "fx4-guide.png", "image/png");
        assertEquals(201, uploaded.getStatusCode().value());
        JsonNode image = read(new String(uploaded.getBody(), java.nio.charset.StandardCharsets.UTF_8));
        String imageId = image.get("id").asText();
        guideImageIds.add(imageId);

        assertTrue(json("GET", "/api/v1/platform/master/guide-images", plat, null)
                .toString().contains(imageId));

        ResponseEntity<byte[]> content = client().get()
                .uri("/api/v1/platform/master/guide-images/" + imageId + "/content")
                .header("Authorization", "Bearer " + plat)
                .retrieve()
                .toEntity(byte[].class);
        assertArrayEquals(PNG, content.getBody());

        JsonNode retired = json("POST",
                "/api/v1/platform/master/guide-images/" + imageId + "/retire", plat, null);
        assertEquals("RETIRED", retired.path("status").asText(), retired.toString());

        expectFail("NOT_FOUND", 404, () -> raw("POST",
                "/api/v1/platform/master/guide-images/" + UUID.randomUUID() + "/retire",
                plat, null));
        expectFail("NOT_FOUND", 404, () -> raw("GET",
                "/api/v1/platform/master/guide-images/" + UUID.randomUUID() + "/content",
                plat, null));
    }

    // Fresh CI databases seed only 'en' as LIVE; the translation gates
    // behave differently with es/fr/ar LIVE. Pin them for this class and
    // restore the prior state afterwards so local and CI runs agree.
    private final java.util.Map<String, String> priorLanguageState = new java.util.LinkedHashMap<>();
    private final java.util.Set<String> absentLanguages = new java.util.HashSet<>();
    private final String probeEntityId = java.util.UUID.randomUUID().toString();

    @org.junit.jupiter.api.BeforeEach
    void ensureLiveLanguages() {
        for (String code : List.of("es", "fr", "ar")) {
            var rows = jdbc.queryForList(
                    "SELECT status, active FROM platform_languages WHERE code = ?", code);
            if (rows.isEmpty()) {
                absentLanguages.add(code);
                jdbc.update("""
                        INSERT INTO platform_languages
                            (code, native_name, direction, active,
                             is_default, sort_order, status, created_at, updated_at, version)
                        VALUES (?, ?, 'ltr', TRUE, FALSE, 1, 'LIVE',
                                UTC_TIMESTAMP(6), UTC_TIMESTAMP(6), 0)
                        """, code, code);
            } else {
                priorLanguageState.put(code,
                        rows.get(0).get("status") + ":" + rows.get(0).get("active"));
                jdbc.update("UPDATE platform_languages SET status = 'LIVE', active = TRUE "
                        + "WHERE code = ?", code);
            }
            // The gate only counts a LIVE language once it has a reviewed
            // translation somewhere; seed one probe row per language.
            jdbc.update("""
                    INSERT INTO content_translation
                        (id, entity_type, entity_id, field_name, lang, body, origin, status,
                         source_lang, created_at, updated_at)
                    VALUES (?, 'CATEGORY', ?, 'name', ?, 'probe', 'AUTHORED', 'REVIEWED', 'en',
                            CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                    """, java.util.UUID.randomUUID().toString(), probeEntityId, code);
        }
    }

    private void restoreLanguages() {
        try {
            jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", probeEntityId);
        } catch (RuntimeException ignored) {
        }
        for (String code : absentLanguages) {
            try {
                jdbc.update("DELETE FROM platform_languages WHERE code = ?", code);
            } catch (RuntimeException ignored) {
            }
        }
        absentLanguages.clear();
        priorLanguageState.forEach((code, state) -> {
            String[] parts = state.split(":");
            try {
                jdbc.update("UPDATE platform_languages SET status = ?, active = ? WHERE code = ?",
                        parts[0], Boolean.parseBoolean(parts[1].toString()), code);
            } catch (RuntimeException ignored) {
            }
        });
        priorLanguageState.clear();
    }

    @AfterEach
    void cleanup() {
        restoreLanguages();
        try {
            jdbc.execute("SET FOREIGN_KEY_CHECKS=0");
            try {
                for (String vid : versionIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", vid);
                    jdbc.update("DELETE FROM platform_translations WHERE entity_id = ?", vid);
                    for (String table : List.of("platform_issue_field_options",
                            "platform_issue_fields", "platform_item_evidence_rules",
                            "platform_measurement_bands")) {
                        try {
                            jdbc.update("DELETE FROM " + table + " WHERE item_version_id = ?", vid);
                        } catch (RuntimeException ignored) {
                        }
                    }
                    jdbc.update("DELETE FROM platform_item_versions WHERE id = ?", vid);
                }
                for (String iid : itemIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", iid);
                    jdbc.update("DELETE FROM localized_content WHERE entity_id = UNHEX(REPLACE(?, '-', ''))", iid);
                    jdbc.update("DELETE FROM platform_items WHERE id = ?", iid);
                }
                for (String cid : categoryIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", cid);
                    jdbc.update("DELETE FROM platform_categories WHERE id = ?", cid);
                }
                for (String rid : reasonIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", rid);
                    jdbc.update("DELETE FROM localized_content WHERE entity_id = UNHEX(REPLACE(?, '-', ''))", rid);
                    jdbc.update("DELETE FROM platform_reasons WHERE id = UNHEX(REPLACE(?, '-', ''))", rid);
                }
                for (String eid : equipmentIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", eid);
                    jdbc.update("DELETE FROM localized_content WHERE entity_id = UNHEX(REPLACE(?, '-', ''))", eid);
                    jdbc.update("DELETE FROM platform_equipment WHERE id = UNHEX(REPLACE(?, '-', ''))", eid);
                }
                for (String did : dropdownIds) {
                    jdbc.update("DELETE FROM content_translation WHERE entity_id = ?", did);
                    jdbc.update("DELETE FROM localized_content WHERE entity_id = UNHEX(REPLACE(?, '-', ''))", did);
                    jdbc.update("DELETE FROM platform_dropdown_values WHERE dropdown_id = UNHEX(REPLACE(?, '-', ''))", did);
                    jdbc.update("DELETE FROM platform_dropdowns WHERE id = UNHEX(REPLACE(?, '-', ''))", did);
                }
                for (String gid : guideImageIds) {
                    jdbc.update("DELETE FROM platform_guide_images WHERE id = ?", gid);
                }
            } finally {
                jdbc.execute("SET FOREIGN_KEY_CHECKS=1");
            }
        } catch (RuntimeException ignored) {
        }
    }
}
