package com.truereport.masterdata;

import com.truereport.masterdata.api.CatalogItemRequest;
import com.truereport.masterdata.api.DropdownDto;
import com.truereport.masterdata.api.DropdownValueDto;
import com.truereport.masterdata.api.EquipmentDto;
import com.truereport.masterdata.api.ReasonDto;
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.PlatformPermission;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.fieldMap;
import static com.truereport.masterdata.MasterContentSupport.notBlank;

/**
 * ARCH-01 (spec C §19 "EquipmentRefs" + "ReasonCodes"): the reference
 * catalogues (reasons, equipment, dropdowns) and the legacy localized-content
 * text store they still write, extracted verbatim from
 * {@link MasterContentService}. The two spec services are one class because
 * each is only a handful of methods today - split further when one grows.
 */
@Service
public class MasterTaxonomyService {

    private static final String REASON = "REASON";
    private static final String EQUIPMENT = "EQUIPMENT";
    private static final String DROPDOWN = "DROPDOWN";
    private static final String DROPDOWN_VALUE = "DROPDOWN_VALUE";

    private final LocalizedContentRepository localized;
    private final PlatformReasonRepository reasons;
    private final PlatformEquipmentRepository equipment;
    private final PlatformDropdownRepository dropdowns;
    private final PlatformDropdownValueRepository dropdownValues;
    private final ContentLocalizer localizer;
    private final RequestLanguageContext languageContext;
    private final ContentAuthoring authoring;
    private final FieldAuditService auditService;

    public MasterTaxonomyService(LocalizedContentRepository localized,
                                 PlatformReasonRepository reasons,
                                 PlatformEquipmentRepository equipment,
                                 PlatformDropdownRepository dropdowns,
                                 PlatformDropdownValueRepository dropdownValues,
                                 ContentLocalizer localizer,
                                 RequestLanguageContext languageContext,
                                 ContentAuthoring authoring,
                                 FieldAuditService auditService) {
        this.localized = localized;
        this.reasons = reasons;
        this.equipment = equipment;
        this.dropdowns = dropdowns;
        this.dropdownValues = dropdownValues;
        this.localizer = localizer;
        this.languageContext = languageContext;
        this.authoring = authoring;
        this.auditService = auditService;
    }

    @Transactional(readOnly = true)
    public List<ReasonDto> listReasons() {
        List<ReasonDto> dtos = reasons.findAllByOrderBySortOrderAsc().stream().map(reason ->
                new ReasonDto(reason.getId(), reason.getCode(), reason.getStatus(),
                        reason.getSortOrder(), text(REASON, reason.getId(), "en", "label"),
                        "", null)).toList();
        return localizer.reasons(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public ReasonDto createReason(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "RSN", request.labelEn());
        if (reasons.findByCode(code).isPresent()) {
            throw ApiException.conflict("REASON_EXISTS", "Reason code already exists");
        }
        PlatformReason reason = reasons.save(new PlatformReason(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(REASON, reason.getId(), "en", "label", request.labelEn());
        authoring.publish("REASON", reason.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_REASON_CREATED", "REASON", reason.getId(),
                Map.of("code", reason.getCode()));
        return new ReasonDto(reason.getId(), reason.getCode(), reason.getStatus(),
                reason.getSortOrder(), request.labelEn(), "", null);
    }

    @Transactional(readOnly = true)
    public List<EquipmentDto> listEquipment() {
        List<EquipmentDto> dtos = equipment.findAllByOrderBySortOrderAsc().stream()
                .map(this::equipmentDto).toList();
        return localizer.equipment(dtos, languageContext.activeLanguage());
    }

    @Transactional(readOnly = true)
    public List<EquipmentDto> listEquipmentByIds(Collection<UUID> ids) {
        if (ids == null || ids.isEmpty()) {
            return List.of();
        }
        List<EquipmentDto> dtos = equipment.findAllById(ids).stream()
                .sorted(Comparator.comparingInt(PlatformEquipment::getSortOrder))
                .map(this::equipmentDto)
                .toList();
        return localizer.equipment(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public EquipmentDto createEquipment(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "EQP", request.labelEn());
        PlatformEquipment item = equipment.save(new PlatformEquipment(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(EQUIPMENT, item.getId(), "en", "label", request.labelEn());
        authoring.publish("EQUIPMENT", item.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_EQUIPMENT_CREATED", "EQUIPMENT", item.getId(),
                Map.of("code", item.getCode()));
        return new EquipmentDto(item.getId(), item.getCode(), item.getStatus(),
                item.getSortOrder(), request.labelEn(), "", null);
    }

    @Transactional(readOnly = true)
    public List<DropdownDto> listDropdowns() {
        List<DropdownDto> dtos = dropdowns.findAllByOrderBySortOrderAsc().stream()
                .map(dropdown -> new DropdownDto(
                        dropdown.getId(), dropdown.getCode(), dropdown.getStatus(),
                        dropdown.getSortOrder(),
                        text(DROPDOWN, dropdown.getId(), "en", "label"), "",
                        dropdownValues.findByDropdownIdOrderBySortOrderAsc(dropdown.getId())
                                .stream()
                                .map(value -> new DropdownValueDto(value.getId(),
                                        value.getCode(), value.getStatus(),
                                        value.getSortOrder(),
                                        text(DROPDOWN_VALUE, value.getId(), "en", "label"),
                                        "", null))
                                .toList(),
                        null))
                .toList();
        return localizer.dropdowns(dtos, languageContext.activeLanguage());
    }

    @Transactional
    public DropdownDto createDropdown(CurrentUser actor, CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        String code = codeOrGenerate(request.code(), "DRP", request.labelEn());
        PlatformDropdown dropdown = dropdowns.save(new PlatformDropdown(code,
                request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(DROPDOWN, dropdown.getId(), "en", "label", request.labelEn());
        authoring.publish("DROPDOWN", dropdown.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_DROPDOWN_CREATED", "DROPDOWN", dropdown.getId(),
                Map.of("code", dropdown.getCode()));
        return new DropdownDto(dropdown.getId(), dropdown.getCode(), dropdown.getStatus(),
                dropdown.getSortOrder(), request.labelEn(), "", List.of(), null);
    }

    @Transactional
    public DropdownValueDto addDropdownValue(CurrentUser actor, UUID dropdownId,
                                             CatalogItemRequest request) {
        actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
        PlatformDropdown dropdown = dropdowns.findById(dropdownId).orElseThrow(ApiException::notFound);
        String code = codeOrGenerate(request.code(), "VAL", request.labelEn());
        PlatformDropdownValue value = dropdownValues.save(new PlatformDropdownValue(dropdown.getId(),
                code, request.sortOrder() == null ? 0 : request.sortOrder()));
        putText(DROPDOWN_VALUE, value.getId(), "en", "label", request.labelEn());
        authoring.publish("DROPDOWN_VALUE", value.getId().toString(),
                fieldMap("label", request.labelEn()));
        audit(actor, "MASTER_DROPDOWN_VALUE_CREATED", "DROPDOWN_VALUE", value.getId(),
                Map.of("dropdownCode", dropdown.getCode(), "code", value.getCode()));
        return new DropdownValueDto(value.getId(), value.getCode(), value.getStatus(),
                value.getSortOrder(), request.labelEn(), "", null);
    }

    private static String codeOrGenerate(String code, String prefix, String label) {
        return notBlank(code) ? code.trim() : GeneratedMasterCodes.generate(prefix, label);
    }

    private void putText(String entityType, UUID entityId, String locale, String field, String value) {
        // M2-03: taxonomy rows live in platform_* tables now, but their text is
        // still written to the legacy localized_content store until M4.
        String safe = value == null ? "" : value;
        LocalizedContent existing = localized
                .findByEntityTypeAndEntityIdAndLocaleAndFieldKey(entityType, entityId, locale, field)
                .orElse(null);
        if (existing == null) {
            localized.save(new LocalizedContent(entityType, entityId, locale, field, safe));
        } else {
            existing.setTextValue(safe);
            localized.save(existing);
        }
    }

    private String text(String entityType, UUID entityId, String locale, String field) {
        return localized
                .findByEntityTypeAndEntityIdAndLocaleAndFieldKey(entityType, entityId, locale, field)
                .map(LocalizedContent::getTextValue).orElse("");
    }

    private EquipmentDto equipmentDto(PlatformEquipment item) {
        return new EquipmentDto(item.getId(), item.getCode(), item.getStatus(), item.getSortOrder(),
                text(EQUIPMENT, item.getId(), "en", "label"),
                "", null);
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
