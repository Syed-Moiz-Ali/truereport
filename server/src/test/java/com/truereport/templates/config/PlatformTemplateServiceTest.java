package com.truereport.templates.config;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.TranslationReviewGate;
import com.truereport.shared.security.CurrentUser;
import com.truereport.templates.TemplateStageSettings;
import com.truereport.templates.TemplateStageStore;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.UpdateTemplateRequest;
import com.truereport.templates.config.TemplateRepository.VersionRow;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * Unit tests for maker-checker approval, retired guards, and prior-version retirement
 * on Platform templates.
 */
class PlatformTemplateServiceTest {

    private final TemplateRepository repository = mock(TemplateRepository.class);
    private final FieldAuditService audit = mock(FieldAuditService.class);
    private final TranslationGate translationGate = mock(TranslationGate.class);
    private final DynamicContentTranslations translations = mock(DynamicContentTranslations.class);
    private final ContentAuthoring authoring = mock(ContentAuthoring.class);
    private final TranslationReviewGate reviewGate = mock(TranslationReviewGate.class);
    private final MasterContentService masterContent = mock(MasterContentService.class);

    private PlatformTemplateService service() {
        return new PlatformTemplateService(
                repository,
                audit,
                translationGate,
                translations,
                mock(TemplateStageStore.class),
                new TemplateStageSettings(true),
                authoring,
                reviewGate,
                masterContent);
    }

    private static final UUID ITEM_VERSION =
            UUID.fromString("0198f0a0-0000-7000-8000-0000000000c1");
    private static final UUID ORG_A = UUID.fromString("0198f0a0-0000-7000-8000-00000000000a");

    private static PublishedItemDto publishedItem(UUID versionId, UUID organisationId) {
        return new PublishedItemDto(UUID.randomUUID(), versionId, "BRK-01", UUID.randomUUID(),
                "Brakes", "Brakes AR", "Brake pads", "", "Brake pads", "", false, null,
                organisationId);
    }

    private static TemplateCategoryDto category(boolean included, TemplateItemDto... items) {
        return new TemplateCategoryDto("cat-1", "BRK", "Brakes", 0, items.length,
                (int) java.util.Arrays.stream(items).filter(TemplateItemDto::included).count(),
                included, List.of(items), Map.of());
    }

    private static TemplateItemDto includedItem(String itemVersionId) {
        return new TemplateItemDto("ti-1", "item-1", itemVersionId, "BRK-01", "Brake",
                "cat-1", 0, true, "PUBLISHED", Map.of());
    }

    private static CurrentUser admin(String id) {
        return new CurrentUser(UUID.fromString(id), "admin@truereport.test", "PLATFORM_ADMIN", null, null);
    }

    private static CurrentUser platformRole(String role) {
        return new CurrentUser(UUID.randomUUID(), role.toLowerCase() + "@truereport.test",
                "PLATFORM_" + role, null, null);
    }

    private static TemplateSummaryDto summary(String id, String status, String publishedVersionId) {
        return new TemplateSummaryDto(
                id, "TPL-" + id, "Full Inspection", "Desc", status,
                publishedVersionId, 1, 1, List.of(), List.of(),
                Map.of(), null, null, null, PlatformTemplateDtos.TemplateUsageDto.NONE);
    }

    @Test
    void statusFilterAcceptsBothAxesAndRejectsUnknownValues() {
        for (String value : com.truereport.shared.taxonomy.TemplateStatuses.ALL) {
            when(repository.findAll(false, value)).thenReturn(List.of());
            assertTrue(service().list(false, " " + value.toLowerCase() + " ").isEmpty(),
                    value + " is accepted (case/blank normalized)");
            verify(repository).findAll(false, value);
        }
        ApiException invalid = assertThrows(ApiException.class,
                () -> service().list(false, "BOGUS"));
        assertEquals(400, invalid.status().value());
        assertEquals("INVALID_STATUS_FILTER", invalid.code());
        assertTrue(invalid.getMessage().contains("PENDING_APPROVAL"),
                "the 400 lists the allowed values: " + invalid.getMessage());
        assertTrue(invalid.getMessage().contains("ACTIVE"), invalid.getMessage());
        verify(repository, Mockito.never()).findAll(false, "BOGUS");
    }

    @Test
    void blankStatusMeansNoFilter() {
        when(repository.findAll(false, null)).thenReturn(List.of());
        assertTrue(service().list(false, "  ").isEmpty());
        verify(repository).findAll(false, null);
    }

    @Test
    void retiredTemplateBlocksUpdateAndCreateDraft() {
        String id = UUID.randomUUID().toString();
        CurrentUser actor = admin(UUID.randomUUID().toString());
        when(repository.findById(id)).thenReturn(Optional.of(summary(id, "RETIRED", "ver-1")));

        ApiException updateEx = assertThrows(ApiException.class, () -> service().update(
                actor, id, new UpdateTemplateRequest("New", null, null)));
        assertEquals("TEMPLATE_RETIRED", updateEx.code());

        ApiException draftEx = assertThrows(ApiException.class, () -> service().createDraft(actor, id));
        assertEquals("TEMPLATE_RETIRED", draftEx.code());
    }

    @Test
    void createDraftRejectsWhenPendingApprovalExists() {
        String id = UUID.randomUUID().toString();
        CurrentUser actor = admin(UUID.randomUUID().toString());
        when(repository.findById(id)).thenReturn(Optional.of(summary(id, "ACTIVE", "ver-1")));
        when(repository.findLatestVersion(id)).thenReturn(Optional.of(
                new VersionRow("ver-2", id, 2, "PENDING_APPROVAL", null, null, false)));

        ApiException ex = assertThrows(ApiException.class, () -> service().createDraft(actor, id));
        assertEquals("DRAFT_EXISTS", ex.code());
    }

    @Test
    void approveRejectsSelfApprovalAndRetiresPriorVersionsOnCheckerApproval() {
        String tplId = UUID.randomUUID().toString();
        String verId = UUID.randomUUID().toString();
        String makerId = UUID.randomUUID().toString();
        String checkerId = UUID.randomUUID().toString();
        when(repository.findById(tplId)).thenReturn(Optional.of(summary(tplId, "ACTIVE", "ver-1")));
        when(repository.findVersionRow(verId)).thenReturn(Optional.of(
                new VersionRow(verId, tplId, 2, "PENDING_APPROVAL", null, null, false)));
        when(repository.findPendingChangeRequest("TEMPLATE_VERSION", verId)).thenReturn(Optional.of(
                new ChangeRequestDto("cr-1", "TEMPLATE_VERSION", verId, "PUBLISH", "PENDING", makerId)));

        ApiException selfEx = assertThrows(ApiException.class,
                () -> service().approve(admin(makerId), tplId, verId));
        assertEquals("MAKER_CHECKER_SELF_APPROVAL", selfEx.code());

        when(repository.items(verId)).thenReturn(List.of(
                new TemplateItemDto("ti-1", "item-1", "iv-1", "ENG-01", "Engine",
                        "cat-1", 0, true, "ACTIVE", Map.of())));

        TemplateSummaryDto approved = service().approve(admin(checkerId), tplId, verId);
        assertNotNull(approved);
        verify(repository).updateVersionStatus(verId, "PUBLISHED", checkerId);
        verify(repository).retirePriorPublishedVersions(tplId, verId);
        verify(repository).setCurrentPublishedVersion(tplId, verId);
        verify(repository).setTemplateStatus(tplId, "ACTIVE");
        verify(repository).approveChangeRequest("cr-1", checkerId);
    }

    // ------------------------------------------------- TPL1-01 eligibility

    @Test
    void replaceItemsAcceptsAPublishedGlobalItem() {
        CurrentUser actor = admin(UUID.randomUUID().toString());
        when(repository.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "t1", 1, "DRAFT", null, null, false)));
        when(masterContent.publishedItem(actor, ITEM_VERSION))
                .thenReturn(publishedItem(ITEM_VERSION, null));
        when(repository.findVersion("t1", "v1")).thenReturn(Optional.of(
                new PlatformTemplateDtos.TemplateVersionDto("v1", "t1", 1, "DRAFT", null, null,
                        false, 1, 1, List.of(), List.of(), true)));

        service().replaceItems(actor, "t1", "v1",
                List.of(new TemplateItemRequest("cat-1", ITEM_VERSION.toString(), true, 0)));

        verify(repository).replaceItems("v1",
                List.of(new TemplateItemRequest("cat-1", ITEM_VERSION.toString(), true, 0)));
    }

    @Test
    void replaceItemsAggregatesEveryIneligibleItem() {
        CurrentUser actor = admin(UUID.randomUUID().toString());
        String retired = UUID.randomUUID().toString();
        String tenantOwned = UUID.randomUUID().toString();
        when(repository.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "t1", 1, "DRAFT", null, null, false)));
        when(masterContent.publishedItem(actor, UUID.fromString(retired)))
                .thenThrow(ApiException.notFound());
        when(masterContent.publishedItem(actor, UUID.fromString(tenantOwned)))
                .thenReturn(publishedItem(UUID.fromString(tenantOwned), ORG_A));

        ApiException error = assertThrows(ApiException.class, () -> service().replaceItems(
                actor, "t1", "v1", List.of(
                        new TemplateItemRequest("cat-1", retired, true, 0),
                        new TemplateItemRequest("cat-1", tenantOwned, true, 1),
                        new TemplateItemRequest("cat-1", " ", true, 2),
                        new TemplateItemRequest("cat-1", "not-a-uuid", true, 3))));

        assertEquals("TEMPLATE_ITEMS_INVALID", error.code());
        assertEquals(422, error.status().value());
        assertEquals(List.of("TEMPLATE_ITEM_RETIRED", "TEMPLATE_ITEM_TENANT_SCOPED",
                        "TEMPLATE_ITEM_VERSION_REQUIRED", "TEMPLATE_ITEM_RETIRED"),
                error.issues().stream().map(com.truereport.shared.error.FieldIssue::code).toList());
        assertEquals(List.of("items[0].itemVersionId", "items[1].itemVersionId",
                        "items[2].itemVersionId", "items[3].itemVersionId"),
                error.issues().stream().map(com.truereport.shared.error.FieldIssue::field).toList());
        Mockito.verify(repository, Mockito.never()).replaceItems(any(), any());
    }

    @Test
    void publishRejectsIneligibleExecutableItemBeforePublishing() {
        CurrentUser actor = admin(UUID.randomUUID().toString());
        String itemVersion = UUID.randomUUID().toString();
        when(repository.findById("t1")).thenReturn(Optional.of(summary("t1", "ACTIVE", "ver-1")));
        when(repository.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "t1", 2, "DRAFT", null, null, false)));
        when(repository.countCategories("v1")).thenReturn(1);
        when(repository.categories("v1")).thenReturn(List.of(
                category(true, includedItem(itemVersion))));
        when(masterContent.publishedItem(actor, UUID.fromString(itemVersion)))
                .thenThrow(ApiException.notFound());

        ApiException error = assertThrows(ApiException.class,
                () -> service().publish(actor, "t1", "v1"));

        assertEquals("TEMPLATE_ITEMS_INVALID", error.code());
        assertEquals("TEMPLATE_ITEM_RETIRED", error.issues().get(0).code());
        Mockito.verify(repository, Mockito.never()).updateVersionStatus(any(), any(), any());
    }

    // ------------------------------------------------- TPL1-02 governance (Q139)

    @Test
    void ownerPublishIsDirectAndKeepsTheTwoStatusAxesSeparate() {
        String tplId = UUID.randomUUID().toString();
        String verId = UUID.randomUUID().toString();
        String itemVersion = UUID.randomUUID().toString();
        CurrentUser owner = platformRole("OWNER");
        // Template axis is DRAFT while the version axis is DRAFT: publish gates on
        // the version axis only and writes the template axis as its outcome.
        when(repository.findById(tplId)).thenReturn(Optional.of(summary(tplId, "DRAFT", null)));
        when(repository.findVersionRow(verId)).thenReturn(Optional.of(
                new VersionRow(verId, tplId, 1, "DRAFT", null, null, false)));
        when(repository.countCategories(verId)).thenReturn(1);
        when(repository.categories(verId)).thenReturn(List.of(
                category(true, includedItem(itemVersion))));
        when(masterContent.publishedItem(owner, UUID.fromString(itemVersion)))
                .thenReturn(publishedItem(UUID.fromString(itemVersion), null));
        when(repository.findPendingChangeRequest("TEMPLATE_VERSION", verId))
                .thenReturn(Optional.empty());

        service().publish(owner, tplId, verId);

        verify(repository).updateVersionStatus(verId, "PUBLISHED", owner.userId().toString());
        verify(repository).retirePriorPublishedVersions(tplId, verId);
        verify(repository).setCurrentPublishedVersion(tplId, verId);
        verify(repository).setTemplateStatus(tplId, "ACTIVE");
        Mockito.verify(repository, Mockito.never()).createPendingChangeRequest(
                any(), any(), any(), any(), any());
        Mockito.verify(repository, Mockito.never())
                .updateVersionStatus(verId, "PENDING_APPROVAL", null);
    }

    @Test
    void billingAndSupportCanNeverPublish() {
        for (String role : List.of("BILLING", "SUPPORT_RO")) {
            CurrentUser actor = platformRole(role);
            ApiException error = assertThrows(ApiException.class,
                    () -> service().publish(actor, "t1", "v1"));
            assertEquals(403, error.status().value(), role + " must be forbidden");
            Mockito.verifyNoInteractions(repository);
        }
    }

    @Test
    void publishTreatsExcludedCategoryItemsAsNonExecutable() {
        CurrentUser actor = admin(UUID.randomUUID().toString());
        when(repository.findById("t1")).thenReturn(Optional.of(summary("t1", "ACTIVE", "ver-1")));
        when(repository.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "t1", 2, "DRAFT", null, null, false)));
        when(repository.countCategories("v1")).thenReturn(1);
        when(repository.categories("v1")).thenReturn(List.of(
                category(false, includedItem(UUID.randomUUID().toString()))));

        ApiException error = assertThrows(ApiException.class,
                () -> service().publish(actor, "t1", "v1"));

        assertEquals("TEMPLATE_ITEMS_REQUIRED", error.code(),
                "an item in an excluded category is not execution content");

        when(repository.categories("v1")).thenReturn(List.of(
                category(true, new TemplateItemDto("ti-1", "item-1",
                        UUID.randomUUID().toString(), "BRK-01", "Brake", "cat-1", 0, false,
                        "PUBLISHED", Map.of()))));
        ApiException excludedItem = assertThrows(ApiException.class,
                () -> service().publish(actor, "t1", "v1"));
        assertEquals("TEMPLATE_ITEMS_REQUIRED", excludedItem.code(),
                "an excluded item is not execution content");
    }

    @Test
    void approveRevalidatesItemEligibility() {
        CurrentUser actor = admin(UUID.randomUUID().toString());
        String itemVersion = UUID.randomUUID().toString();
        when(repository.findById("t1")).thenReturn(Optional.of(summary("t1", "PENDING_APPROVAL", "ver-1")));
        when(repository.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "t1", 2, "PENDING_APPROVAL", null, null, false)));
        when(repository.findPendingChangeRequest("TEMPLATE_VERSION", "v1")).thenReturn(Optional.of(
                new ChangeRequestDto("cr-1", "TEMPLATE_VERSION", "v1", "PUBLISH", "PENDING",
                        UUID.randomUUID().toString())));
        when(repository.categories("v1")).thenReturn(List.of(
                category(true, includedItem(itemVersion))));
        when(masterContent.publishedItem(actor, UUID.fromString(itemVersion)))
                .thenThrow(ApiException.notFound());

        ApiException error = assertThrows(ApiException.class,
                () -> service().approve(actor, "t1", "v1"));

        assertEquals("TEMPLATE_ITEMS_INVALID", error.code());
        Mockito.verify(repository, Mockito.never())
                .updateVersionStatus(any(), any(), any());
    }

    @Test
    void retireDelegatesAndBlocksDoubleRetire() {
        String id = UUID.randomUUID().toString();
        CurrentUser actor = admin(UUID.randomUUID().toString());
        when(repository.findById(id))
                .thenReturn(Optional.of(summary(id, "ACTIVE", "ver-1")))
                .thenReturn(Optional.of(summary(id, "RETIRED", null)));

        TemplateSummaryDto first = service().retire(actor, id);
        assertEquals("RETIRED", first.status());
        verify(repository).retireTemplate(id, actor.userId().toString());

        ApiException second = assertThrows(ApiException.class, () -> service().retire(actor, id));
        assertEquals("TEMPLATE_RETIRED", second.code());
    }
}
