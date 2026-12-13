package com.truereport.uimessages;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.i18n.ContentTranslationStore;
import com.truereport.shared.i18n.ContentTranslationStore.UiMessageRow;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.mockito.Mockito;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (uimessages): UiMessageTranslationWriter — reviewed()
 * guards (entity type, REVIEWED status, blank body, malformed/unknown
 * entity ids), single-key merge into existing catalog files, bulk
 * approval grouping by namespace with the entity-type filter, empty-row
 * no-op, read-only catalog roots, and IO-failure tolerance.
 */
class UiMessageTranslationWriterTest {

    @TempDir
    private Path root;

    private final ObjectMapper mapper = new ObjectMapper();
    private ContentTranslationStore translations;
    private UiMessageTranslationWriter writer;

    @BeforeEach
    void setUp() throws Exception {
        Files.createDirectories(root.resolve("common"));
        Files.writeString(root.resolve("languages.json"),
                "{\"defaultLanguage\":\"en\",\"languages\":[{\"code\":\"en\"},{\"code\":\"es\"}]}");
        Files.writeString(root.resolve("common/en.json"), "{\"save\":\"Save\"}");
        translations = Mockito.mock(ContentTranslationStore.class);
        writer = new UiMessageTranslationWriter(
                new PlatformUiMessageCatalog(mapper, root.toString()), translations, mapper);
    }

    private Map<String, String> readJson(String relative) throws Exception {
        return mapper.readValue(root.resolve(relative).toFile(),
                new TypeReference<Map<String, String>>() {
                });
    }

    private boolean exists(String relative) {
        return Files.isRegularFile(root.resolve(relative));
    }

    @Test
    void reviewedGuardsIgnoreEverythingButReviewedUiMessages() {
        writer.reviewed("CATEGORY", "common:save", "es", "REVIEWED", "Guardar");
        writer.reviewed("UI_MESSAGE", "common:save", "es", "PENDING_REVIEW", "Guardar");
        writer.reviewed("UI_MESSAGE", "common:save", "es", "REVIEWED", "  ");
        writer.reviewed("UI_MESSAGE", "common:save", "es", "REVIEWED", null);
        writer.reviewed("UI_MESSAGE", null, "es", "REVIEWED", "Guardar");
        writer.reviewed("UI_MESSAGE", "nocolon", "es", "REVIEWED", "Guardar");
        writer.reviewed("UI_MESSAGE", ":leading", "es", "REVIEWED", "Guardar");
        writer.reviewed("UI_MESSAGE", "common:", "es", "REVIEWED", "Guardar");
        writer.reviewed("UI_MESSAGE", "bogus_namespace:key", "es", "REVIEWED", "Guardar");
        assertFalse(exists("common/es.json"), "guarded inputs write nothing");
    }

    @Test
    void reviewedWritesAndMergesSingleKey() throws Exception {
        Files.writeString(root.resolve("common/es.json"), "{\"existing\":\"Valor\"}");
        writer.reviewed("UI_MESSAGE", "common:save", "es", "REVIEWED", "Guardar");
        Map<String, String> json = readJson("common/es.json");
        assertEquals("Guardar", json.get("save"));
        assertEquals("Valor", json.get("existing"), "existing keys preserved");

        writer.reviewed("UI_MESSAGE", "technician:title", "es", "REVIEWED", "Título");
        assertEquals("Título", readJson("technician/es.json").get("title"));
    }

    @Test
    void bulkApprovedGroupsByNamespaceAndHonoursTypeFilter() throws Exception {
        writer.bulkApproved("es", List.of("CATEGORY"));
        assertFalse(exists("common/es.json"), "unrelated bulk approvals are ignored");

        Mockito.when(translations.reviewedUiMessages("es")).thenReturn(List.of(
                new UiMessageRow("common:save", "Guardar"),
                new UiMessageRow("common:cancel", "Cancelar"),
                new UiMessageRow("technician:title", "Título"),
                new UiMessageRow("malformed", "Ignored"),
                new UiMessageRow("bogus:key", "Ignored too")));
        writer.bulkApproved("es", List.of("UI_MESSAGE", "CATEGORY"));
        assertEquals(Map.of("save", "Guardar", "cancel", "Cancelar"), readJson("common/es.json"));
        assertEquals("Título", readJson("technician/es.json").get("title"));

        // null entityTypes means unfiltered.
        Mockito.when(translations.reviewedUiMessages("fr")).thenReturn(List.of(
                new UiMessageRow("common:save", "Enregistrer")));
        writer.bulkApproved("fr", null);
        assertEquals("Enregistrer", readJson("common/fr.json").get("save"));
    }

    @Test
    void bulkApprovedWithNoRowsIsNoop() {
        Mockito.when(translations.reviewedUiMessages("de")).thenReturn(List.of());
        writer.bulkApproved("de", List.of("UI_MESSAGE"));
        assertFalse(exists("common/de.json"));
    }

    @Test
    void readOnlyCatalogRootSkipsSilently() {
        PlatformUiMessageCatalog readOnly =
                new PlatformUiMessageCatalog(mapper, root.resolve("nope").toString());
        UiMessageTranslationWriter quiet =
                new UiMessageTranslationWriter(readOnly, translations, mapper);
        // Must not throw, and must not create the directory tree.
        quiet.reviewed("UI_MESSAGE", "common:save", "es", "REVIEWED", "Guardar");
        quiet.reviewed("UI_MESSAGE", "common:cancel", "es", "REVIEWED", "Cancelar");
        assertFalse(Files.exists(root.resolve("nope")));
    }

    @Test
    void ioFailuresAreSwallowedWithWarning() throws Exception {
        // A directory where the catalog file belongs makes the read fail.
        Files.createDirectories(root.resolve("common/es.json"));
        writer.reviewed("UI_MESSAGE", "common:save", "es", "REVIEWED", "Guardar");
        assertTrue(Files.isDirectory(root.resolve("common/es.json")),
                "failed write leaves the filesystem untouched and does not throw");
    }
}
