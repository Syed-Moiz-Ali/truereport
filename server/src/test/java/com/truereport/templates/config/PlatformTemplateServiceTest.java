package com.truereport.templates.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.TranslationReviewGate;
import com.truereport.shared.outbox.OutboxService;
import com.truereport.shared.security.CurrentUser;
import com.truereport.templates.config.PlatformTemplateDtos.ChangeRequestDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateItemDto;
import com.truereport.templates.config.PlatformTemplateDtos.TemplateSummaryDto;
import com.truereport.templates.config.PlatformTemplateDtos.UpdateTemplateRequest;
import com.truereport.templates.config.TemplateRepository.VersionRow;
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
 * Unit tests for maker-checker approval, retired guards, and prior-version retirement
 * on Platform templates.
 */
class PlatformTemplateServiceTest {

    private final TemplateRepository repository = mock(TemplateRepository.class);
    private final FieldAuditService audit = mock(FieldAuditService.class);
    private final OutboxService outbox = mock(OutboxService.class);
    private final TranslationGate translationGate = mock(TranslationGate.class);
    private final DynamicContentTranslations translations = mock(DynamicContentTranslations.class);
    private final ContentAuthoring authoring = mock(ContentAuthoring.class);
    private final TranslationReviewGate reviewGate = mock(TranslationReviewGate.class);

    private PlatformTemplateService service() {
        return new PlatformTemplateService(
                repository, audit, outbox, new ObjectMapper(),
                translationGate, translations, authoring, reviewGate);
    }

    private static CurrentUser admin(String id) {
        return new CurrentUser(UUID.fromString(id), "admin@truereport.test", "PLATFORM_ADMIN", null, null);
    }

    private static TemplateSummaryDto summary(String id, String status, String publishedVersionId) {
        return new TemplateSummaryDto(
                id, "TPL-" + id, "Full Inspection", "Desc", status,
                publishedVersionId, 1, 1, List.of(), List.of(),
                Map.of());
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
                new VersionRow("ver-2", id, 2, "PENDING_APPROVAL", null, null)));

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
                new VersionRow(verId, tplId, 2, "PENDING_APPROVAL", null, null)));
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
        verify(outbox).publish(eq("TEMPLATE"), eq(tplId), eq("TEMPLATE_PUBLISHED"), any());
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
