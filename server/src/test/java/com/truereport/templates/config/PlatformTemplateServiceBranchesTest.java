package com.truereport.templates.config;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.TranslationReviewGate;
import com.truereport.shared.i18n.TranslationReviewRequiredException;
import com.truereport.shared.security.CurrentUser;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.CreateTemplateRequest;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateCategoryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateVersionDto;
import com.truereport.templates.config.PlatformTemplateDtos.UpdateTemplateRequest;
import com.truereport.templates.config.TemplateRepository.VersionRow;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * FULLTEST F2 (templates/config): PlatformTemplateService branches the
 * HTTP suite misses — list delegates, version lookup/mismatch, create
 * validation and duplicate code, update description retention/clearing,
 * draft creation numbering and item copying, immutable-version guards,
 * the publish guard ladder incl. aggregated translation issues and JSON
 * failure, approve, and reject. Repository and gate collaborators are
 * doubles.
 */
class PlatformTemplateServiceBranchesTest {

    private TemplateRepository templates;
    private FieldAuditService audit;
    private TranslationGate translationGate;
    private DynamicContentTranslations translations;
    private ContentAuthoring authoring;
    private TranslationReviewGate reviewGate;
    private MasterContentService masterContent;
    private CurrentUser actor;
    private PlatformTemplateService service;

    private static final UUID ACTOR_ID = UUID.randomUUID();
    private static final String ITEM_VERSION = UUID.randomUUID().toString();

    private static TemplateSummaryDto summary(String id, String name, String description, String status) {
        return new TemplateSummaryDto(id, "STD", name, description, status, null, 1, 1,
                List.of(), List.of(), Map.of(), null, null, null);
    }

    private static VersionRow versionRow(String status) {
        return new VersionRow("v1", "t1", 2, status, null, null, false);
    }

    private static TemplateVersionDto versionDto(String status) {
        return new TemplateVersionDto("v1", "t1", 2, status, null, null, false, 1, 1, List.of());
    }

    private static ChangeRequestDto publishRequest(String proposedBy) {
        return new ChangeRequestDto("cr-1", "TEMPLATE_VERSION", "v1", "PUBLISH", "PENDING", proposedBy);
    }

    private static TemplateItemDto itemDto(String itemVersionId) {
        return new TemplateItemDto("ti1", "i1", itemVersionId, "BRK-01", "Brake", "c1", 0, true, "ACTIVE", Map.of());
    }

    @BeforeEach
    void setUp() {
        templates = Mockito.mock(TemplateRepository.class);
        audit = Mockito.mock(FieldAuditService.class);
        translationGate = Mockito.mock(TranslationGate.class);
        translations = Mockito.mock(DynamicContentTranslations.class);
        authoring = Mockito.mock(ContentAuthoring.class);
        reviewGate = Mockito.mock(TranslationReviewGate.class);
        actor = Mockito.mock(CurrentUser.class);
        Mockito.when(actor.userId()).thenReturn(ACTOR_ID);
        Mockito.when(translationGate.overlayIssues(anyString(), anyString(), any())).thenReturn(List.of());
        Mockito.when(reviewGate.canonicalIssues(anyString(), any())).thenReturn(List.of());
        masterContent = Mockito.mock(MasterContentService.class);
        Mockito.when(masterContent.publishedItem(Mockito.<CurrentUser>any(),
                Mockito.<UUID>any())).thenAnswer(invocation ->
                new PublishedItemDto(UUID.randomUUID(), invocation.getArgument(1), "BRK-01",
                        UUID.randomUUID(), "Brakes", "Brakes AR", "Brake pads", "",
                        "Brake pads", "", false, null, null));
        service = new PlatformTemplateService(templates, audit, new ObjectMapper(), translationGate,
                translations, authoring, reviewGate, masterContent);
    }

    @Test
    void listOverloadsDelegateToRepository() {
        Mockito.when(templates.findAll(false)).thenReturn(List.of());
        Mockito.when(templates.findAll(true)).thenReturn(List.of());
        service.list();
        service.list(true);
        Mockito.verify(templates).findAll(false);
        Mockito.verify(templates).findAll(true);
    }

    @Test
    void versionLookupHappyAndMissing() {
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("DRAFT")));
        Mockito.when(templates.findVersion("t1", "v1")).thenReturn(Optional.of(versionDto("DRAFT")));
        assertEquals("DRAFT", service.version("t1", "v1").status());

        Mockito.when(templates.findVersion("t1", "v1")).thenReturn(Optional.empty());
        ApiException error = assertThrows(ApiException.class, () -> service.version("t1", "v1"));
        assertEquals("TEMPLATE_NOT_FOUND", error.code());
    }

    @Test
    void versionFromAnotherTemplateIsNotFound() {
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(
                new VersionRow("v1", "other-template", 2, "DRAFT", null, null, false)));
        ApiException error = assertThrows(ApiException.class, () -> service.version("t1", "v1"));
        assertEquals("TEMPLATE_NOT_FOUND", error.code());
        Mockito.verify(templates, Mockito.never()).findVersion(anyString(), anyString());
    }

    @Test
    void createRejectsBlankCodeOrName() {
        ApiException blankCode = assertThrows(ApiException.class,
                () -> service.create(actor, new CreateTemplateRequest(" ", "Name", null, null)));
        assertEquals("TEMPLATE_INVALID", blankCode.code());
        ApiException blankName = assertThrows(ApiException.class,
                () -> service.create(actor, new CreateTemplateRequest("STD", null, null, null)));
        assertEquals("TEMPLATE_INVALID", blankName.code());
        Mockito.verify(templates, Mockito.never()).insertTemplate(anyString(), anyString(), any(), any());
    }

    @Test
    void createDuplicateCodeConflicts() {
        Mockito.when(templates.codeExists("STD")).thenReturn(true);
        ApiException error = assertThrows(ApiException.class,
                () -> service.create(actor, new CreateTemplateRequest(" STD ", "Name", null, null)));
        assertEquals("TEMPLATE_CODE_EXISTS", error.code());
    }

    @Test
    void createHappyPathDraftsPublishesAndAudits() {
        Mockito.when(templates.codeExists("STD")).thenReturn(false);
        Mockito.when(templates.insertTemplate(eq("STD"), eq("Standard"), eq("Desc"), any())).thenReturn("t-new");
        Mockito.when(templates.insertVersion("t-new", 1, "DRAFT")).thenReturn("v-new");
        Mockito.when(templates.findById("t-new")).thenReturn(Optional.of(summary("t-new", "Standard", "Desc", "DRAFT")));

        var created = service.create(actor, new CreateTemplateRequest(" STD ", " Standard ", " Desc ", null));
        assertEquals("t-new", created.id());
        Mockito.verify(translationGate).requireNewContentAllowed("Template");

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, String>> fields = ArgumentCaptor.forClass(Map.class);
        Mockito.verify(authoring).publish(eq("TEMPLATE"), eq("t-new"), fields.capture());
        assertEquals(Map.of("name", "Standard", "description", "Desc"), fields.getValue());
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_CREATED"), eq("TEMPLATE"), eq("t-new"),
                isNull(), eq(Map.of("code", "STD", "name", "Standard", "draftVersionId", "v-new")), isNull(), isNull());
    }

    @Test
    void updateKeepsStoredDescriptionWhenRequestOmitsIt() {
        Mockito.when(templates.findById("t1"))
                .thenReturn(Optional.of(summary("t1", "Old", "Old desc", "ACTIVE")),
                        Optional.of(summary("t1", "New", "Old desc", "ACTIVE")));

        var updated = service.update(actor, "t1", new UpdateTemplateRequest(" New ", null, null));
        assertEquals("New", updated.name());
        Mockito.verify(templates).updateTemplate("t1", "New", "Old desc", Map.of());

        @SuppressWarnings("unchecked")
        ArgumentCaptor<Map<String, String>> fields = ArgumentCaptor.forClass(Map.class);
        Mockito.verify(authoring).publish(eq("TEMPLATE"), eq("t1"), fields.capture());
        assertEquals(Map.of("name", "New", "description", "Old desc"), fields.getValue());
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_UPDATED"), eq("TEMPLATE"), eq("t1"),
                eq(Map.of("name", "Old")), eq(Map.of("name", "New")), isNull(), isNull());
    }

    @Test
    void updateBlankDescriptionTrimsToNull() {
        Mockito.when(templates.findById("t1"))
                .thenReturn(Optional.of(summary("t1", "Old", "Old desc", "ACTIVE")));
        service.update(actor, "t1", new UpdateTemplateRequest(null, "   ", null));
        Mockito.verify(templates).updateTemplate(eq("t1"), isNull(), isNull(), eq(Map.of()));
    }

    @Test
    void createDraftWithoutLatestStartsAtVersionOneWithoutCopying() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "ACTIVE")));
        Mockito.when(templates.findLatestVersion("t1")).thenReturn(Optional.empty());
        Mockito.when(templates.insertVersion("t1", 1, "DRAFT")).thenReturn("v-new");

        service.createDraft(actor, "t1");
        Mockito.verify(templates).insertVersion("t1", 1, "DRAFT");
        Mockito.verify(templates, Mockito.never()).copyItems(anyString(), anyString());
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_DRAFT_CREATED"), eq("TEMPLATE_VERSION"),
                eq("v-new"), isNull(), eq(Map.of("templateId", "t1", "versionNo", 1)), isNull(), isNull());
    }

    @Test
    void createDraftFromPublishedCopiesItemsAndIncrements() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "ACTIVE")));
        Mockito.when(templates.findLatestVersion("t1")).thenReturn(Optional.of(versionRow("PUBLISHED")));
        Mockito.when(templates.insertVersion("t1", 3, "DRAFT")).thenReturn("v3");

        service.createDraft(actor, "t1");
        Mockito.verify(templates).insertVersion("t1", 3, "DRAFT");
        Mockito.verify(templates).copyItems("v1", "v3");
    }

    @Test
    void replaceCategoriesAndItemsRequireDraftVersion() {
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("PUBLISHED")));
        ApiException categories = assertThrows(ApiException.class,
                () -> service.replaceCategories(actor, "t1", "v1", List.of()));
        assertEquals("VERSION_IMMUTABLE", categories.code());
        ApiException items = assertThrows(ApiException.class,
                () -> service.replaceItems(actor, "t1", "v1", List.of()));
        assertEquals("VERSION_IMMUTABLE", items.code());
    }

    private void stubPublishableDraft() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "DRAFT")));
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("DRAFT")));
        Mockito.when(templates.countCategories("v1")).thenReturn(1);
        Mockito.when(templates.items("v1")).thenReturn(List.of(itemDto(ITEM_VERSION), itemDto(null)));
        Mockito.when(templates.categories("v1")).thenReturn(List.of(new TemplateCategoryDto(
                "c1", "BRK", "Brakes", 0, 1, 1, true, List.of(itemDto(ITEM_VERSION)), Map.of())));
    }

    @Test
    void publishNonDraftIsImmutable() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "ACTIVE")));
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("PUBLISHED")));
        ApiException error = assertThrows(ApiException.class, () -> service.publish(actor, "t1", "v1"));
        assertEquals("VERSION_IMMUTABLE", error.code());
    }

    @Test
    void publishEmptyTemplateIsRejected() {
        stubPublishableDraft();
        Mockito.when(templates.countCategories("v1")).thenReturn(0);
        ApiException error = assertThrows(ApiException.class, () -> service.publish(actor, "t1", "v1"));
        assertEquals("TEMPLATE_ITEMS_REQUIRED", error.code());

        Mockito.when(templates.countCategories("v1")).thenReturn(1);
        Mockito.when(templates.categories("v1")).thenReturn(List.of());
        ApiException noItems = assertThrows(ApiException.class, () -> service.publish(actor, "t1", "v1"));
        assertEquals("TEMPLATE_ITEMS_REQUIRED", noItems.code());
    }

    @Test
    void publishWithoutSourceNameIsRejected() {
        stubPublishableDraft();
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", " ", null, "DRAFT")));
        ApiException error = assertThrows(ApiException.class, () -> service.publish(actor, "t1", "v1"));
        assertEquals("TEMPLATE_NAME_REQUIRED", error.code());
    }

    @Test
    void publishAggregatesTemplateAndItemTranslationIssues() {
        stubPublishableDraft();
        var templateIssue = new TranslationReviewRequiredException.Issue(
                "TEMPLATE", "t1", "name", "es", "MISSING");
        var itemIssue = new TranslationReviewRequiredException.Issue(
                "ITEM", ITEM_VERSION, "label", "es", "STALE");
        Mockito.when(translationGate.overlayIssues("TEMPLATE", "t1", List.of("name", "description")))
                .thenReturn(List.of(templateIssue));
        Mockito.when(reviewGate.canonicalIssues("ITEM", List.of(ITEM_VERSION)))
                .thenReturn(List.of(itemIssue));

        TranslationReviewRequiredException error = assertThrows(TranslationReviewRequiredException.class,
                () -> service.publish(actor, "t1", "v1"));
        assertEquals(List.of(templateIssue, itemIssue), error.issues(),
                "template and item blockers arrive in one response");
    }

    @Test
    void publishWithPendingChangeRequestConflicts() {
        stubPublishableDraft();
        Mockito.when(templates.findPendingChangeRequest("TEMPLATE_VERSION", "v1"))
                .thenReturn(Optional.of(publishRequest(ACTOR_ID.toString())));

        ApiException error = assertThrows(ApiException.class, () -> service.publish(actor, "t1", "v1"));
        assertEquals("CHANGE_REQUEST_EXISTS", error.code());
        Mockito.verify(templates, Mockito.never()).createPendingChangeRequest(anyString(), anyString(),
                anyString(), anyString(), anyString());
    }

    @Test
    void publishHappyPathCreatesPendingRequest() {
        stubPublishableDraft();
        Mockito.when(templates.findPendingChangeRequest("TEMPLATE_VERSION", "v1")).thenReturn(Optional.empty());
        Mockito.when(templates.createPendingChangeRequest(eq("TEMPLATE_VERSION"), eq("v1"), eq("PUBLISH"),
                anyString(), eq(ACTOR_ID.toString()))).thenReturn("cr-1");

        service.publish(actor, "t1", "v1");

        ArgumentCaptor<String> payload = ArgumentCaptor.forClass(String.class);
        Mockito.verify(templates).createPendingChangeRequest(eq("TEMPLATE_VERSION"), eq("v1"), eq("PUBLISH"),
                payload.capture(), eq(ACTOR_ID.toString()));
        assertTrue(payload.getValue().contains(ACTOR_ID.toString()));
        assertTrue(payload.getValue().contains("\"t1\""));
        assertTrue(payload.getValue().contains("\"v1\""));
        Mockito.verify(templates).updateVersionStatus(eq("v1"), eq("PENDING_APPROVAL"), isNull());
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_PUBLISH_REQUESTED"), eq("TEMPLATE_VERSION"),
                eq("v1"), eq(Map.of("status", "DRAFT")),
                eq(Map.of("status", "PENDING_APPROVAL", "changeRequestId", "cr-1")), isNull(), isNull());
    }

    @Test
    void publishPayloadSerializationFailureIsContained() throws Exception {
        ObjectMapper broken = Mockito.mock(ObjectMapper.class);
        Mockito.when(broken.writeValueAsString(any())).thenThrow(new JsonProcessingException("boom") {
        });
        PlatformTemplateService failing = new PlatformTemplateService(templates, audit, broken,
                translationGate, translations, authoring, reviewGate, masterContent);
        stubPublishableDraft();

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> failing.publish(actor, "t1", "v1"));
        assertTrue(error.getMessage().contains("Unable to serialize change request payload"));
    }

    @Test
    void approveHappyPathPublishesAndRetiresPriorVersions() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "PENDING_APPROVAL")));
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("PENDING_APPROVAL")));
        Mockito.when(templates.findPendingChangeRequest("TEMPLATE_VERSION", "v1"))
                .thenReturn(Optional.of(publishRequest(UUID.randomUUID().toString())));
        Mockito.when(templates.items("v1")).thenReturn(List.of(itemDto("iv1")));

        service.approve(actor, "t1", "v1");

        Mockito.verify(templates).updateVersionStatus("v1", "PUBLISHED", ACTOR_ID.toString());
        Mockito.verify(templates).retirePriorPublishedVersions("t1", "v1");
        Mockito.verify(templates).setCurrentPublishedVersion("t1", "v1");
        Mockito.verify(templates).setTemplateStatus("t1", "ACTIVE");
        Mockito.verify(templates).approveChangeRequest("cr-1", ACTOR_ID.toString());
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_PUBLISHED"), eq("TEMPLATE_VERSION"), eq("v1"),
                eq(Map.of("status", "PENDING_APPROVAL")),
                eq(Map.of("status", "PUBLISHED", "templateId", "t1", "versionId", "v1")), isNull(), isNull());
    }

    @Test
    void rejectReturnsVersionToDraftWithReason() {
        Mockito.when(templates.findById("t1")).thenReturn(Optional.of(summary("t1", "Std", null, "PENDING_APPROVAL")));
        Mockito.when(templates.findVersionRow("v1")).thenReturn(Optional.of(versionRow("PENDING_APPROVAL")));
        Mockito.when(templates.findPendingChangeRequest("TEMPLATE_VERSION", "v1"))
                .thenReturn(Optional.of(publishRequest(UUID.randomUUID().toString())));

        service.reject(actor, "t1", "v1", "needs work");

        Mockito.verify(templates).updateVersionStatus(eq("v1"), eq("DRAFT"), isNull());
        Mockito.verify(templates).rejectChangeRequest("cr-1", ACTOR_ID.toString(), "needs work");
        Mockito.verify(audit).record(eq(actor), eq("TEMPLATE_PUBLISH_REJECTED"), eq("TEMPLATE_VERSION"),
                eq("v1"), eq(Map.of("status", "PENDING_APPROVAL")), eq(Map.of("status", "DRAFT")),
                eq("needs work"), isNull());
    }
}
