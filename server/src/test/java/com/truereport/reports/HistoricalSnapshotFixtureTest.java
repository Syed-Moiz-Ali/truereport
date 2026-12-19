package com.truereport.reports;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.storage.ObjectStorage;
import com.truereport.tenancy.BrandProfile;
import com.truereport.tenancy.BrandResolver;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.thymeleaf.spring6.SpringTemplateEngine;
import org.thymeleaf.templateresolver.FileTemplateResolver;

import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * R5-01 snapshot fixture pack: the stored report snapshot of a pre-stage
 * (pre-TPL6-01) publication still parses through the current code and serves
 * the same rendered content byte for byte.
 *
 * <p>The fixture lives in {@code src/test/resources/snapshots} and is never
 * rewritten by the read paths - the test re-reads it from disk for every
 * assertion so a rewrite would fail the comparison.</p>
 */
class HistoricalSnapshotFixtureTest {

    private static final ObjectMapper JSON = new ObjectMapper();

    static String fixture(String name) {
        try (InputStream in = HistoricalSnapshotFixtureTest.class
                .getResourceAsStream("/snapshots/" + name)) {
            assertNotNull(in, "missing fixture " + name);
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        } catch (IOException exception) {
            throw new IllegalStateException("Cannot read fixture " + name, exception);
        }
    }

    private static ReportVersion version(String snapshotJson) {
        return new ReportVersion(
                UUID.randomUUID(),
                UUID.randomUUID(),
                1,
                "R5-HIST-001",
                new byte[]{1, 2, 3},
                snapshotJson,
                new byte[]{4, 5, 6},
                LocalDateTime.of(2025, 11, 4, 8, 15));
    }

    @Test
    void preStageReportSnapshotParsesWithCompatibilityDefaults() {
        String json = fixture("report-snapshot-pre-stage.json");
        assertFalse(json.contains("\"stages\""), "fixture is a pre-stage snapshot");
        assertFalse(json.contains("\"summary\""), "fixture is a pre-summary snapshot");

        ReportSnapshot snapshot = ReportSnapshotSupport.parse(JSON, json);

        assertEquals(List.of(), snapshot.stages(),
                "a pre-stage snapshot parses to no stages (compatibility constructor)");
        assertEquals("R5-HIST-001", snapshot.reportNumber());
        assertEquals("en", snapshot.language());
        assertEquals(1, snapshot.categories().size());
        assertEquals(2, snapshot.categories().getFirst().items().size());
        assertNotNull(snapshot.summary(), "a pre-summary snapshot still serves a summary");
        assertEquals(1, snapshot.summary().findingsCount());
        assertEquals(1, snapshot.summary().safetyCriticalCount());
        assertEquals(1, snapshot.summary().passedCount());
        assertEquals(100.0, snapshot.summary().coveragePercent(), 0.001);
    }

    @Test
    void preStageReportSnapshotServesTheSamePrintContentEveryTime() throws Exception {
        String json = fixture("report-snapshot-pre-stage.json");
        ReportVersion version = version(json);

        Map<String, Object> page = new ReportViewMapper(JSON).printPage(version, List.of());
        assertEquals(List.of(), page.get("stages"), "no stage section for a pre-stage snapshot");
        assertEquals("R5-HIST-001", page.get("reportNumber"));

        String first = renderHtml(version);
        String second = renderHtml(version);
        assertEquals(first, second, "the same stored snapshot renders identical HTML");
        assertEquals(sha256(first), sha256(second), "content hash is stable");
        assertTrue(first.contains("R5-HIST-001"), "report number rendered");
        assertTrue(first.contains("Brake pads"), "category item rendered");
        assertTrue(first.contains("Historical Workshop"), "workshop rendered");

        assertEquals(json, fixture("report-snapshot-pre-stage.json"),
                "serving never rewrites the stored fixture");
    }

    private String renderHtml(ReportVersion version) throws Exception {
        String[] captured = new String[1];
        PdfRenderer renderer = html -> {
            captured[0] = html;
            return new byte[]{1};
        };
        ReportPdfService service = new ReportPdfService(engine(), new ReportViewMapper(JSON),
                new ReportFonts(), renderer, storage(), defaultBrands());
        service.render(version, List.of());
        return captured[0];
    }

    private SpringTemplateEngine engine() {
        FileTemplateResolver resolver = new FileTemplateResolver();
        resolver.setPrefix("src/main/resources/templates/");
        resolver.setSuffix(".html");
        resolver.setCharacterEncoding(StandardCharsets.UTF_8.name());
        resolver.setTemplateMode("HTML");
        SpringTemplateEngine engine = new SpringTemplateEngine();
        engine.setTemplateResolver(resolver);
        return engine;
    }

    private ObjectStorage storage() {
        return new ObjectStorage() {
            @Override
            public void put(String key, byte[] content, String contentType) {
            }

            @Override
            public byte[] get(String key) {
                return new byte[0];
            }

            @Override
            public URI presignedGet(String key, Duration ttl) {
                return URI.create("memory://" + key);
            }

            @Override
            public URI presignedPut(String key, Duration ttl, String contentType) {
                return URI.create("memory://" + key);
            }

            @Override
            public void delete(String key) {
            }
        };
    }

    private BrandResolver defaultBrands() {
        BrandResolver brands = Mockito.mock(BrandResolver.class);
        Mockito.when(brands.forWorkshop(Mockito.any(java.util.UUID.class)))
                .thenReturn(BrandProfile.platformDefault());
        return brands;
    }

    static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception exception) {
            throw new IllegalStateException(exception);
        }
    }
}
