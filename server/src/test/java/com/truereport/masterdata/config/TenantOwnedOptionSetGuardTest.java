package com.truereport.masterdata.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.config.PlatformMasterDtos.AssembledItemSaveRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.masterdata.config.PlatformContentStore.VersionRow;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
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
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/**
 * O6-01 (O5-01 follow-up): a tenant-owned option set must never be linked to a
 * platform issue field. Platform items are readable by every tenant, so a link
 * would expose the owning tenant's values (and unit labels) cross-tenant.
 * Issue fields carry no organisation of their own, so the only valid rule is
 * rejection - there is no "same organisation" allowance to make.
 */
class TenantOwnedOptionSetGuardTest {

    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");
    private static final UUID ITEM_ID = UUID.fromString("0198f0a0-0000-7000-8000-0000000000a1");
    private static final UUID VERSION_ID = UUID.fromString("0198f0a0-0000-7000-8000-0000000000a2");

    private static final CurrentUser PLATFORM_OWNER = new CurrentUser(
            UUID.randomUUID(), "owner@test", "PLATFORM_OWNER", null, null);

    private PlatformContentStore content;
    private ItemConfigRepository itemConfig;
    private OptionSetRepository optionSets;
    private PlatformItemService service;

    private static IssueFieldDto field(String optionSetCode, String unitSetCode) {
        return new IssueFieldDto("f1", "SEVERITY", "SEVERITY", "Severity", "SELECT",
                optionSetCode, unitSetCode, false, List.of(), null, null, 0, null, null,
                false, false, 0, List.of(), Map.of(), "Severity", "Severity");
    }

    private static VersionRow draftVersion() {
        return new VersionRow("v1", ITEM_ID.toString(), 1, "DRAFT", null, null, null, null,
                null, false, false, null, false, null, null, null, null, null, null, 0, null,
                null, null, null, 0);
    }

    @BeforeEach
    void setUp() {
        content = Mockito.mock(PlatformContentStore.class);
        itemConfig = Mockito.mock(ItemConfigRepository.class);
        optionSets = Mockito.mock(OptionSetRepository.class);
        service = new PlatformItemService(content, itemConfig, optionSets,
                Mockito.mock(FieldAuditService.class), Mockito.mock(DynamicContentTranslations.class));
        Mockito.when(content.requireDraft(ITEM_ID, VERSION_ID)).thenReturn(draftVersion());
        // C6-01 ownership check: the item must exist and be platform-global.
        Mockito.when(content.item(ITEM_ID.toString())).thenReturn(Optional.of(
                new ItemRow(ITEM_ID.toString(), "ITEM", UUID.randomUUID().toString(),
                        "Category", "DRAFT", null, false, 0, null)));
        Mockito.when(optionSets.optionSetCodes())
                .thenReturn(Set.of("TENANT_SET", "TENANT_UNIT", "PLATFORM_SET"));
        Mockito.when(optionSets.fieldScopeBySetCode()).thenReturn(Map.of());
        Mockito.when(optionSets.tenantOwnerBySetCode()).thenReturn(Map.of(
                "TENANT_SET", ORG_A.toString(), "TENANT_UNIT", ORG_A.toString()));
    }

    // ------------------------------------------------------------- validator

    @Test
    void platformFieldRejectsTenantOwnedOptionAndUnitSets() {
        ApiException error = assertThrows(ApiException.class,
                () -> ConfigValidators.validateIssueFields(
                        List.of(field("TENANT_SET", "TENANT_UNIT")),
                        Set.of("TENANT_SET", "TENANT_UNIT"), Map.of(),
                        Map.of("TENANT_SET", ORG_A.toString(),
                                "TENANT_UNIT", ORG_A.toString())));

        assertEquals("ISSUE_FIELDS_INVALID", error.code());
        assertEquals(422, error.status().value());
        assertTrue(error.issues().stream().anyMatch(issue ->
                        "OPTION_SET_TENANT_OWNED".equals(issue.code())
                                && "SEVERITY.optionSetCode".equals(issue.field())),
                "tenant-owned option set is rejected: " + error.issues());
        assertTrue(error.issues().stream().anyMatch(issue ->
                        "OPTION_SET_TENANT_OWNED".equals(issue.code())
                                && "SEVERITY.unitSetCode".equals(issue.field())),
                "tenant-owned unit set is rejected: " + error.issues());
    }

    @Test
    void platformOwnedSetsPassTheSameValidation() {
        assertDoesNotThrow(() -> ConfigValidators.validateIssueFields(
                List.of(field("PLATFORM_SET", "UNIT")), Set.of("PLATFORM_SET", "UNIT"),
                Map.of(), Map.of("TENANT_SET", ORG_A.toString())));
    }

    // --------------------------------------------------------------- service

    @Test
    void issueFieldSaveRejectsATenantOwnedSetBeforePersisting() {
        ApiException error = assertThrows(ApiException.class,
                () -> service.replaceIssueFields(PLATFORM_OWNER, ITEM_ID, VERSION_ID,
                        List.of(field("TENANT_SET", null)), Mockito.mock(HttpServletRequest.class)));

        assertEquals("ISSUE_FIELDS_INVALID", error.code());
        assertTrue(error.issues().stream().anyMatch(issue ->
                "OPTION_SET_TENANT_OWNED".equals(issue.code())));
        verify(itemConfig, never()).replaceIssueFields(any(), any());
    }

    @Test
    void assembledDraftSaveRejectsATenantOwnedSetBeforePersisting() {
        AssembledItemSaveRequest request = new AssembledItemSaveRequest(
                null, null, null, null, null, List.of(field("TENANT_SET", null)), null);

        ApiException error = assertThrows(ApiException.class,
                () -> service.saveAssembled(PLATFORM_OWNER, ITEM_ID, VERSION_ID, request,
                        Mockito.mock(HttpServletRequest.class)));

        assertEquals("ITEM_DRAFT_INVALID", error.code());
        assertTrue(error.issues().stream().anyMatch(issue ->
                        "OPTION_SET_TENANT_OWNED".equals(issue.code())
                                && "issueFields.SEVERITY.optionSetCode".equals(issue.field())),
                "the guard is routed to the issue-fields step: " + error.issues());
        verify(itemConfig, never()).replaceIssueFields(any(), any());
    }

    @Test
    void issueFieldSaveStillPersistsPlatformOwnedSets() {
        service.replaceIssueFields(PLATFORM_OWNER, ITEM_ID, VERSION_ID,
                List.of(field("PLATFORM_SET", null)), Mockito.mock(HttpServletRequest.class));

        verify(itemConfig).replaceIssueFields(any(), any());
    }
}
