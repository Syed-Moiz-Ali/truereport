package com.truereport.reports;

import com.truereport.localization.LanguageRepository;
import com.truereport.localization.api.LanguageDtos.LanguageDto;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/**
 * The public report switch follows the live language registry
 * ({@code GET /api/v1/i18n/languages}), not a hardcoded bundle list.
 */
class ReportLanguageCatalogTest {

    private static ReportLanguageCatalog catalogFor(LanguageDto... languages) {
        LanguageRepository repository = mock(LanguageRepository.class);
        when(repository.findLive()).thenReturn(List.of(languages));
        return new ReportLanguageCatalog(repository);
    }

    private static LanguageDto language(String code, String nativeName, String direction, int order) {
        return new LanguageDto(code, nativeName, direction, true, order == 0, order, "LIVE");
    }

    @Test
    void offersEveryLiveRegistryLanguageInOrder() {
        ReportLanguageCatalog catalog = catalogFor(
                language("en", "English", "ltr", 0),
                language("es", "Español", "ltr", 1),
                language("fr", "Français", "ltr", 2),
                language("de", "Deutsch", "ltr", 3),
                language("ar", "العربية", "rtl", 4));

        assertEquals(List.of("en", "es", "fr", "de", "ar"),
                catalog.options().stream()
                        .map(ReportLanguageCatalog.ReportLanguage::code)
                        .toList());
        assertEquals(List.of("English", "Español", "Français", "Deutsch", "العربية"),
                catalog.options().stream()
                        .map(ReportLanguageCatalog.ReportLanguage::nativeName)
                        .toList());
    }

    @Test
    void resolvesAnyLiveCodeRegardlessOfReportBundleCoverage() {
        ReportLanguageCatalog catalog = catalogFor(
                language("en", "English", "ltr", 0),
                language("fr", "Français", "ltr", 1),
                language("de", "Deutsch", "ltr", 2));

        assertEquals("en", catalog.resolve("EN"));
        assertEquals("fr", catalog.resolve(" fr "));
        assertEquals("de", catalog.resolve("de"));
        assertNull(catalog.resolve("xx"));
        assertNull(catalog.resolve(null));
    }

    @Test
    void arabicCarriesRtlDirectionFromTheRegistry() {
        ReportLanguageCatalog catalog = catalogFor(
                language("en", "English", "ltr", 0),
                language("ar", "العربية", "rtl", 1));

        assertEquals("en", catalog.defaultLanguage());
        ReportLanguageCatalog.ReportLanguage arabic = catalog.find("ar");
        assertNotNull(arabic);
        assertEquals("rtl", arabic.direction());
        assertEquals("العربية", arabic.nativeName());
        assertEquals("AR", arabic.label());
    }
}
