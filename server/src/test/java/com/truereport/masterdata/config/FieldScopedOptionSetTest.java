package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetCapabilities;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetRequest;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * O3-02: field-specific option sets via {@code domain_key = FIELD:{issueFieldId}}
 * (Q114 default: reuse the existing tables). The set scope is validated on
 * create/update, listed per field, and an issue field may only reference a
 * field-scoped set that belongs to it.
 */
class FieldScopedOptionSetTest {

    private static final CurrentUser OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);

    private OptionSetRepository repository;
    private PlatformOptionSetService service;
    private HttpServletRequest http;

    private static OptionSetDto set(String domainKey) {
        return new OptionSetDto("set-1", "FIELD_SET", "Field set", "ACTIVE", 0, "BUSINESS",
                domainKey, false, 0, List.of(), Map.of(), "Field set", "Field set",
                OptionSetCapabilities.readOnly("BUSINESS", false), null);
    }

    private static OptionSetRequest request(String domainKey) {
        return new OptionSetRequest("field_set", "Field set", 0, null, null, null, "ACTIVE",
                "BUSINESS", domainKey);
    }

    private static IssueFieldDto issueField(String id, String optionSetCode) {
        return new IssueFieldDto(id, "SEVERITY", "SEVERITY", "Severity", "SELECT",
                optionSetCode, null, false, List.of(), null, null, 0, null, null, false,
                false, 0, List.of(), Map.of(), "Severity", "Severity");
    }

    @BeforeEach
    void setUp() {
        repository = Mockito.mock(OptionSetRepository.class);
        FieldAuditService audit = Mockito.mock(FieldAuditService.class);
        TranslationGate translationGate = Mockito.mock(TranslationGate.class);
        DynamicContentTranslations translations = Mockito.mock(DynamicContentTranslations.class);
        ContentLocalizer localizer = Mockito.mock(ContentLocalizer.class);
        RequestLanguageContext languageContext = Mockito.mock(RequestLanguageContext.class);
        ContentAuthoring authoring = Mockito.mock(ContentAuthoring.class);
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languageContext.activeLanguage()).thenReturn("en");
        Mockito.when(localizer.optionSets(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(translations.mergeLegacy(any(), any())).thenReturn(Map.of());
        service = new PlatformOptionSetService(repository, audit, translationGate, translations,
                localizer, languageContext, authoring);
    }

    // ------------------------------------------------------------------ create

    @Test
    void createFieldScopedSetValidatesFieldAndStoresCanonicalDomainKey() {
        Mockito.when(repository.findByCode("FIELD_SET")).thenReturn(Optional.empty());
        Mockito.when(repository.issueFieldExists("f1")).thenReturn(true);
        Mockito.when(repository.insert(eq("FIELD_SET"), eq("Field set"), any(), eq(0),
                eq("ACTIVE"), eq("BUSINESS"), eq("FIELD:f1"), isNull())).thenReturn(set("FIELD:f1"));

        OptionSetDto result = service.create(OWNER, request(" field:f1 "), http);

        assertEquals("FIELD:f1", result.domainKey());
        Mockito.verify(repository).insert(eq("FIELD_SET"), eq("Field set"), any(), eq(0),
                eq("ACTIVE"), eq("BUSINESS"), eq("FIELD:f1"), isNull());
    }

    @Test
    void createFieldScopedSetForUnknownFieldIsUnprocessable() {
        Mockito.when(repository.findByCode("FIELD_SET")).thenReturn(Optional.empty());
        Mockito.when(repository.issueFieldExists("ghost")).thenReturn(false);

        ApiException error = assertThrows(ApiException.class,
                () -> service.create(OWNER, request("FIELD:ghost"), http));

        assertEquals("OPTION_SET_FIELD_UNKNOWN", error.code());
        assertEquals(422, error.status().value());
        assertEquals("ghost", error.properties().get("fieldId"));
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                Mockito.anyInt(), anyString(), anyString(), any(), any());
    }

    @Test
    void createRejectsDomainKeysThatAreNotFieldScoped() {
        Mockito.when(repository.findByCode("FIELD_SET")).thenReturn(Optional.empty());
        for (String domainKey : List.of("job-status", "FIELD:", "FIELD:  ")) {
            ApiException error = assertThrows(ApiException.class,
                    () -> service.create(OWNER, request(domainKey), http), domainKey);
            assertEquals("OPTION_SET_DOMAIN_KEY_INVALID", error.code(), domainKey);
            assertEquals(422, error.status().value(), domainKey);
        }
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                Mockito.anyInt(), anyString(), anyString(), any(), any());
    }

    // -------------------------------------------------------------------- list

    @Test
    void listFiltersByFieldOnlyWhenTheParameterIsGiven() {
        Mockito.when(repository.findAll()).thenReturn(List.of(set("severity")));
        Mockito.when(repository.findByDomainKey("FIELD:f1")).thenReturn(List.of(set("FIELD:f1")));

        assertEquals("severity", service.list(OWNER, null).get(0).domainKey());
        assertEquals("severity", service.list(OWNER, "  ").get(0).domainKey());
        assertEquals("FIELD:f1", service.list(OWNER, " f1 ").get(0).domainKey());

        Mockito.verify(repository).findByDomainKey("FIELD:f1");
        Mockito.verify(repository, Mockito.times(2)).findAll();
    }

    // ------------------------------------------------------------------ update

    @Test
    void updateCannotRescopeASetThatIsInUse() {
        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(set("FIELD:f1")));
        Mockito.when(repository.issueFieldExists("f2")).thenReturn(true);
        Mockito.when(repository.optionSetInUse("set-1")).thenReturn(true);

        ApiException error = assertThrows(ApiException.class,
                () -> service.update(OWNER, "set-1", request("FIELD:f2"), http));

        assertEquals("OPTION_SET_IN_USE", error.code());
        assertEquals(409, error.status().value());
        Mockito.verify(repository, Mockito.never()).update(anyString(), any(), any(), any(), any(),
                any());
    }

    @Test
    void updateRescopesAnUnusedSetAndLeavesTheScopeWhenOmitted() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(set("FIELD:f1")), Optional.of(set("FIELD:f2")),
                        Optional.of(set("FIELD:f2")), Optional.of(set("FIELD:f2")));
        Mockito.when(repository.issueFieldExists("f2")).thenReturn(true);
        Mockito.when(repository.optionSetInUse("set-1")).thenReturn(false);

        service.update(OWNER, "set-1", request("FIELD:f2"), http);
        Mockito.verify(repository).update(eq("set-1"), any(), any(), any(), any(), eq("FIELD:f2"));

        service.update(OWNER, "set-1", request(null), http);
        Mockito.verify(repository).update(eq("set-1"), any(), any(), any(), any(), isNull());
    }

    // -------------------------------------------------- issue-field reference

    @Test
    void fieldScopedSetMayOnlyBeReferencedByItsOwnField() {
        Map<String, String> scopes = Map.of("FS_F1", "f1");

        assertDoesNotThrow(() -> ConfigValidators.validateIssueFields(
                List.of(issueField("f1", "FS_F1")), Set.of("FS_F1"), scopes, Map.of()));

        for (String wrongId : new String[]{null, "f2"}) {
            ApiException error = assertThrows(ApiException.class,
                    () -> ConfigValidators.validateIssueFields(
                            List.of(issueField(wrongId, "FS_F1")), Set.of("FS_F1"), scopes, Map.of()));
            assertEquals("ISSUE_FIELDS_INVALID", error.code());
            assertTrue(error.issues().stream().anyMatch(issue ->
                            "OPTION_SET_FIELD_MISMATCH".equals(issue.code())
                                    && "SEVERITY.optionSetCode".equals(issue.field())),
                    "cross-field or unsaved reference is rejected: " + error.issues());
        }
    }

    @Test
    void sharedSetReferenceIsUnaffectedByFieldScoping() {
        assertDoesNotThrow(() -> ConfigValidators.validateIssueFields(
                List.of(issueField("f1", "SHARED")), Set.of("SHARED"), Map.of(), Map.of()));
    }
}
