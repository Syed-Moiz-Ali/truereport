package com.truereport.masterdata;

import com.truereport.localization.TranslationFieldRegistry;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.config.ItemConfigRepository;
import com.truereport.masterdata.config.MasterContentOwnership;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.masterdata.config.PlatformContentStore.VersionRow;
import com.truereport.masterdata.config.PlatformItemService;
import com.truereport.masterdata.config.PlatformMasterDtos.IssueFieldDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.security.CurrentUser;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.notBlank;

/**
 * ARCH-01 (spec C §19 "PublicationValidation"): the item publish gate,
 * extracted verbatim from {@link MasterContentService}.
 */
@Service
public class MasterPublicationValidationService {

    private final PlatformContentStore content;
    private final TranslationGate translationGate;
    private final ItemConfigRepository itemConfig;
    private final PlatformItemService platformItemService;
    private final FieldAuditService auditService;

    public MasterPublicationValidationService(PlatformContentStore content,
                                              TranslationGate translationGate,
                                              ItemConfigRepository itemConfig,
                                              PlatformItemService platformItemService,
                                              FieldAuditService auditService) {
        this.content = content;
        this.translationGate = translationGate;
        this.itemConfig = itemConfig;
        this.platformItemService = platformItemService;
        this.auditService = auditService;
    }

    @Transactional
    public ItemVersionDto publish(CurrentUser actor, UUID itemId, UUID versionId) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        VersionRow version = content.requireDraft(itemId, versionId);
        requirePublishedTranslation(version);
        List<String> requiredFields = new java.util.ArrayList<>();
        if (notBlank(version.label())) {
            requiredFields.add("label");
        }
        if (notBlank(version.instruction())) {
            requiredFields.add("instruction");
        }
        if (notBlank(version.standardSpec())) {
            requiredFields.add("standardSpec");
        }
        // FIX.3/D-FF-04: aggregate ITEM + every ISSUE_FIELD blocker into one
        // 409 response instead of failing on the first group per attempt.
        java.util.List<com.truereport.shared.i18n.TranslationReviewRequiredException.Issue> issues =
                new java.util.ArrayList<>(
                        translationGate.overlayIssues("ITEM", versionId.toString(), requiredFields));
        for (IssueFieldDto field : itemConfig.issueFields(versionId.toString())) {
            if (field.id() != null && !field.id().isBlank()) {
                issues.addAll(translationGate.overlayIssues("ISSUE_FIELD", field.id(),
                        TranslationFieldRegistry.fieldsFor("ISSUE_FIELD")));
            }
        }
        if (!issues.isEmpty()) {
            throw new com.truereport.shared.i18n.TranslationReviewRequiredException(issues);
        }
        if (itemConfig.resultOptions(versionId.toString()).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RESULT_OPTIONS_REQUIRED",
                    "error.resultOptions.required", "At least one result option is required");
        }
        platformItemService.assertPublishable(itemId, versionId);
        content.publish(itemId, versionId, actor.userId());
        audit(actor, "MASTER_ITEM_PUBLISHED", "MASTER_ITEM", itemId,
                Map.of("version", Integer.toString(version.versionNo())));
        return content.itemVersionDto(versionId.toString());
    }

    private void requirePublishedTranslation(VersionRow version) {
        if (!notBlank(version.label()) || !notBlank(version.instruction())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TRANSLATION_REQUIRED",
                    "error.translation.required",
                    "The source-language label and instruction are required");
        }
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
