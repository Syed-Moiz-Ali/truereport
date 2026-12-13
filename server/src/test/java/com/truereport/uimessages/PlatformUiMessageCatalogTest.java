package com.truereport.uimessages;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (uimessages): PlatformUiMessageCatalog against a temp-dir
 * catalog — registry parsing guards (duplicates, missing codes/languages,
 * default-language resolution, direction normalization), startup
 * validation, namespace reads/caching, coverage comparison incl.
 * placeholder mismatches, path validation/traversal, flat-file shape
 * guards, legacy-root resolution and content versioning.
 */
class PlatformUiMessageCatalogTest {

    @TempDir
    private Path root;

    private final ObjectMapper mapper = new ObjectMapper();

    @BeforeEach
    void seedEnglishCatalogs() throws Exception {
        write("languages.json", """
                {"defaultLanguage":"en","languages":[
                  {"code":"en","name":"English","nativeName":"English","direction":"ltr"},
                  {"code":"es","name":"Spanish","nativeName":"Español","direction":"ltr"},
                  {"code":"ar","name":"Arabic","nativeName":"العربية","direction":"rtl"}
                ]}
                """);
        write("common/en.json", "{\"save\":\"Save\",\"items\":\"{count} items\"}");
        write("common/es.json", "{\"save\":\"Guardar\"}");
        write("common/ar.json", "{\"save\":\"حفظ\",\"items\":\"{count} عناصر\"}");
        for (String client : PlatformUiMessageCatalog.CLIENTS) {
            write(client + "/en.json", "{\"title\":\"Title\"}");
        }
        write("technician/es.json", "{\"title\":\"Título\"}");
    }

    private void write(String relative, String content) throws Exception {
        Path file = root.resolve(relative);
        Files.createDirectories(file.getParent());
        Files.writeString(file, content);
    }

    private PlatformUiMessageCatalog catalog() {
        return new PlatformUiMessageCatalog(mapper, root.toString());
    }

    @Test
    void registryParsingAndLookup() {
        PlatformUiMessageCatalog catalog = catalog();
        var registry = catalog.registry();
        assertEquals("en", registry.defaultLanguage());
        assertEquals(3, registry.languages().size());
        assertEquals("rtl", registry.find("ar").direction());
        assertEquals("es", registry.find(" ES ").code());
        assertNull(registry.find("xx"));
        assertNull(registry.find(""));
        assertNull(registry.find(null));
        assertEquals(catalog.registry(), registry, "registry is cached between reads");
        catalog.invalidate();
        assertEquals("en", catalog.registry().defaultLanguage());
    }

    @Test
    void registryGuardsRejectMalformedFiles() throws Exception {
        assertRegistryRejected("[]", "must be a JSON object");
        assertRegistryRejected("{\"defaultLanguage\":\"en\"}", "must declare languages");
        assertRegistryRejected("{\"languages\":[]}", "has no languages");
        assertRegistryRejected("""
                {"languages":[{"code":"en"},{"name":"No code"}]}
                """, "missing code");
        assertRegistryRejected("""
                {"languages":[{"code":"en"},{"code":"EN"}]}
                """, "Duplicate");
        assertRegistryRejected("{broken", "Cannot read");
    }

    private void assertRegistryRejected(String content, String fragment) throws Exception {
        write("languages.json", content);
        PlatformUiMessageCatalog catalog = catalog();
        IllegalStateException error = assertThrows(IllegalStateException.class, catalog::registry);
        assertTrue(error.getMessage().contains(fragment), error.getMessage());
    }

    @Test
    void defaultLanguageFallsBackToFirstRegistered() throws Exception {
        write("languages.json", """
                {"defaultLanguage":"de","languages":[
                  {"code":"fr","name":"French"},
                  {"code":"en","name":"English","direction":"sideways"}
                ]}
                """);
        PlatformUiMessageCatalog catalog = catalog();
        assertEquals("fr", catalog.registry().defaultLanguage(),
                "unregistered default falls back to the first language");
        assertEquals("ltr", catalog.registry().find("en").direction(),
                "unknown direction normalizes to ltr");
        assertEquals("French", catalog.registry().find("fr").nativeName(),
                "nativeName falls back to name");
    }

    @Test
    void startupValidationRequiresEnglishEverywhere() throws Exception {
        catalog().validateOnStartup(); // seeded fixture is complete

        write("languages.json", """
                {"defaultLanguage":"es","languages":[{"code":"es","name":"Spanish"}]}
                """);
        assertThrows(IllegalStateException.class, () -> catalog().validateOnStartup(),
                "no English registered");

        write("languages.json", """
                {"defaultLanguage":"en","languages":[{"code":"en","name":"English"}]}
                """);
        Files.delete(root.resolve("common/en.json"));
        assertThrows(IllegalStateException.class, () -> catalog().validateOnStartup(),
                "missing common/en.json");

        write("common/en.json", "{}");
        Files.delete(root.resolve("platform_admin/en.json"));
        assertThrows(IllegalStateException.class, () -> catalog().validateOnStartup(),
                "missing client en catalog");
    }

    @Test
    void namespaceReadsSortingVersionsAndCache() throws Exception {
        PlatformUiMessageCatalog catalog = catalog();
        var commonEs = catalog.namespace("common", "es");
        assertEquals(Map.of("save", "Guardar"), commonEs.values());
        assertEquals(List.of("save"), List.copyOf(commonEs.values().keySet()));

        var missing = catalog.namespace("common", "fr");
        assertTrue(missing.values().isEmpty());
        assertEquals(1, missing.version());

        var sorted = catalog.namespace("common", "en");
        assertEquals(List.of("items", "save"), List.copyOf(sorted.values().keySet()),
                "values are key-sorted");
        assertTrue(sorted.version() > 1);
        assertEquals(sorted.version(), catalog.namespace("common", "en").version(), "cached");

        write("common/en.json", "{\"save\":\"Save now\",\"items\":\"{count} items\"}");
        catalog.invalidate();
        assertNotEqualsVersion(sorted.version(), catalog.namespace("common", "en").version());
        assertEquals("Save now", catalog.namespace("common", "en").values().get("save"));
    }

    private void assertNotEqualsVersion(int a, int b) {
        assertFalse(a == b, "content change changes the version");
    }

    @Test
    void clientAndCatalogQueries() {
        PlatformUiMessageCatalog catalog = catalog();
        assertTrue(catalog.clientSupported("technician"));
        assertFalse(catalog.clientSupported("bogus"));
        assertFalse(catalog.clientSupported(null));

        assertThrows(IllegalArgumentException.class, () -> catalog.languagesForClient("bogus"));
        assertThrows(IllegalArgumentException.class, () -> catalog.client("bogus", "en"));
        assertEquals(List.of("common", "technician"),
                PlatformUiMessageCatalog.namespacesForClient("technician"));

        assertTrue(catalog.hasLanguageCatalog("common", "ES"), "language code normalized");
        assertFalse(catalog.hasLanguageCatalog("common", "fr"));
        assertFalse(catalog.hasLanguageCatalog(null, "en"));
        assertFalse(catalog.hasLanguageCatalog("common", null));
        assertFalse(catalog.hasLanguageCatalog("", "en"));
        assertFalse(catalog.hasLanguageCatalog("common", " "));

        var languages = catalog.languagesForClient("technician");
        assertEquals(List.of("en", "es"), languages.stream().map(l -> l.code()).toList(),
                "only shipped catalog files are offered");

        var manifest = catalog.manifest();
        assertEquals("en", manifest.defaultLanguage());
        assertTrue(manifest.languages().stream()
                .allMatch(l -> l.file().startsWith("platform_admin/")));
        assertEquals("en", manifest.find("EN").code());
        assertNull(manifest.find("xx"));
    }

    @Test
    void coverageCountsMissingChangedAndPlaceholderMismatches() throws Exception {
        write("common/en.json", "{\"save\":\"Save\",\"items\":\"{count} items\",\"only\":\"Only\"}");
        write("common/es.json", "{\"save\":\"Guardar\",\"items\":\"{n} elementos\"}");
        write("technician/en.json", "{\"title\":\"Title\"}");
        write("technician/es.json", "{\"title\":\"Title\"}");

        var coverage = catalog().coverage("technician/es.json");
        // source = common/en + technician/en (4 keys); es misses "only", changes save+items.
        assertEquals(4, coverage.total());
        assertEquals(1, coverage.missing());
        assertEquals(2, coverage.changed());
        assertEquals(1, coverage.placeholderMismatch(),
                "items placeholder {count} vs {n} mismatches");

        var english = catalog().coverage("technician/en.json");
        assertEquals(0, english.missing());
        assertEquals(0, english.changed());

        assertThrows(IllegalArgumentException.class, () -> catalog().coverage("justafile"));
        assertThrows(IllegalArgumentException.class, () -> catalog().coverage("../escape.json"));
        assertThrows(IllegalArgumentException.class, () -> catalog().coverage("a/b/c.json"));
    }

    @Test
    void flatFileShapeGuardsAndReadBytes() throws Exception {
        write("common/en.json", "[1,2,3]");
        assertThrows(IllegalStateException.class, () -> catalog().namespace("common", "en"),
                "non-object catalog rejected");

        write("common/en.json", "{\"save\":42}");
        assertThrows(IllegalStateException.class, () -> catalog().namespace("common", "en"),
                "non-string values rejected");

        write("common/en.json", "{\"\":\"blank key\"}");
        assertThrows(IllegalStateException.class, () -> catalog().namespace("common", "en"),
                "blank keys rejected");

        write("common/en.json", "{\"save\":\"Save\"}");
        PlatformUiMessageCatalog catalog = catalog();
        assertTrue(new String(catalog.readBytes("common/en.json")).contains("Save"));
        assertThrows(IllegalStateException.class, () -> catalog.readBytes("common/zz.json"));
    }

    @Test
    void relativePathValidationRejectsTraversalAndAbsolutes() {
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath(null));
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath(" "));
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath("/absolute.json"));
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath("C:\\windows\\x.json"));
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath("common/../common/en.json"));
        assertThrows(IllegalArgumentException.class, () -> PlatformUiMessageCatalog.validateRelativePath("..\\escape.json"));
        assertEquals("common/en.json", PlatformUiMessageCatalog.validateRelativePath(" common\\en.json "));
        assertEquals("common/en.json", PlatformUiMessageCatalog.validateRelativePath("./common/en.json"));
    }

    @Test
    void legacyDirectoryResolvesToParentRootAndWritableRoot() throws Exception {
        Path legacy = root.resolve("platform_admin");
        PlatformUiMessageCatalog catalog = new PlatformUiMessageCatalog(mapper, legacy.toString());
        assertEquals(root.toAbsolutePath().normalize(), catalog.writableRoot());
        assertEquals("en", catalog.registry().defaultLanguage());

        Path nowhere = root.resolve("does-not-exist").resolve("deep");
        PlatformUiMessageCatalog classpathOnly = new PlatformUiMessageCatalog(mapper, nowhere.toString());
        assertNull(classpathOnly.writableRoot(),
                "non-filesystem root is read-only (classpath mode)");

        PlatformUiMessageCatalog blank = new PlatformUiMessageCatalog(mapper, "");
        assertNull(blank.writableRoot());
    }

    @Test
    void versionIsStablePositiveAndContentSensitive() {
        Map<String, String> a = Map.of("a", "1", "b", "2");
        assertEquals(1, PlatformUiMessageCatalog.version(null));
        assertEquals(1, PlatformUiMessageCatalog.version(Map.of()));
        int v = PlatformUiMessageCatalog.version(a);
        assertTrue(v > 0);
        assertEquals(v, PlatformUiMessageCatalog.version(Map.of("a", "1", "b", "2")));
        assertFalse(v == PlatformUiMessageCatalog.version(Map.of("a", "1", "b", "3")));
    }
}
