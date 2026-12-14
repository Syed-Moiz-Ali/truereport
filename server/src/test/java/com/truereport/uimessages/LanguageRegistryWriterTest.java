package com.truereport.uimessages;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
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
 * FULLTEST F2 (uimessages): LanguageRegistryWriter register/update/unregister
 * against a temp registry root — blank-code and read-only-root guards,
 * case-insensitive in-place update, missing-file bootstrap, missing
 * defaultLanguage repair, non-map row filtering, and IO-failure containment.
 */
class LanguageRegistryWriterTest {

    @TempDir
    private Path root;

    private final ObjectMapper mapper = new ObjectMapper();

    private LanguageRegistryWriter writerFor(PlatformUiMessageCatalog catalog) {
        return new LanguageRegistryWriter(catalog, mapper);
    }

    private PlatformUiMessageCatalog catalogAt(Path writableRoot) {
        PlatformUiMessageCatalog catalog = Mockito.mock(PlatformUiMessageCatalog.class);
        Mockito.when(catalog.writableRoot()).thenReturn(writableRoot);
        return catalog;
    }

    private Map<String, Object> readRegistry() throws Exception {
        return mapper.readValue(root.resolve("languages.json").toFile(),
                new TypeReference<Map<String, Object>>() {
                });
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> languages(Map<String, Object> registry) {
        return (List<Map<String, Object>>) registry.get("languages");
    }

    @Test
    void registerBootstrapsMissingFile() throws Exception {
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);

        assertTrue(writer.register(" es ", " Spanish ", null, "RTL"));
        Map<String, Object> registry = readRegistry();
        assertEquals("en", registry.get("defaultLanguage"), "bootstrap adds the default language");
        List<Map<String, Object>> languages = languages(registry);
        assertEquals(1, languages.size());
        assertEquals("es", languages.get(0).get("code"), "code is trimmed");
        assertEquals("Spanish", languages.get(0).get("name"), "name is trimmed");
        assertEquals("es", languages.get(0).get("nativeName"), "blank nativeName falls back to code");
        assertEquals("rtl", languages.get(0).get("direction"));
        Mockito.verify(catalog, Mockito.times(1)).invalidate();
    }

    @Test
    void registerUpdatesExistingCaseInsensitively() throws Exception {
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);
        assertTrue(writer.register("es", "Spanish", "Español", "ltr"));
        assertTrue(writer.register("ES", "Castilian", "Español", null));

        List<Map<String, Object>> languages = languages(readRegistry());
        assertEquals(1, languages.size(), "same code must not duplicate");
        assertEquals("Castilian", languages.get(0).get("name"));
        assertEquals("ltr", languages.get(0).get("direction"), "non-rtl direction normalizes to ltr");
    }

    @Test
    void registerRejectsBlankCodeAndReadOnlyRoot() {
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);
        assertFalse(writer.register(null, "X", "X", "ltr"));
        assertFalse(writer.register("  ", "X", "X", "ltr"));
        assertFalse(writer.unregister(null));
        assertFalse(writer.unregister(" "));

        PlatformUiMessageCatalog readOnly = Mockito.mock(PlatformUiMessageCatalog.class);
        Mockito.when(readOnly.writableRoot()).thenReturn(null);
        LanguageRegistryWriter blocked = writerFor(readOnly);
        assertFalse(blocked.register("fr", "French", "Français", "ltr"));
        assertFalse(blocked.unregister("fr"));
        Mockito.verify(readOnly, Mockito.never()).invalidate();
    }

    @Test
    void unregisterRemovesOnlyTheNamedLanguage() throws Exception {
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);
        assertTrue(writer.register("es", "Spanish", "Español", "ltr"));
        assertTrue(writer.register("fr", "French", "Français", "ltr"));

        assertTrue(writer.unregister(" ES "));
        List<Map<String, Object>> languages = languages(readRegistry());
        assertEquals(1, languages.size());
        assertEquals("fr", languages.get(0).get("code"));

        assertTrue(writer.unregister("de"), "removing an absent language still succeeds");
        assertEquals(1, languages(readRegistry()).size());
    }

    @Test
    void readRepairsMissingDefaultAndDropsNonMapRows() throws Exception {
        Files.writeString(root.resolve("languages.json"),
                "{\"languages\":[\"junk\",{\"code\":\"es\",\"name\":\"Spanish\"}]}");
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);

        assertTrue(writer.register("fr", "French", "Français", "ltr"));
        Map<String, Object> registry = readRegistry();
        assertEquals("en", registry.get("defaultLanguage"));
        List<Map<String, Object>> languages = languages(registry);
        assertEquals(2, languages.size(), "junk rows are filtered, real rows kept");
        assertEquals("es", languages.get(0).get("code"));
        assertEquals("fr", languages.get(1).get("code"));
    }

    @Test
    void ioFailureIsContainedAndReportsFalse() throws Exception {
        // A directory where the registry file should be makes the read fail.
        Files.createDirectories(root.resolve("languages.json"));
        PlatformUiMessageCatalog catalog = catalogAt(root);
        LanguageRegistryWriter writer = writerFor(catalog);

        assertFalse(writer.register("es", "Spanish", "Español", "ltr"));
        Mockito.verify(catalog, Mockito.never()).invalidate();
    }
}
