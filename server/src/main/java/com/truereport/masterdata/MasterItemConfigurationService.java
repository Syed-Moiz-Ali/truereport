package com.truereport.masterdata;

import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.RulesRequest;
import com.truereport.masterdata.api.TranslationRequest;
import com.truereport.masterdata.config.MasterContentOwnership;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.ItemRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.fieldMap;

/**
 * ARCH-01 (spec C §19 "ItemConfiguration"): version configuration writes and
 * the shared rules validator, extracted verbatim from
 * {@link MasterContentService}.
 *
 * <p>{@link #validateRules} has no {@code @Transactional} (it never had one as
 * a private helper); other services may call it inside their own transaction
 * without changing propagation.</p>
 */
@Service
public class MasterItemConfigurationService {

    private static final Set<String> RESULT_OPTIONS = Set.of(
            "NO_ISSUE_OBSERVED", "ATTENTION_RECOMMENDED", "DEFECT_FOUND",
            "NOT_CHECKED", "NOT_APPLICABLE", "COULD_NOT_VERIFY");
    private static final Set<String> NOTE_REQUIREMENTS = Set.of("NONE", "OPTIONAL", "REQUIRED");
    private static final Set<String> EVIDENCE_REQUIREMENTS = Set.of(
            "NONE", "OPTIONAL", "REQUIRED", "REQUIRED_MIN_N");

    private final PlatformContentStore content;
    private final PlatformReasonRepository reasons;
    private final PlatformEquipmentRepository equipment;
    private final FieldAuditService auditService;
    private final ContentAuthoring authoring;

    public MasterItemConfigurationService(PlatformContentStore content,
                                          PlatformReasonRepository reasons,
                                          PlatformEquipmentRepository equipment,
                                          FieldAuditService auditService,
                                          ContentAuthoring authoring) {
        this.content = content;
        this.reasons = reasons;
        this.equipment = equipment;
        this.auditService = auditService;
        this.authoring = authoring;
    }

    @Transactional
    public ItemVersionDto updateTranslation(CurrentUser actor, UUID itemId, UUID versionId,
                                            String locale, TranslationRequest request) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        if (item.organisationId() == null) {
            actor.requirePlatformPermission(PlatformPermission.TRANSLATION_WRITE);
        }
        content.requireDraft(itemId, versionId);
        content.updateTranslation(itemId, versionId, locale, request.label(), request.instruction());
        authoring.publish("ITEM", versionId.toString(),
                fieldMap("label", request.label(), "instruction", request.instruction()));
        audit(actor, "MASTER_TRANSLATION_UPDATED", "MASTER_ITEM_VERSION", versionId,
                Map.of("locale", locale));
        return content.itemVersionDto(versionId.toString());
    }

    @Transactional
    public ItemVersionDto updateRules(CurrentUser actor, UUID itemId, UUID versionId,
                                      RulesRequest request) {
        ItemRow item = content.item(itemId.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, item.organisationId());
        validateRules(request);
        content.updateRules(itemId, versionId, request.resultOptions(), request.severityPolicy(),
                request.applicability(), request.reasonCodes(), request.noteRequirement(),
                request.evidenceRequirement(), request.minPhotos() == null ? 0 : request.minPhotos(),
                request.equipmentIds(), request.guideImageId());
        audit(actor, "MASTER_ITEM_RULES_UPDATED", "MASTER_ITEM_VERSION", versionId, Map.of());
        return content.itemVersionDto(versionId.toString());
    }

    public void validateRules(RulesRequest request) {
        List<String> resultOptions = request.resultOptions() == null ? List.of() : request.resultOptions();
        for (String option : resultOptions) {
            if (!RESULT_OPTIONS.contains(option)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RESULT_OPTION_INVALID",
                        "error.resultOption.invalid", "Invalid result option");
            }
        }
        String note = request.noteRequirement() == null ? "OPTIONAL" : request.noteRequirement();
        String evidence = request.evidenceRequirement() == null ? "NONE" : request.evidenceRequirement();
        if (!NOTE_REQUIREMENTS.contains(note) || !EVIDENCE_REQUIREMENTS.contains(evidence)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "RULE_INVALID",
                    "error.rule.invalid", "Invalid note or evidence requirement");
        }
        for (String code : request.reasonCodes() == null ? List.<String>of() : request.reasonCodes()) {
            if (reasons.findByCode(code).isEmpty()) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "REASON_NOT_FOUND",
                        "error.reason.notFound", "Unknown reason code");
            }
        }
        for (UUID equipmentId : request.equipmentIds() == null
                ? List.<UUID>of() : request.equipmentIds()) {
            if (!equipment.existsById(equipmentId)) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "EQUIPMENT_NOT_FOUND",
                        "error.equipment.notFound", "Unknown equipment");
            }
        }
        if (request.guideImageId() != null
                && content.guideImage(request.guideImageId().toString()).isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "GUIDE_IMAGE_NOT_FOUND",
                    "error.guideImage.notFound", "Unknown guide image");
        }
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
