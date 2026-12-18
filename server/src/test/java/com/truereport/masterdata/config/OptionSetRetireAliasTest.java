package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * QB-3 / D6: option-set value retire accepts the value ID (kept) or its
 * code (additive alias, case-insensitive within the set).
 */
class OptionSetRetireAliasTest {

    private static OptionSetDto set(String id) {
        return new OptionSetDto(id, "SET", "Set", "ACTIVE", 0,
                "CHECKLIST", null, false, 1, List.of(), Map.of(), "Set", "Set",
                PlatformMasterDtos.OptionSetCapabilities.readOnly("CHECKLIST", false), null);
    }

    private static OptionValueDto value(String id, String code) {
        return new OptionValueDto(id, code, "Label", "ACTIVE", 0, null,
                Map.of(), "Label", "Label", "option.set." + code.toLowerCase());
    }

    private PlatformOptionSetService service(OptionSetRepository repository) {
        FieldAuditService audit = mock(FieldAuditService.class);
        return new PlatformOptionSetService(repository, audit,
                mock(TranslationGate.class), mock(DynamicContentTranslations.class),
                mock(ContentLocalizer.class),
                mock(com.truereport.shared.i18n.RequestLanguageContext.class),
                mock(com.truereport.shared.i18n.ContentAuthoring.class));
    }

    private CurrentUser caller() {
        return new CurrentUser(UUID.randomUUID(), "owner@test", "PLATFORM_ADMIN", null, null);
    }

    @Test
    void retireByCodeAliasResolvesWithinSet() {
        OptionSetRepository repository = mock(OptionSetRepository.class);
        OptionSetDto set = set("set-1");
        OptionValueDto stored = value("value-id-1", "QA-V-001");
        when(repository.findById("set-1")).thenReturn(Optional.of(set));
        when(repository.findValue("QA-V-001")).thenReturn(Optional.empty());
        when(repository.findValueByCode("set-1", "QA-V-001")).thenReturn(Optional.of(stored));
        when(repository.valueInUse("value-id-1")).thenReturn(false);
        when(repository.findValue("value-id-1")).thenReturn(Optional.of(stored));

        OptionValueDto result = service(repository)
                .retireValue(caller(), "set-1", "qa-v-001", null, null);

        assertEquals("value-id-1", result.id());
        verify(repository).retireValue("value-id-1");
    }

    @Test
    void retireByIdStillWorks() {
        OptionSetRepository repository = mock(OptionSetRepository.class);
        OptionSetDto set = set("set-1");
        OptionValueDto stored = value("value-id-1", "QA-V-001");
        when(repository.findById("set-1")).thenReturn(Optional.of(set));
        when(repository.findValue("value-id-1")).thenReturn(Optional.of(stored));
        when(repository.valueInUse("value-id-1")).thenReturn(false);

        OptionValueDto result = service(repository)
                .retireValue(caller(), "set-1", "value-id-1", null, null);

        assertEquals("value-id-1", result.id());
        verify(repository).retireValue("value-id-1");
    }

    @Test
    void unknownIdentifierIsNotFound() {
        OptionSetRepository repository = mock(OptionSetRepository.class);
        when(repository.findById("set-1")).thenReturn(Optional.of(set("set-1")));
        when(repository.findValue("NOPE")).thenReturn(Optional.empty());
        when(repository.findValueByCode(eq("set-1"), any())).thenReturn(Optional.empty());

        assertThrows(ApiException.class, () -> service(repository)
                .retireValue(caller(), "set-1", "NOPE", null, null));
    }
}
