package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetCapabilities;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueRequest;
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
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * O1-01: kind-aware option-set write rules and per-caller capabilities.
 *
 * <p>BUSINESS/CHECKLIST sets are admin-managed (platform OWNER via
 * MASTER_WRITE); STATUS/ENUM sets are backend-locked for every write while
 * reads stay available. The existing code_locked protections (add/retire
 * values, status changes) and the retire-in-use replacement guard are
 * unchanged.</p>
 */
class PlatformOptionSetKindRulesTest {

    private static final CurrentUser OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);
    private static final CurrentUser SUPPORT = new CurrentUser(
            UUID.randomUUID(), "support@test", "PLATFORM_SUPPORT_RO", null, null);
    private static final CurrentUser WORKSHOP = new CurrentUser(
            UUID.randomUUID(), "admin@test", "WORKSHOP_ADMIN", UUID.randomUUID(), null);

    private OptionSetRepository repository;
    private FieldAuditService audit;
    private TranslationGate translationGate;
    private DynamicContentTranslations translations;
    private ContentLocalizer localizer;
    private RequestLanguageContext languageContext;
    private ContentAuthoring authoring;
    private HttpServletRequest http;
    private PlatformOptionSetService service;

    private static OptionSetDto set(String kind, boolean codeLocked) {
        return set(kind, codeLocked, "ACTIVE");
    }

    private static OptionSetDto set(String kind, boolean codeLocked, String status) {
        return new OptionSetDto("set-1", "SET", "Set", status, 1, kind, "domain", codeLocked,
                1, List.of(), Map.of(), "Set", "Set",
                OptionSetCapabilities.readOnly(kind, codeLocked), null);
    }

    private static OptionSetRequest setRequest(String code, String name, String status,
                                               String setKind) {
        return new OptionSetRequest(code, name, 0, null, null, null, status, setKind, null);
    }

    private static OptionValueRequest valueRequest(String code) {
        return new OptionValueRequest(code, "Label", 0, null, null, null, null, null);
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
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languageContext.activeLanguage()).thenReturn("en");
        Mockito.when(localizer.optionSet(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.optionSets(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(translations.source(any(), anyString(), any())).thenReturn(null);
        Mockito.when(translations.mergeLegacy(any(), any())).thenReturn(Map.of());
        service = new PlatformOptionSetService(repository, audit, translationGate, translations,
                localizer, languageContext, authoring);
    }

    // ---------------------------------------------------------------- create

    @Test
    void businessCreateSucceedsForPlatformOwner() {
        Mockito.when(repository.findByCode("PAINT")).thenReturn(Optional.empty());
        OptionSetDto created = set("BUSINESS", false);
        Mockito.when(repository.insert(eq("PAINT"), eq("Paint"), any(), eq(0), eq("ACTIVE"),
                eq("BUSINESS"), isNull(), isNull())).thenReturn(created);

        OptionSetDto result = service.create(OWNER,
                setRequest("paint", " Paint ", null, "business"), http);

        assertEquals("set-1", result.id());
        assertTrue(result.capabilities().canCreate());
        assertTrue(result.capabilities().canAddValue());
        Mockito.verify(authoring).publish(eq("OPTION_SET"), eq("set-1"), any());
        Mockito.verify(audit).record(eq(OWNER), eq("OPTION_SET_CREATED"), eq("OPTION_SET"),
                eq("set-1"), isNull(), eq(created), isNull(), eq(http));
    }

    @Test
    void createWithoutKindDefaultsToChecklist() {
        Mockito.when(repository.findByCode("PAINT")).thenReturn(Optional.empty());
        Mockito.when(repository.insert(anyString(), anyString(), any(), anyInt(), anyString(),
                eq("CHECKLIST"), isNull(), isNull())).thenReturn(set("CHECKLIST", false));

        service.create(OWNER, setRequest("PAINT", "Paint", "DRAFT", null), http);

        Mockito.verify(repository).insert(eq("PAINT"), eq("Paint"), any(), eq(0), eq("DRAFT"),
                eq("CHECKLIST"), isNull(), isNull());
    }

    @Test
    void statusAndEnumCreateAreBackendLocked() {
        for (String kind : List.of("STATUS", "ENUM")) {
            ApiException error = assertThrows(ApiException.class,
                    () -> service.create(OWNER, setRequest("PAINT", "X", null, kind), http));
            assertEquals("OPTION_SET_BACKEND_DEFINED", error.code());
            assertEquals(422, error.status().value());
            assertTrue(error.getMessage().contains(kind), error.getMessage());
            assertEquals(kind, error.properties().get("kind"));
            assertEquals("BACKEND_LOCKED", error.properties().get("reason"));
        }
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), any());
    }

    @Test
    void unknownCreateKindIsValidation() {
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(OWNER, setRequest("PAINT", "X", null, "SOMETHING"), http));
        assertEquals("OPTION_SET_KIND_INVALID", error.code());
    }

    @Test
    void createRequiresOwnerMasterWrite() {
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(SUPPORT, setRequest("PAINT", "X", null, "CHECKLIST"), http));
        assertEquals(403, error.status().value());
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), any());
    }

    @Test
    void createRejectsDuplicateCode() {
        Mockito.when(repository.findByCode("PAINT"))
                .thenReturn(Optional.of(set("CHECKLIST", false)));
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(OWNER, setRequest("paint", null, null, "CHECKLIST"), http));
        assertEquals("OPTION_SET_EXISTS", error.code());
        assertEquals(409, error.status().value());
    }

    @Test
    void createRequiresName() {
        Mockito.when(repository.findByCode("PAINT")).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(OWNER, setRequest("PAINT", "  ", null, "CHECKLIST"), http));
        assertEquals("NAME_REQUIRED", error.code());
    }

    // ---------------------------------------------------------------- update

    @Test
    void businessRenameAndRetireSucceed() {
        OptionSetDto existing = set("CHECKLIST", false, "ACTIVE");
        OptionSetDto retired = set("CHECKLIST", false, "RETIRED");
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(existing), Optional.of(existing),
                        Optional.of(existing), Optional.of(retired));

        service.update(OWNER, "set-1", setRequest("PAINT", "Renamed", null, null), http);
        Mockito.verify(repository).update(eq("set-1"), eq("Renamed"), any(), eq(0), isNull(),
                isNull());

        OptionSetDto result = service.retire(OWNER, "set-1", http);
        assertEquals("RETIRED", result.status());
        Mockito.verify(repository).retire("set-1");
        Mockito.verify(audit).record(eq(OWNER), eq("OPTION_SET_RETIRED"), eq("OPTION_SET"),
                eq("set-1"), eq(existing), eq(retired), isNull(), eq(http));
    }

    @Test
    void statusAndEnumRenameOrRetireAreBackendLocked() {
        for (String kind : List.of("STATUS", "ENUM")) {
            Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(set(kind, true)));
            ApiException updateError = assertThrows(ApiException.class,
                    () -> service.update(OWNER, "set-1", setRequest("PAINT", "X", null, null), http));
            assertEquals("OPTION_SET_BACKEND_DEFINED", updateError.code());
            assertEquals(kind, updateError.properties().get("kind"));
            ApiException retireError = assertThrows(ApiException.class,
                    () -> service.retire(OWNER, "set-1", http));
            assertEquals("OPTION_SET_BACKEND_DEFINED", retireError.code());
            assertEquals(kind, retireError.properties().get("kind"));
        }
        Mockito.verify(repository, Mockito.never()).retire(anyString());
    }

    @Test
    void updateToRetiredPointsAtTheRetireEndpoint() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(set("CHECKLIST", false, "ACTIVE")));
        ApiException error = assertThrows(ApiException.class,
                () -> service.update(OWNER, "set-1", setRequest("PAINT", "X", "retired", null), http));
        assertEquals("OPTION_SET_RETIRE_REQUIRED", error.code());
    }

    @Test
    void lockedBusinessSetStaysProtectedOnSetWrites() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(set("CHECKLIST", true)));
        assertEquals("OPTION_SET_CODES_LOCKED", assertThrows(ApiException.class,
                () -> service.update(OWNER, "set-1", setRequest("PAINT", "X", null, null), http)).code());
        assertEquals("OPTION_SET_CODES_LOCKED", assertThrows(ApiException.class,
                () -> service.retire(OWNER, "set-1", http)).code());
    }

    // ------------------------------------------------------------ value writes

    @Test
    void statusAndEnumValueWritesAreBackendLocked() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(set("STATUS", false)));
        assertEquals("OPTION_SET_BACKEND_DEFINED", assertThrows(ApiException.class,
                () -> service.addValue(OWNER, "set-1", valueRequest("X"), http)).code());
        assertEquals("OPTION_SET_BACKEND_DEFINED", assertThrows(ApiException.class,
                () -> service.updateValue(OWNER, "set-1", "v1",
                        new PlatformMasterDtos.OptionValueUpdateRequest(
                                "Label", 0, null, null, null, null, null, null), http)).code());
        assertEquals("OPTION_SET_BACKEND_DEFINED", assertThrows(ApiException.class,
                () -> service.retireValue(OWNER, "set-1", "v1", null, http)).code());
        assertEquals("OPTION_SET_BACKEND_DEFINED", assertThrows(ApiException.class,
                () -> service.reorderValues(OWNER, "set-1", List.of("v1"))).code());
    }

    @Test
    void lockedBusinessValueWritesKeepCodesLockedAndReorderAllowed() {
        Mockito.when(repository.findById("set-1"))
                .thenReturn(Optional.of(set("CHECKLIST", true)));
        assertEquals("OPTION_SET_CODES_LOCKED", assertThrows(ApiException.class,
                () -> service.addValue(OWNER, "set-1", valueRequest("X"), http)).code());
        assertEquals("OPTION_SET_CODES_LOCKED", assertThrows(ApiException.class,
                () -> service.retireValue(OWNER, "set-1", "v1", null, http)).code());

        Mockito.when(repository.values("set-1")).thenReturn(List.of());
        service.reorderValues(OWNER, "set-1", List.of("v1"));
        Mockito.verify(repository).reorderValues("set-1", List.of("v1"));
    }

    // ----------------------------------------------------------- capabilities

    @Test
    void capabilitiesReflectKindLockAndRole() {
        OptionSetCapabilities ownerBusiness = OptionSetCapabilities.of("CHECKLIST", false, true);
        assertTrue(ownerBusiness.canCreate());
        assertTrue(ownerBusiness.canEdit());
        assertTrue(ownerBusiness.canRetire());
        assertTrue(ownerBusiness.canAddValue());
        assertTrue(ownerBusiness.canEditValue());
        assertTrue(ownerBusiness.canRetireValue());
        assertTrue(ownerBusiness.canReorderValues());
        assertTrue(ownerBusiness.canDuplicate());
        assertNull(ownerBusiness.lockedReason());

        OptionSetCapabilities ownerLocked = OptionSetCapabilities.of("CHECKLIST", true, true);
        assertTrue(ownerLocked.canCreate());
        assertFalse(ownerLocked.canEdit());
        assertFalse(ownerLocked.canRetire());
        assertFalse(ownerLocked.canAddValue());
        assertTrue(ownerLocked.canEditValue(), "label/order edits stay allowed on catalogue sets");
        assertFalse(ownerLocked.canRetireValue());
        assertTrue(ownerLocked.canReorderValues(), "reorder stays allowed on catalogue sets");
        assertFalse(ownerLocked.canDuplicate());
        assertEquals("CODES_LOCKED", ownerLocked.lockedReason());

        for (String kind : List.of("STATUS", "ENUM")) {
            OptionSetCapabilities owner = OptionSetCapabilities.of(kind, true, true);
            assertFalse(owner.canCreate(), kind);
            assertFalse(owner.canEdit(), kind);
            assertFalse(owner.canRetire(), kind);
            assertFalse(owner.canAddValue(), kind);
            assertFalse(owner.canEditValue(), kind);
            assertFalse(owner.canRetireValue(), kind);
            assertFalse(owner.canReorderValues(), kind);
            assertFalse(owner.canDuplicate(), kind);
            assertEquals("BACKEND_DEFINED", owner.lockedReason(), kind);
        }

        OptionSetCapabilities support = OptionSetCapabilities.of("CHECKLIST", false, false);
        assertFalse(support.canCreate());
        assertFalse(support.canEdit());
        assertEquals("READ_ONLY_ROLE", support.lockedReason());

        OptionSetCapabilities legacy = OptionSetCapabilities.of(null, false, true);
        assertTrue(legacy.canEdit(), "legacy rows without a kind stay business sets");
    }

    @Test
    void listAndGetEnrichCapabilitiesForCallerRole() {
        Mockito.when(repository.findAll()).thenReturn(List.of(set("CHECKLIST", false)));

        OptionSetDto ownerView = service.list(OWNER, null).get(0);
        assertTrue(ownerView.capabilities().canCreate());
        assertTrue(ownerView.capabilities().canEdit());

        OptionSetDto supportView = service.list(SUPPORT, null).get(0);
        assertFalse(supportView.capabilities().canEdit());
        assertEquals("READ_ONLY_ROLE", supportView.capabilities().lockedReason());

        OptionSetDto workshopView = service.list(WORKSHOP, null).get(0);
        assertFalse(workshopView.capabilities().canCreate());
        assertFalse(workshopView.capabilities().canEdit());

        Mockito.when(repository.findById("set-1")).thenReturn(Optional.of(set("STATUS", true)));
        OptionSetDto statusView = service.get("set-1", OWNER);
        assertFalse(statusView.capabilities().canEdit());
        assertEquals("BACKEND_DEFINED", statusView.capabilities().lockedReason());
    }
}
