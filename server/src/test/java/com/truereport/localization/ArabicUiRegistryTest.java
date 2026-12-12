package com.truereport.localization;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.uimessages.PlatformUiMessageCatalog;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class ArabicUiRegistryTest {
    @Test
    void everyApplicationAdvertisesItsShippedArabicCatalogWithRtlDirection() {
        var catalog = new PlatformUiMessageCatalog(new ObjectMapper(), "src/main/resources/i18n");
        for (String client : new String[]{"platform_admin", "workshop_admin", "technician"}) {
            var arabic = catalog.languagesForClient(client).stream()
                    .filter(language -> "ar".equals(language.code())).findFirst().orElseThrow();
            assertEquals("rtl", arabic.direction());
            assertFalse(catalog.namespace(client, "ar").values().isEmpty());
        }
    }
}
