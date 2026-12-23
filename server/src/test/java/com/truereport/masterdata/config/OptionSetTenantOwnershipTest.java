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
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * O5-01: option-set tenant ownership and visibility.
 *
 * <p>Platform-global sets (organisation_id NULL) stay platform-OWNER only;
 * a tenant sees global + its own organisation's sets (another org's id is a
 * neutral 404) and its OWNER/ADMIN writes only its own sets. The owning
 * organisation always comes from the session - duplicate-to-customize is the
 * same create call with {@code copyOf}, so the copy lands in the
 * caller's organisation.</p>
 */
class OptionSetTenantOwnershipTest {

    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
    private static final UUID ORG_B = UUID.fromString("0198f0a0-0000-7000-8000-00000000000b");

    private static final CurrentUser PLATFORM_OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);
    private static final CurrentUser PLATFORM_SUPPORT = new CurrentUser(
            UUID.randomUUID(), "support@test", "PLATFORM_SUPPORT_RO", null, null);
    private static final CurrentUser ORG_A_OWNER = orgUser("ORG_OWNER", ORG_A);
    private static final CurrentUser ORG_A_ADMIN = orgUser("ORG_ADMIN", ORG_A);
    private static final CurrentUser ORG_A_AREA = orgUser("AREA_MANAGER", ORG_A);
    private static final CurrentUser ORG_B_OWNER = orgUser("ORG_OWNER", ORG_B);
    private static final CurrentUser BRANCH_ADMIN = new CurrentUser(
            UUID.randomUUID(), "branch@test", "WORKSHOP_ADMIN", UUID.randomUUID(), null,
            ORG_A, "WORKSHOP", null, Set.of());

    private static CurrentUser orgUser(String role, UUID organisationId) {
        return new CurrentUser(UUID.randomUUID(), role.toLowerCase() + "@test", role, null,
                null, organisationId, "ORG", role, Set.of());
    }

    private OptionSetRepository repository;
    private TranslationGate translationGate;
    private ContentLocalizer localizer;
    private HttpServletRequest http;
    private PlatformOptionSetService service;

    private static OptionSetDto set(String id, String organisationId) {
        return set(id, organisationId, "BUSINESS");
    }

    private static OptionSetDto set(String id, String organisationId, String kind) {
        return new OptionSetDto(id, "CODE_" + id, "Set " + id, "ACTIVE", 0, kind, null, false,
                0, List.of(), Map.of(), "Set " + id, "Set " + id,
                OptionSetCapabilities.readOnly(kind, false), organisationId);
    }

    private static OptionSetRequest createRequest(String code) {
        return new OptionSetRequest(code, "Copied set", 0, null, null, null, "DRAFT",
                "BUSINESS", null, null);
    }

    private static OptionSetRequest copyRequest(String sourceId) {
        return new OptionSetRequest(null, "Copied set", 0, null, null, null, "DRAFT",
                "BUSINESS", null, sourceId);
    }

    private static OptionSetRequest renameRequest() {
        return new OptionSetRequest(null, "Renamed", 1, null, null, null, null, null, null, null);
    }

    @BeforeEach
    void setUp() {
        repository = Mockito.mock(OptionSetRepository.class);
        translationGate = Mockito.mock(TranslationGate.class);
        DynamicContentTranslations translations = Mockito.mock(DynamicContentTranslations.class);
        localizer = Mockito.mock(ContentLocalizer.class);
        RequestLanguageContext languageContext = Mockito.mock(RequestLanguageContext.class);
        http = Mockito.mock(HttpServletRequest.class);
        Mockito.when(languageContext.activeLanguage()).thenReturn("en");
        Mockito.when(localizer.optionSets(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.optionSet(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        Mockito.when(localizer.optionValues(any(), anyString())).thenAnswer(i -> i.getArgument(0));
        service = new PlatformOptionSetService(repository, Mockito.mock(FieldAuditService.class),
                translationGate, translations, localizer, languageContext,
                Mockito.mock(ContentAuthoring.class));
    }

    // ------------------------------------------------------------ visibility

    @Test
    void platformSeesEveryScopeAndTenantSeesGlobalPlusOwnOrganisation() {
        OptionSetDto global = set("global", null);
        OptionSetDto own = set("a-set", ORG_A.toString());
        OptionSetDto foreign = set("b-set", ORG_B.toString());
        Mockito.when(repository.findAll()).thenReturn(List.of(global, own, foreign));

        assertEquals(List.of("global", "a-set", "b-set"), ids(service.list(PLATFORM_OWNER, null)));
        assertEquals(List.of("global", "a-set"), ids(service.list(ORG_A_OWNER, null)));
        assertEquals(List.of("global", "a-set"), ids(service.listForOrg(ORG_A_ADMIN, null)));
        assertEquals(List.of("global", "a-set"), ids(service.listForOrg(ORG_A_AREA, null)),
                "area managers read the tenant listing");
        assertEquals(List.of("global", "b-set"), ids(service.list(ORG_B_OWNER, null)));
    }

    @Test
    void tenantEntryPointRequiresAnOrganisationRole() {
        for (CurrentUser caller : List.of(BRANCH_ADMIN, PLATFORM_OWNER)) {
            ApiException error = assertThrows(ApiException.class,
                    () -> service.listForOrg(caller, null), caller.role());
            assertEquals(403, error.status().value(), caller.role());
        }
    }

    @Test
    void foreignOrganisationSetIsANeutralNotFoundEverywhere() {
        OptionSetDto foreign = set("b-set", ORG_B.toString());
        Mockito.when(repository.findById("b-set")).thenReturn(Optional.of(foreign));

        assertEquals(404, assertThrows(ApiException.class,
                () -> service.get("b-set", ORG_A_OWNER)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.update(ORG_A_OWNER, "b-set", renameRequest(), http)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.retire(ORG_A_OWNER, "b-set", http)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.addValue(ORG_A_OWNER, "b-set", valueRequest(), http)).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.values(ORG_A_OWNER, "b-set")).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.reorderValues(ORG_A_OWNER, "b-set", List.of("v1"))).status().value());
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.create(ORG_A_OWNER, copyRequest("b-set"), http)).status().value(),
                "duplicating another tenant's set is neutral too");
        Mockito.verify(repository, Mockito.never()).update(anyString(), any(), any(), any(), any(),
                any());
        Mockito.verify(repository, Mockito.never()).retire(anyString());
        assertEquals("b-set", service.get("b-set", PLATFORM_OWNER).id(),
                "platform oversight still reads it");
    }

    @Test
    void globalSetIsReadableButNeverWritableByATenant() {
        OptionSetDto global = set("global", null);
        Mockito.when(repository.findById("global")).thenReturn(Optional.of(global));

        assertEquals("global", service.get("global", ORG_A_OWNER).id());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.update(ORG_A_OWNER, "global", renameRequest(), http)).status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.retire(ORG_A_OWNER, "global", http)).status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.addValue(ORG_A_OWNER, "global", valueRequest(), http)).status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.reorderValues(ORG_A_OWNER, "global", List.of("v1"))).status().value());
        Mockito.verify(repository, Mockito.never()).update(anyString(), any(), any(), any(), any(),
                any());
        Mockito.verify(repository, Mockito.never()).retire(anyString());
    }

    // --------------------------------------------------------------- create

    @Test
    void orgOwnerCreateAndDuplicateToCustomizeOwnTheSessionOrganisation() {
        OptionSetDto source = set("source", null);
        Mockito.when(repository.findById("source")).thenReturn(Optional.of(source));
        Mockito.when(repository.findByCode("CODE_SOURCE_COPY")).thenReturn(Optional.empty());
        OptionSetDto copy = set("copy", ORG_A.toString());
        Mockito.when(repository.insert(eq("CODE_SOURCE_COPY"), anyString(), any(), anyInt(),
                anyString(), anyString(), any(), eq(ORG_A))).thenReturn(copy);

        OptionSetDto result = service.create(ORG_A_OWNER, copyRequest("source"), http);

        assertEquals("copy", result.id());
        Mockito.verify(repository).insert(eq("CODE_SOURCE_COPY"), eq("Copied set"), any(), eq(0),
                eq("DRAFT"), eq("BUSINESS"), isNull(), eq(ORG_A));
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), eq(ORG_B));
    }

    @Test
    void platformCreateStaysGlobalAndSupportRoleCannotCreate() {
        Mockito.when(repository.findByCode("PAINT")).thenReturn(Optional.empty());
        Mockito.when(repository.insert(anyString(), anyString(), any(), anyInt(), anyString(),
                anyString(), any(), isNull())).thenReturn(set("new", null));

        service.create(PLATFORM_OWNER, createRequest("PAINT"), http);

        Mockito.verify(repository).insert(eq("PAINT"), eq("Copied set"), any(), eq(0),
                eq("DRAFT"), eq("BUSINESS"), isNull(), isNull());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.create(PLATFORM_SUPPORT, createRequest("PAINT"), http))
                .status().value());
    }

    @Test
    void areaManagerAndBranchAdminCannotCreateTenantSets() {
        for (CurrentUser caller : List.of(ORG_A_AREA, BRANCH_ADMIN)) {
            ApiException error = assertThrows(ApiException.class,
                    () -> service.create(caller, createRequest("PAINT"), http), caller.role());
            assertEquals(403, error.status().value(), caller.role());
        }
        Mockito.verify(repository, Mockito.never()).insert(anyString(), anyString(), any(),
                anyInt(), anyString(), anyString(), any(), any());
    }

    // --------------------------------------------------------------- writes

    @Test
    void orgOwnerAndAdminWriteOwnSetsButPlatformCannot() {
        OptionSetDto own = set("a-set", ORG_A.toString());
        Mockito.when(repository.findById("a-set")).thenReturn(Optional.of(own), Optional.of(own),
                Optional.of(own));

        service.update(ORG_A_OWNER, "a-set", renameRequest(), http);
        service.retire(ORG_A_ADMIN, "a-set", http);
        Mockito.verify(repository).update(eq("a-set"), eq("Renamed"), any(), eq(1), isNull(),
                isNull());
        Mockito.verify(repository).retire("a-set");

        assertEquals(403, assertThrows(ApiException.class,
                () -> service.update(PLATFORM_OWNER, "a-set", renameRequest(), http))
                .status().value(), "tenant sets are not platform-writable");
        assertEquals(404, assertThrows(ApiException.class,
                () -> service.update(ORG_B_OWNER, "a-set", renameRequest(), http))
                .status().value(), "another tenant cannot even see the set");
    }

    @Test
    void branchAdminAndAreaManagerCannotWriteTenantSets() {
        OptionSetDto own = set("a-set", ORG_A.toString());
        Mockito.when(repository.findById("a-set")).thenReturn(Optional.of(own));

        assertEquals(403, assertThrows(ApiException.class,
                () -> service.update(ORG_A_AREA, "a-set", renameRequest(), http)).status().value());
        assertEquals(403, assertThrows(ApiException.class,
                () -> service.update(BRANCH_ADMIN, "a-set", renameRequest(), http)).status().value());
        Mockito.verify(repository, Mockito.never()).update(anyString(), any(), any(), any(), any(),
                any());
    }

    // --------------------------------------------------------- capabilities

    @Test
    void capabilitiesFollowOwnershipAndCaller() {
        OptionSetDto global = set("global", null);
        OptionSetDto own = set("a-set", ORG_A.toString());
        Mockito.when(repository.findAll()).thenReturn(List.of(global, own));

        Map<String, OptionSetCapabilities> orgOwner = capabilitiesBySet(ORG_A_OWNER);
        assertTrue(orgOwner.get("a-set").canEdit(), "org owner edits its own set");
        assertTrue(orgOwner.get("a-set").canCreate(), "the page-level create stays available");
        assertFalse(orgOwner.get("global").canEdit(), "global sets stay platform-only");

        Map<String, OptionSetCapabilities> area = capabilitiesBySet(ORG_A_AREA);
        assertFalse(area.get("a-set").canEdit(), "area managers are read-only here");
        assertEquals("READ_ONLY_ROLE", area.get("a-set").lockedReason());

        Map<String, OptionSetCapabilities> platform = capabilitiesBySet(PLATFORM_OWNER);
        assertTrue(platform.get("global").canEdit());
        assertFalse(platform.get("a-set").canEdit(),
                "platform admins manage global sets, tenant sets are tenant-owned");
    }

    private Map<String, OptionSetCapabilities> capabilitiesBySet(CurrentUser caller) {
        Map<String, OptionSetCapabilities> result = new java.util.LinkedHashMap<>();
        for (OptionSetDto dto : service.list(caller, null)) {
            result.put(dto.id(), dto.capabilities());
        }
        return result;
    }

    private static OptionValueRequest valueRequest() {
        return new OptionValueRequest("EXTRA", "Extra", 0, null, null, null, null, null);
    }

    private static List<String> ids(List<OptionSetDto> sets) {
        return sets.stream().map(OptionSetDto::id).toList();
    }
}
