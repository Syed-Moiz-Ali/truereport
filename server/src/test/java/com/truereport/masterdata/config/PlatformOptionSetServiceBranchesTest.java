package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueUpdateRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.dao.DuplicateKeyException;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * FULLTEST F2 (masterdata/config): PlatformOptionSetService branches the
 * HTTP suite misses — backend-defined create/retire refusals, update
 * not-found/RETIRED/invalid-status, activation translation gate, legacy
 * name fallbacks, codes-locked guards on add/update/retire-value,
 * duplicate value codes, label-key resolution, code-alias value
 * retirement with in-use replacement, and reorder no-ops. Repository and
 * collaborators are doubles; DTO mapping belongs to ContentLocalizer.
 */
class PlatformOptionSetServiceBranchesTest {

    private OptionSetRepository repository;
    private FieldAuditService audit;
    private TranslationGate translationGate;
    private DynamicContentTranslations translations;
    private ContentLocalizer localizer;
    private RequestLanguageContext languageContext;
    private ContentAuthoring authoring;
    private CurrentUser actor;
    private HttpServletRequest http;
    private PlatformOptionSetService service;

    private static OptionSetDto setDto(boolean codeLocked, String status) {
        return new OptionSetDto("set-1", "SEVERITY", "Severity", status, 1, "CHECKLIST", "severity",
                codeLocked, 2, List.of(), Map.of(), "Severity", null,
                PlatformMasterDtos.OptionSetCapabilities.readOnly("CHECKLIST", codeLocked), null);
    }

    private static OptionValueDto valueDto(String id, String code, String status, String labelKey) {
        return new OptionValueDto(id, code, "Label-" + code, status, 0, null,
                Map.of(), "Label-" + code, null, labelKey);
    }

    @BeforeEach
    void setUp() {
        repository = Mockito.mock(OptionSetRepository.class);
        audit = Mockito.mock(FieldAuditService.class);
        translationGate = Mockito.mock(TranslationGate.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        localizer = Mockito.mock(ContentLocalizer.class);
        languageContext = Mockito.mock(RequestLanguageContext.class);
        authoring = Mockito.mock(ContentAuthoring.class);
        actor = new CurrentUser(UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languageContext.activeLanguage()).thenReturn("en");
        Mockito.when(translations.source(any(), anyString(), any())).thenAnswer(invocation -> {
            Map<String, Map<String, String>> provided = invocation.getArgument(0);
            String field = invocation.getArgument(1);
            if (provided == null) {
                return null;
            }
            return provided.getOrDefault(field, Map.of()).get("en");
        });
        Mockito.when(localizer.optionSet(any(), anyString())).thenAnswer(invocation -> invocation.getArgument(0));
        service = new PlatformOptionSetService(repository, audit, translationGate, translations,
                localizer, languageContext, authoring);
    }

    private static OptionSetRequest setRequest(String name, String nameEn, String status, Integer sortOrder) {
        return new OptionSetRequest(null, name, sortOrder, null, nameEn, null, status, null, null, null);
    }

    private static OptionSetRequest kindRequest(String kind) {
        return new OptionSetRequest(null, "X", 1, null, null, null, null, kind, null, null);
    }

    // -------------------------------------------------------------- update

    @Test
    void updateUnknownSetIsNotFound() {
        Mockito.when(repository.findById("ghost")).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class,
                () -> service.update(actor, "ghost", setRequest("X", null, "ACTIVE", 1), http));
        assertEquals(404, error.status().value());
    }

    @Test
    void updateToRetiredRequiresTheRetireEndpoint() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "DRAFT")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.update(actor, "set-1", setRequest("X", null, "retired", 1), http));
        assertEquals("OPTION_SET_RETIRE_REQUIRED", error.code());
        Mockito.verify(repository, Mockito.never()).update(anyString(), any(), any(), any(), any(),
                any());
    }

    @Test
    void updateWithInvalidStatusIsRejected() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "DRAFT")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.update(actor, "set-1", setRequest("X", null, "BOGUS", 1), http));
        assertEquals("INVALID_STATUS", error.code());
    }

    @Test
    void updateActivatingRequiresApprovedOverlays() {
        OptionSetDto existing = setDto(false, "DRAFT");
        OptionSetDto updated = setDto(false, "ACTIVE");
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(existing), Optional.of(updated));

        var result = service.update(actor, "set-1", setRequest("  Severity  ", null, "active", 3), http);
        assertEquals("ACTIVE", result.status());
        Mockito.verify(translationGate).requireOverlaysApproved("OPTION_SET", "set-1");
        Mockito.verify(repository).update(eq("set-1"), eq("Severity"), any(), eq(3), eq("ACTIVE"),
                isNull());
        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, String>> published = ArgumentCaptor.forClass(Map.class);
        Mockito.verify(authoring).publish(eq("OPTION_SET"), eq("set-1"), published.capture());
        assertEquals("Severity", published.getValue().get("name"));
        Mockito.verify(audit).record(eq(actor), eq("OPTION_SET_UPDATED"), eq("OPTION_SET"), eq("set-1"),
                eq(existing), eq(updated), isNull(), eq(http));
    }

    @Test
    void updateAlreadyActiveAndBlankStatusSkipTheGate() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(setDto(false, "ACTIVE")));
        service.update(actor, "set-1", setRequest("Severity", null, "ACTIVE", 1), http);
        service.update(actor, "set-1", setRequest("Severity", null, null, 1), http);
        Mockito.verify(translationGate, Mockito.never()).requireOverlaysApproved(anyString(), anyString());
        Mockito.verify(repository, Mockito.times(2)).update(eq("set-1"), any(), any(), eq(1), any(),
                any());
    }

    @Test
    void updateFallsBackToLegacyEnglishName() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "DRAFT")));
        service.update(actor, "set-1", setRequest(null, "Legacy Name", "DRAFT", 2), http);
        Mockito.verify(repository).update(eq("set-1"), eq("Legacy Name"), any(), eq(2), eq("DRAFT"),
                isNull());
    }

    @Test
    void updateUsesTranslatedSourceNameWhenPresent() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "DRAFT")));
        var request = new OptionSetRequest(null, "Ignored", 1,
                Map.of("name", Map.of("en", "Translated Name")), "Legacy", null, "DRAFT", null,
                null, null);
        service.update(actor, "set-1", request, http);
        Mockito.verify(repository).update(eq("set-1"), eq("Translated Name"), any(), eq(1),
                eq("DRAFT"), isNull());
    }

    // -------------------------------------------------------- create/retire

    @Test
    void createRejectsBackendDefinedKinds() {
        for (String kind : List.of("STATUS", "ENUM")) {
            ApiException error = assertThrows(ApiException.class,
                    () -> service.create(actor, kindRequest(kind), http));
            assertEquals("OPTION_SET_BACKEND_DEFINED", error.code());
            assertEquals(kind, error.properties().get("kind"));
        }
    }

    @Test
    void retireUnknownSetIsNotFoundAndKnownBusinessSetRetires() {
        Mockito.when(repository.findById("ghost")).thenReturn(Optional.empty());
        assertThrows(ApiException.class, () -> service.retire(actor, "ghost", http));

        OptionSetDto existing = setDto(false, "ACTIVE");
        OptionSetDto retired = setDto(false, "RETIRED");
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(existing), Optional.of(retired));
        var result = service.retire(actor, "set-1", http);
        assertEquals("RETIRED", result.status());
        Mockito.verify(repository).retire("set-1");
        Mockito.verify(audit).record(eq(actor), eq("OPTION_SET_RETIRED"), eq("OPTION_SET"),
                eq("set-1"), eq(existing), eq(retired), isNull(), eq(http));
    }

    // -------------------------------------------------------- generated codes

    private static OptionSetRequest copyRequest(String sourceId) {
        return new OptionSetRequest(null, "Copied", 0, null, null, null, "DRAFT", "BUSINESS",
                null, sourceId);
    }

    @Test
    void createWithoutCodeGeneratesDistinctCodes() {
        Mockito.when(repository.insert(anyString(), anyString(), any(), anyInt(), anyString(),
                        anyString(), any(), isNull()))
                .thenAnswer(invocation -> setDto(false, "ACTIVE"));

        service.create(actor, setRequest("Paint", null, null, 0), http);
        service.create(actor, setRequest("Paint", null, null, 0), http);

        ArgumentCaptor<String> codes = ArgumentCaptor.forClass(String.class);
        Mockito.verify(repository, Mockito.times(2)).insert(codes.capture(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), isNull());
        assertNotEquals(codes.getAllValues().get(0), codes.getAllValues().get(1),
                "same business name never yields the same technical code");
        for (String code : codes.getAllValues()) {
            assertTrue(code.matches("SET-PAINT-[0-9A-F]{12}"), code);
        }
    }

    @Test
    void generatedCodeRetriesOnAConcurrentDuplicateKey() {
        Mockito.when(repository.insert(anyString(), anyString(), any(), anyInt(), anyString(),
                        anyString(), any(), isNull()))
                .thenThrow(new DuplicateKeyException("uq_platform_option_set_code"))
                .thenAnswer(invocation -> setDto(false, "ACTIVE"));

        service.create(actor, setRequest("Paint", null, null, 0), http);

        ArgumentCaptor<String> codes = ArgumentCaptor.forClass(String.class);
        Mockito.verify(repository, Mockito.times(2)).insert(codes.capture(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), isNull());
        assertNotEquals(codes.getAllValues().get(0), codes.getAllValues().get(1),
                "the retry uses a fresh candidate");
    }

    @Test
    void copyOfMintsTheNextFreeCopyCodeServerSide() {
        OptionSetDto source = setDto(false, "ACTIVE");
        OptionSetDto taken = setDto(false, "ACTIVE");
        OptionSetDto created = setDto(false, "DRAFT");
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(source));
        Mockito.when(repository.findByCode("SEVERITY_COPY")).thenReturn(Optional.of(taken));
        Mockito.when(repository.insert(eq("SEVERITY_COPY2"), anyString(), any(), anyInt(),
                anyString(), anyString(), any(), isNull())).thenReturn(created);

        var result = service.create(actor, copyRequest("set-1"), http);

        assertEquals("set-1", result.id());
        Mockito.verify(repository).insert(eq("SEVERITY_COPY2"), anyString(), any(), anyInt(),
                anyString(), anyString(), any(), isNull());
    }

    @Test
    void copyOfAnUnknownSetIsNotFound() {
        Mockito.when(repository.findById("ghost")).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(actor, copyRequest("ghost"), http));
        assertEquals(404, error.status().value());
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), any());
    }

    @Test
    void renameNeverRegeneratesTheCode() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        service.update(actor, "set-1", setRequest("Renamed", null, null, 1), http);
        Mockito.verify(repository).update(eq("set-1"), eq("Renamed"), any(), eq(1), isNull(),
                isNull());
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), any());
    }

    // ------------------------------------------------------------ addValue

    private OptionValueRequest valueRequest(String code, String labelKey) {
        return new OptionValueRequest(code, " Minor ", 1, null, null, "Minor", null, labelKey);
    }

    @Test
    void addValueIntoLockedSetIsRefused() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(true, "ACTIVE")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.addValue(actor, "set-1", valueRequest("MINOR", null), http));
        assertEquals("OPTION_SET_CODES_LOCKED", error.code());
    }

    @Test
    void addValueWithoutCodeGeneratesDistinctValueCodes() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.insertValue(eq("set-1"), anyString(), eq("Minor"), anyString(),
                        any(), eq(1), isNull(), eq("DRAFT")))
                .thenAnswer(invocation -> valueDto("v-new", invocation.getArgument(1), "DRAFT", null));
        Mockito.when(repository.findValue("v-new"))
                .thenReturn(Optional.of(valueDto("v-new", "VAL-MINOR-X", "DRAFT", null)));

        service.addValue(actor, "set-1", valueRequest(null, null), http);
        service.addValue(actor, "set-1", valueRequest("  ", null), http);

        ArgumentCaptor<String> codes = ArgumentCaptor.forClass(String.class);
        Mockito.verify(repository, Mockito.times(2)).insertValue(eq("set-1"), codes.capture(),
                eq("Minor"), anyString(), any(), eq(1), isNull(), eq("DRAFT"));
        assertNotEquals(codes.getAllValues().get(0), codes.getAllValues().get(1));
        for (String code : codes.getAllValues()) {
            assertTrue(code.startsWith("VAL-MINOR-"), code);
        }
    }

    @Test
    void addValueDuplicateCodeConflicts() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValueByCode("set-1", "MINOR"))
                .thenReturn(Optional.of(valueDto("v-old", "MINOR", "ACTIVE", null)));
        ApiException error = assertThrows(ApiException.class,
                () -> service.addValue(actor, "set-1", valueRequest("minor", null), http));
        assertEquals("OPTION_VALUE_EXISTS", error.code());
    }

    @Test
    void addValueWithInvalidExplicitLabelKeyIsValidation() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.addValue(actor, "set-1", valueRequest("MINOR", "Not A Key!"), http));
        assertEquals("LABEL_KEY_INVALID", error.code());
        Mockito.verify(repository, Mockito.never()).insertValue(anyString(), anyString(), anyString(),
                anyString(), any(), anyInt(), any(), anyString());
    }

    @Test
    void addValueHappyPathDraftsUntilLiveTranslationsProvided() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValueByCode("set-1", "MINOR")).thenReturn(Optional.empty());
        OptionValueDto created = valueDto("v-new", "MINOR", "DRAFT", "option.severity.minor");
        Mockito.when(repository.insertValue(eq("set-1"), eq("MINOR"), eq("Minor"), anyString(), any(),
                eq(1), isNull(), eq("DRAFT"))).thenReturn(created);
        Mockito.when(repository.findValue("v-new")).thenReturn(Optional.of(created));

        var result = service.addValue(actor, "set-1", valueRequest("minor", null), http);
        assertEquals("v-new", result.id());
        Mockito.verify(translationGate).requireNewContentAllowed("Option value");
        ArgumentCaptor<String> labelKey = ArgumentCaptor.forClass(String.class);
        Mockito.verify(repository).insertValue(eq("set-1"), eq("MINOR"), eq("Minor"), labelKey.capture(),
                any(), eq(1), isNull(), eq("DRAFT"));
        assertEquals("option.severity.minor", labelKey.getValue());
        Mockito.verify(authoring).publish(eq("OPTION_VALUE"), eq("v-new"), any());
        Mockito.verify(audit).record(eq(actor), eq("OPTION_VALUE_CREATED"), eq("OPTION_VALUE"),
                eq("v-new"), isNull(), eq(created), isNull(), eq(http));
    }

    @Test
    void addValueActivatesWhenLiveTranslationsProvidedAndKeepsExplicitKey() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValueByCode("set-1", "MINOR")).thenReturn(Optional.empty());
        Mockito.when(translationGate.translationProvidedForLive(any(), eq("label"))).thenReturn(true);
        OptionValueDto created = valueDto("v-new", "MINOR", "ACTIVE", "option.custom.minor");
        Mockito.when(repository.insertValue(anyString(), anyString(), anyString(), anyString(), any(),
                anyInt(), any(), eq("ACTIVE"))).thenReturn(created);
        Mockito.when(repository.findValue("v-new")).thenReturn(Optional.of(created));

        service.addValue(actor, "set-1", valueRequest("MINOR", " option.custom.minor "), http);
        Mockito.verify(repository).insertValue(eq("set-1"), eq("MINOR"), eq("Minor"),
                eq("option.custom.minor"), any(), eq(1), isNull(), eq("ACTIVE"));
    }

    // ---------------------------------------------------------- updateValue

    @Test
    void updateValueStatusChangeOnLockedSetIsRefusedButSameStatusAllowed() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(true, "ACTIVE")));
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(valueDto("v1", "MINOR", "ACTIVE", "k")));
        var changeStatus = new OptionValueUpdateRequest("Minor", 0, null, null, null, null, "DRAFT", null);
        ApiException error = assertThrows(ApiException.class,
                () -> service.updateValue(actor, "set-1", "v1", changeStatus, http));
        assertEquals("OPTION_SET_CODES_LOCKED", error.code());

        var sameStatus = new OptionValueUpdateRequest("Minor", 0, null, null, null, null, "active", null);
        service.updateValue(actor, "set-1", "v1", sameStatus, http);
        Mockito.verify(repository).updateValue(eq("v1"), any(), any(), any(), any(), any(), eq("ACTIVE"));
    }

    @Test
    void updateValueHappyPathGatesActivationAndKeepsExistingLabelKey() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        OptionValueDto existing = valueDto("v1", "MINOR", "DRAFT", "option.severity.minor");
        OptionValueDto updated = valueDto("v1", "MINOR", "ACTIVE", "option.severity.minor");
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(existing), Optional.of(updated));

        var request = new OptionValueUpdateRequest(" Renamed ", 2, null, null, null, null, "ACTIVE", " ");
        var result = service.updateValue(actor, "set-1", "v1", request, http);
        assertEquals("ACTIVE", result.status());
        Mockito.verify(translationGate).requireOverlaysApproved("OPTION_VALUE", "v1");
        Mockito.verify(repository).updateValue(eq("v1"), eq("Renamed"), eq("option.severity.minor"),
                any(), eq(2), isNull(), eq("ACTIVE"));
        Mockito.verify(audit).record(eq(actor), eq("OPTION_VALUE_UPDATED"), eq("OPTION_VALUE"),
                eq("v1"), eq(existing), eq(updated), isNull(), eq(http));
    }

    // ---------------------------------------------------------- retireValue

    @Test
    void retireValueOnLockedSetIsRefused() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(true, "ACTIVE")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.retireValue(actor, "set-1", "v1", null, http));
        assertEquals("OPTION_SET_CODES_LOCKED", error.code());
    }

    @Test
    void retireValueResolvesCodeAliasWithinSet() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValue("MINOR")).thenReturn(Optional.empty());
        OptionValueDto minor = valueDto("v-minor", "MINOR", "ACTIVE", null);
        Mockito.when(repository.findValueByCode("set-1", "MINOR")).thenReturn(Optional.of(minor));
        Mockito.when(repository.valueInUse("v-minor")).thenReturn(false);
        Mockito.when(repository.findValue("v-minor")).thenReturn(Optional.of(minor));

        var result = service.retireValue(actor, "set-1", " minor ", null, http);
        assertEquals("v-minor", result.id());
        Mockito.verify(repository).retireValue("v-minor");
        Mockito.verify(audit).record(eq(actor), eq("OPTION_VALUE_RETIRED"), eq("OPTION_VALUE"),
                eq("v-minor"), eq(minor), eq(minor), isNull(), eq(http));
    }

    @Test
    void retireValueUnknownIsNotFound() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValue("ghost")).thenReturn(Optional.empty());
        Mockito.when(repository.findValueByCode(eq("set-1"), anyString())).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class,
                () -> service.retireValue(actor, "set-1", "ghost", null, http));
        assertEquals(404, error.status().value());
    }

    @Test
    void retireValueInUseWithoutReplacementConflicts() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(valueDto("v1", "MINOR", "ACTIVE", null)));
        Mockito.when(repository.valueInUse("v1")).thenReturn(true);

        ApiException missing = assertThrows(ApiException.class,
                () -> service.retireValue(actor, "set-1", "v1", null, http));
        assertEquals("OPTION_IN_USE", missing.code());
        ApiException blank = assertThrows(ApiException.class,
                () -> service.retireValue(actor, "set-1", "v1", "  ", http));
        assertEquals("OPTION_IN_USE", blank.code());
        Mockito.verify(repository, Mockito.never()).retireValue(anyString());
    }

    @Test
    void retireValueWithUnknownReplacementIsUnprocessable() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(valueDto("v1", "MINOR", "ACTIVE", null)));
        Mockito.when(repository.valueInUse("v1")).thenReturn(true);
        Mockito.when(repository.findValueByCode("set-1", "NOPE")).thenReturn(Optional.empty());

        ApiException error = assertThrows(ApiException.class,
                () -> service.retireValue(actor, "set-1", "v1", "NOPE", http));
        assertEquals("OPTION_REPLACEMENT_NOT_FOUND", error.code());
        Mockito.verify(repository, Mockito.never()).replaceInUse(anyString(), anyString());
    }

    @Test
    void retireValueInUseReplacesThenRetires() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        OptionValueDto minor = valueDto("v1", "MINOR", "ACTIVE", null);
        OptionValueDto major = valueDto("v2", "MAJOR", "ACTIVE", null);
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(minor));
        Mockito.when(repository.valueInUse("v1")).thenReturn(true);
        Mockito.when(repository.findValueByCode("set-1", "MAJOR")).thenReturn(Optional.of(major));
        Mockito.when(repository.findValue("v1")).thenReturn(Optional.of(minor));

        service.retireValue(actor, "set-1", "v1", "MAJOR", http);
        Mockito.verify(repository).replaceInUse("v1", "v2");
        Mockito.verify(repository).retireValue("v1");
    }

    // --------------------------------------------------------------- reorder

    @Test
    void reorderValuesSkipsWriteForEmptyOrderAndRequiresSet() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(setDto(false, "ACTIVE")));
        Mockito.when(repository.values("set-1")).thenReturn(List.of(valueDto("v1", "MINOR", "ACTIVE", null)));

        assertEquals(1, service.reorderValues(actor, "set-1", List.of()).size());
        assertEquals(1, service.reorderValues(actor, "set-1", null).size());
        Mockito.verify(repository, Mockito.never()).reorderValues(anyString(), any());

        service.reorderValues(actor, "set-1", List.of("v2", "v1"));
        Mockito.verify(repository).reorderValues("set-1", List.of("v2", "v1"));

        Mockito.when(repository.findById("ghost")).thenReturn(Optional.empty());
        assertThrows(ApiException.class, () -> service.reorderValues(actor, "ghost", List.of("v1")));
    }
}
