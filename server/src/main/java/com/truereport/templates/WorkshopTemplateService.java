package com.truereport.templates;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.ItemVersionDto;
import com.truereport.masterdata.api.PublishedItemDto;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.i18n.TranslationReviewGate;
import com.truereport.shared.jdbc.JdbcTime;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.shared.uuid.UuidBinaryConverter;
import com.truereport.shared.uuid.UuidV7;
import com.truereport.templates.api.TemplateCategoryRequest;
import com.truereport.templates.api.TemplateCategoryViewDto;
import com.truereport.templates.api.TemplateCreateRequest;
import com.truereport.templates.api.TemplateDetailDto;
import com.truereport.templates.api.TemplateDraftRequest;
import com.truereport.templates.api.TemplateItemRequest;
import com.truereport.templates.api.TemplateItemViewDto;
import com.truereport.templates.api.TemplateSummaryDto;
import com.truereport.templates.api.TemplateVersionOptionDto;
import com.truereport.templates.api.TemplateVersionSummaryDto;
import com.truereport.templates.api.TemplateVersionViewDto;
import com.truereport.templates.config.TemplateItemEligibility;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Service
public class WorkshopTemplateService {

    private static final String SCOPE_ORGANISATION = TemplateAvailability.ORGANISATION;
    private static final String SCOPE_WORKSHOP = TemplateAvailability.WORKSHOP;

    private final JdbcTemplate jdbc;
    private final MasterContentService masterContent;
    private final DynamicContentTranslations translations;
    private final FieldAuditService auditService;
    private final TranslationReviewGate reviewGate;
    private final RequestLanguageContext languageContext;
    private final TemplateStageStore stages;
    private final TemplateStageSettings stageSettings;

    public WorkshopTemplateService(JdbcTemplate jdbc,
                                   MasterContentService masterContent,
                                   DynamicContentTranslations translations,
                                   FieldAuditService auditService,
                                   TranslationReviewGate reviewGate,
                                   RequestLanguageContext languageContext,
                                   TemplateStageStore stages,
                                   TemplateStageSettings stageSettings) {
        this.jdbc = jdbc;
        this.masterContent = masterContent;
        this.translations = translations;
        this.auditService = auditService;
        this.reviewGate = reviewGate;
        this.languageContext = languageContext;
        this.stages = stages;
        this.stageSettings = stageSettings;
    }

    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list(CurrentUser caller) {
        return list(caller, false);
    }

    /**
     * Branch management list (TPL2-01): the caller's own branch templates stay
     * listed in every status (they are the editable ones) while ORGANISATION
     * and PLATFORM rows follow the shared availability rule - active template
     * with a current published version - and PLATFORM rows only when asked.
     */
    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> list(CurrentUser caller, boolean includePlatform) {
        Owner owner = requireWorkshopAdmin(caller);
        return summaries(jdbc.query("""
                SELECT t.id, t.code, t.scope, t.workshop_id, t.name, t.description,
                       t.service_type, t.vehicle_type, t.status, t.current_published_version_id,
                       t.updated_at, t.source_template_id, t.source_template_version_id,
                       t.cloned_at
                FROM platform_templates t
                WHERE %s
                  AND (t.scope = 'WORKSHOP' OR %s)
                  AND (t.scope <> 'PLATFORM' OR ? = TRUE)
                ORDER BY CASE WHEN t.scope = 'PLATFORM' THEN 0
                              WHEN t.scope = 'ORGANISATION' THEN 1 ELSE 2 END,
                         t.updated_at DESC, t.code
                """.formatted(TemplateAvailability.OWNER_SQL,
                        TemplateAvailability.AVAILABLE_TEMPLATE_SQL),
                TEMPLATE_MAPPER, withOwner(owner, includePlatform)));
    }

    /** Organisation management list: the caller's own ORGANISATION templates, any status. */
    @Transactional(readOnly = true)
    public List<TemplateSummaryDto> listForOrg(CurrentUser caller) {
        Owner owner = requireOrgTemplateReader(caller);
        return summaries(jdbc.query("""
                SELECT t.id, t.code, t.scope, t.workshop_id, t.name, t.description,
                       t.service_type, t.vehicle_type, t.status, t.current_published_version_id,
                       t.updated_at, t.source_template_id, t.source_template_version_id,
                       t.cloned_at
                FROM platform_templates t
                WHERE t.scope = 'ORGANISATION' AND t.organisation_id = ?
                ORDER BY t.updated_at DESC, t.code
                """, TEMPLATE_MAPPER, UuidBinaryConverter.toBytes(owner.organisationId())));
    }

    private List<TemplateSummaryDto> summaries(List<TemplateRow> rows) {
        if (rows.isEmpty()) {
            return List.of();
        }
        Map<String, List<VersionRow>> versionsByTemplate =
                versionsByTemplateIds(rows.stream().map(TemplateRow::id).toList());
        List<String> countedVersionIds = new ArrayList<>();
        for (TemplateRow row : rows) {
            List<VersionRow> vList = versionsByTemplate.getOrDefault(row.id(), List.of());
            String versionId = row.currentPublishedVersionId() != null
                    ? row.currentPublishedVersionId()
                    : (vList.isEmpty() ? null : vList.get(0).id());
            if (versionId != null) {
                countedVersionIds.add(versionId);
            }
        }
        Map<String, Integer> itemCounts = itemCountsByVersionIds(countedVersionIds);
        return rows.stream().map(row -> {
            List<VersionRow> vList = versionsByTemplate.getOrDefault(row.id(), List.of());
            VersionRow current = findVersionInList(vList, row.currentPublishedVersionId());
            VersionRow counted = current != null ? current : (vList.isEmpty() ? null : vList.get(0));
            long itemCount = counted == null ? 0L : itemCounts.getOrDefault(counted.id(), 0);
            return new TemplateSummaryDto(
                    UUID.fromString(row.id()),
                    row.code(),
                    row.scope(),
                    row.name(),
                    defaultServiceType(row.serviceType()),
                    row.vehicleType(),
                    apiStatus(row.status()),
                    current == null ? null : current.versionNo(),
                    itemCount,
                    row.updatedAt() == null ? "" : row.updatedAt());
        }).toList();
    }

    @Transactional(readOnly = true)
    public TemplateDetailDto detail(CurrentUser caller, UUID templateId) {
        Owner owner = requireWorkshopAdmin(caller);
        return detail(owner, caller, templateId);
    }

    @Transactional(readOnly = true)
    public TemplateDetailDto detailForOrg(CurrentUser caller, UUID templateId) {
        Owner owner = requireOrgTemplateReader(caller);
        return detail(owner, caller, templateId);
    }

    private TemplateDetailDto detail(Owner owner, CurrentUser caller, UUID templateId) {
        TemplateRow template = requireReadableTemplate(owner, templateId.toString());
        return buildDetail(owner, template, caller.organisationId());
    }

    @Transactional
    public TemplateDetailDto create(CurrentUser caller, TemplateCreateRequest request) {
        return create(requireWorkshopAdmin(caller), caller, request);
    }

    /** Org admin creates an ORGANISATION-owned template; the scope is never a request field. */
    @Transactional
    public TemplateDetailDto createForOrg(CurrentUser caller, TemplateCreateRequest request) {
        return create(requireOrgTemplateManager(caller), caller, request);
    }

    private TemplateDetailDto create(Owner owner, CurrentUser caller, TemplateCreateRequest request) {
        String name = request.name().trim();
        assertUniqueName(owner, name, null);
        String templateId = UuidV7.generate().toString();
        String code = templateCode(owner, templateId);
        String serviceType = request.serviceType().trim();
        String vehicleType = trimToNull(request.vehicleType());
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, description, status, current_published_version_id,
                     scope, workshop_id, organisation_id, service_type, vehicle_type,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, ?, 'DRAFT', NULL, ?, ?, ?, ?, ?,
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, templateId, code, name, trimToNull(request.description()),
                owner.scope(), owner.workshopIdString(), ownerOrganisation(owner),
                serviceType, vehicleType);
        String versionId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, published_at, published_by,
                     created_at, updated_at)
                VALUES (?, ?, 1, 'DRAFT', NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, versionId, templateId);
        audit(caller, owner, "TEMPLATE_CREATED", UUID.fromString(templateId),
                Map.of("name", name));
        return detail(owner, caller, UUID.fromString(templateId));
    }

    @Transactional
    public TemplateDetailDto cloneTemplate(CurrentUser caller, UUID sourceTemplateId) {
        return cloneTemplate(requireWorkshopAdmin(caller), caller, sourceTemplateId);
    }

    /** Org admins clone a visible template into their own organisation's scope. */
    @Transactional
    public TemplateDetailDto cloneForOrg(CurrentUser caller, UUID sourceTemplateId) {
        return cloneTemplate(requireOrgTemplateManager(caller), caller, sourceTemplateId);
    }

    /**
     * TPL2-02: clones a readable template into the caller's own scope. The
     * target scope comes from the caller's role only - never from the
     * request - and the source must pass the single ownership predicate for
     * that target, so another tenant's template is a neutral 404 and a copy
     * can never land in a scope the caller does not own.
     *
     * <p>Only one version's pinned structure is copied (category rows and
     * item inclusion rows, with their {@code item_version_id} pins and
     * ordering); versions, change requests and historical data are not. The
     * copy starts as an independent DRAFT v1 with self-service disabled, and
     * records its provenance ({@code source_template_id},
     * {@code source_template_version_id}, {@code cloned_at}).</p>
     */
    private TemplateDetailDto cloneTemplate(Owner target, CurrentUser caller, UUID sourceTemplateId) {
        TemplateRow source = requireReadableTemplate(target, sourceTemplateId.toString());
        String sourceVersionId = source.currentPublishedVersionId();
        if (sourceVersionId == null) {
            sourceVersionId = latestVersion(source.id()).map(VersionRow::id).orElse(null);
        }
        String candidateName = uniqueName(target, source.name() + " (Copy)");
        String newTemplateId = UuidV7.generate().toString();
        String newVersionId = UuidV7.generate().toString();
        jdbc.update("""
                INSERT INTO platform_templates
                    (id, code, name, description, status, current_published_version_id,
                     scope, workshop_id, organisation_id, service_type, vehicle_type,
                     source_template_id, source_template_version_id, cloned_at,
                     created_at, updated_at, version)
                VALUES (?, ?, ?, ?, 'DRAFT', NULL, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP,
                        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0)
                """, newTemplateId, templateCode(target, newTemplateId), candidateName,
                source.description(), target.scope(), target.workshopIdString(),
                ownerOrganisation(target), defaultServiceType(source.serviceType()),
                source.vehicleType(), source.id(), sourceVersionId);
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, published_at, published_by,
                     created_at, updated_at)
                VALUES (?, ?, 1, 'DRAFT', NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, newVersionId, newTemplateId);
        if (sourceVersionId != null) {
            copyVersionStructure(sourceVersionId, newVersionId);
        }
        Map<String, String> metadata = new LinkedHashMap<>();
        metadata.put("sourceTemplateId", sourceTemplateId.toString());
        if (sourceVersionId != null) {
            metadata.put("sourceTemplateVersionId", sourceVersionId);
        }
        metadata.put("scope", target.scope());
        metadata.put("name", candidateName);
        audit(caller, target, "TEMPLATE_CLONED", UUID.fromString(newTemplateId), metadata);
        return detail(target, caller, UUID.fromString(newTemplateId));
    }

    @Transactional
    public TemplateDetailDto createDraft(CurrentUser caller, UUID templateId) {
        return createDraft(requireWorkshopAdmin(caller), caller, templateId);
    }

    @Transactional
    public TemplateDetailDto createDraftForOrg(CurrentUser caller, UUID templateId) {
        return createDraft(requireOrgTemplateManager(caller), caller, templateId);
    }

    private TemplateDetailDto createDraft(Owner owner, CurrentUser caller, UUID templateId) {
        TemplateRow template = requireOwnedTemplate(owner, templateId.toString());
        if ("RETIRED".equals(template.status())) {
            throw ApiException.conflict("TEMPLATE_RETIRED", "Retired templates cannot be edited");
        }
        VersionRow latest = latestVersion(template.id())
                .orElseThrow(() -> ApiException.conflict("TEMPLATE_NO_VERSION", "Template has no version"));
        if ("DRAFT".equals(latest.status())) {
            throw ApiException.conflict("TEMPLATE_DRAFT_EXISTS", "A draft already exists");
        }
        String draftId = UuidV7.generate().toString();
        int nextNo = latest.versionNo() + 1;
        jdbc.update("""
                INSERT INTO platform_template_versions
                    (id, template_id, version_no, status, published_at, published_by,
                     created_at, updated_at)
                VALUES (?, ?, ?, 'DRAFT', NULL, NULL, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                """, draftId, template.id(), nextNo);
        copyVersionStructure(latest.id(), draftId);
        audit(caller, owner, "TEMPLATE_DRAFT_CREATED", UUID.fromString(draftId),
                Map.of("templateId", templateId.toString(), "version", Integer.toString(nextNo)));
        return detail(owner, caller, templateId);
    }

    @Transactional
    public TemplateDetailDto saveDraft(CurrentUser caller, UUID templateId, TemplateDraftRequest request) {
        return saveDraft(requireWorkshopAdmin(caller), caller, templateId, request);
    }

    @Transactional
    public TemplateDetailDto saveDraftForOrg(CurrentUser caller, UUID templateId,
                                             TemplateDraftRequest request) {
        return saveDraft(requireOrgTemplateManager(caller), caller, templateId, request);
    }

    private TemplateDetailDto saveDraft(Owner owner, CurrentUser caller, UUID templateId,
                                        TemplateDraftRequest request) {
        TemplateRow template = requireOwnedTemplate(owner, templateId.toString());
        if ("RETIRED".equals(template.status())) {
            throw ApiException.conflict("TEMPLATE_RETIRED", "Retired templates cannot be edited");
        }
        VersionRow draft = latestVersion(template.id())
                .filter(v -> "DRAFT".equals(v.status()))
                .orElseThrow(() -> ApiException.conflict("TEMPLATE_DRAFT_REQUIRED",
                        "Create a draft before saving template changes"));

        String name = request.name().trim();
        assertUniqueName(owner, name, template.id());
        jdbc.update("""
                UPDATE platform_templates
                SET name = ?, description = ?, service_type = ?, vehicle_type = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ? AND scope = ? AND workshop_id <=> ?
                """, name, trimToNull(request.description()), request.serviceType().trim(),
                trimToNull(request.vehicleType()), template.id(), owner.scope(),
                owner.workshopIdString());

        List<TemplateItemRequest> itemRequests = request.items() == null ? List.of() : request.items();
        Set<UUID> seenItems = new HashSet<>();
        List<PreparedItem> preparedItems = new ArrayList<>();
        int index = 0;
        for (TemplateItemRequest itemReq : itemRequests) {
            if (!seenItems.add(itemReq.masterItemVersionId())) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "DUPLICATE_TEMPLATE_ITEM",
                        "error.template.duplicateItem", "A master item version can only appear once");
            }
            PublishedItemDto published;
            try {
                published = masterContent.publishedItem(caller, itemReq.masterItemVersionId());
            } catch (ApiException exception) {
                if (exception.status() == HttpStatus.NOT_FOUND) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_ITEM_RETIRED",
                            "error.template.itemRetired",
                            "Only approved, published master item versions can be added");
                }
                throw exception;
            }
            if (!TemplateItemEligibility.permits(eligibilityScope(owner),
                    owner.organisationId(), published.organisationId())) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                        "TEMPLATE_ITEM_TENANT_SCOPED", "error.template.itemTenantScoped",
                        "A master item version from another organisation cannot be added");
            }
            int sortOrder = itemReq.sortOrder() == null ? index : itemReq.sortOrder();
            preparedItems.add(new PreparedItem(published, sortOrder));
            index++;
        }

        // Persist categories cleanly (explicit categories if given, plus any categories from selected items).
        LinkedHashMap<String, CategorySpec> categoriesToSave = new LinkedHashMap<>();
        if (request.categories() != null) {
            int catIndex = 0;
            for (TemplateCategoryRequest catReq : request.categories()) {
                String catId = catReq.categoryId().toString();
                if (!categoryExists(catId)) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY,
                            "TEMPLATE_CATEGORY_NOT_FOUND", "error.template.categoryNotFound",
                            "Category " + catId + " does not exist");
                }
                boolean included = catReq.included() == null || catReq.included();
                int sortOrder = catReq.sortOrder() == null ? catIndex : catReq.sortOrder();
                categoriesToSave.put(catId, new CategorySpec(catId, sortOrder, included));
                catIndex++;
            }
        }
        int nextCatOrder = categoriesToSave.size();
        for (PreparedItem item : preparedItems) {
            String catId = item.published().categoryId().toString();
            if (!categoriesToSave.containsKey(catId)) {
                categoriesToSave.put(catId, new CategorySpec(catId, nextCatOrder++, true));
            }
        }

        // TPL4-01: validate stages against the NEW item set before any
        // mutation. Null stages keeps the stored configuration (old clients
        // never wipe it); an explicit list replaces it.
        List<TemplateStageValidator.PlannedStage> plannedStages = null;
        Map<String, String> preservedStages = Map.of();
        if (request.stages() != null) {
            stageSettings.requireEnabledFor(request.stages());
            Map<String, String> existingCodeById = new LinkedHashMap<>();
            for (TemplateStageView stage : stages.stages(draft.id())) {
                existingCodeById.put(stage.id(), stage.code());
            }
            Set<String> newItemVersionIds = new HashSet<>();
            for (PreparedItem item : preparedItems) {
                newItemVersionIds.add(item.published().versionId().toString());
            }
            plannedStages = TemplateStageValidator.plan(request.stages(),
                    existingCodeById, newItemVersionIds);
        } else {
            preservedStages = stages.stageIdByItemVersion(draft.id());
        }

        jdbc.update("DELETE FROM platform_template_items WHERE template_version_id = ?", draft.id());
        jdbc.update("DELETE FROM platform_template_categories WHERE template_version_id = ?", draft.id());

        for (CategorySpec cat : categoriesToSave.values()) {
            jdbc.update("""
                    INSERT INTO platform_template_categories
                        (id, template_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?)
                    """, UuidV7.generate().toString(), draft.id(), cat.categoryId(),
                    cat.sortOrder(), cat.included());
        }
        for (PreparedItem item : preparedItems) {
            jdbc.update("""
                    INSERT INTO platform_template_items
                        (id, template_version_id, item_version_id, category_id, sort_order, included)
                    VALUES (?, ?, ?, ?, ?, TRUE)
                    """, UuidV7.generate().toString(), draft.id(),
                    item.published().versionId().toString(),
                    item.published().categoryId().toString(), item.sortOrder());
        }
        if (plannedStages != null) {
            stages.replaceStages(draft.id(), plannedStages);
        } else {
            stages.restoreItemStages(draft.id(), preservedStages);
        }

        audit(caller, owner, "TEMPLATE_DRAFT_SAVED", UUID.fromString(draft.id()),
                Map.of("templateId", templateId.toString(),
                        "itemCount", Integer.toString(preparedItems.size())));
        return detail(owner, caller, templateId);
    }

    @Transactional
    public TemplateDetailDto publish(CurrentUser caller, UUID templateId) {
        return publish(requireWorkshopAdmin(caller), caller, templateId);
    }

    /** Org admins publish ORGANISATION templates through the TPL1-02 governance row. */
    @Transactional
    public TemplateDetailDto publishForOrg(CurrentUser caller, UUID templateId) {
        return publish(requireOrgTemplateManager(caller), caller, templateId);
    }

    private TemplateDetailDto publish(Owner owner, CurrentUser caller, UUID templateId) {
        if (owner.isOrganisation()) {
            TemplatePublishGovernance.require(TemplatePublishGovernance.Scope.ORGANISATION, caller);
        }
        TemplateRow template = requireOwnedTemplate(owner, templateId.toString());
        if ("RETIRED".equals(template.status())) {
            throw ApiException.conflict("TEMPLATE_RETIRED", "Retired templates cannot be published");
        }
        VersionRow draft = latestVersion(template.id())
                .filter(v -> "DRAFT".equals(v.status()))
                .orElseThrow(() -> ApiException.conflict("TEMPLATE_DRAFT_REQUIRED",
                        "There is no draft to publish"));

        List<String> itemVersionIds = jdbc.queryForList("""
                SELECT item_version_id FROM platform_template_items
                WHERE template_version_id = ? AND included = TRUE
                ORDER BY sort_order
                """, String.class, draft.id());
        if (itemVersionIds.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "TEMPLATE_EMPTY",
                    "error.template.empty", "A template must contain at least one item");
        }
        TemplateStageValidator.requireCompleteForPublish(stages.stages(draft.id()), itemVersionIds);
        TemplateStageValidator.requireSatisfiablePrerequisites(stages.stages(draft.id()));
        reviewGate.assertTemplatePublish(itemVersionIds);
        for (String itemVersionId : itemVersionIds) {
            try {
                masterContent.publishedItem(caller, UUID.fromString(itemVersionId));
            } catch (ApiException exception) {
                if (exception.status() == HttpStatus.NOT_FOUND) {
                    throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "MASTER_ITEM_NOT_AVAILABLE",
                            "error.masterItem.notAvailable",
                            "A master item in this draft is no longer available");
                }
                throw exception;
            }
        }

        // Direct publish on workshop templates (retires prior published versions cleanly).
        jdbc.update("""
                UPDATE platform_template_versions
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP
                WHERE template_id = ? AND id <> ? AND status = 'PUBLISHED'
                """, template.id(), draft.id());
        jdbc.update("""
                UPDATE platform_template_versions
                SET status = 'PUBLISHED', published_by = ?, published_at = CURRENT_TIMESTAMP,
                    updated_at = CURRENT_TIMESTAMP
                WHERE id = ?
                """, caller.userId().toString(), draft.id());
        jdbc.update("""
                UPDATE platform_templates
                SET status = 'ACTIVE', current_published_version_id = ?,
                    updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, draft.id(), template.id());

        audit(caller, owner, "TEMPLATE_PUBLISHED", UUID.fromString(draft.id()),
                Map.of("templateId", templateId.toString(),
                        "version", Integer.toString(draft.versionNo()),
                        "itemCount", Integer.toString(itemVersionIds.size())));
        return detail(owner, caller, templateId);
    }

    @Transactional
    public TemplateDetailDto retire(CurrentUser caller, UUID templateId) {
        return retire(requireWorkshopAdmin(caller), caller, templateId);
    }

    @Transactional
    public TemplateDetailDto retireForOrg(CurrentUser caller, UUID templateId) {
        return retire(requireOrgTemplateManager(caller), caller, templateId);
    }

    private TemplateDetailDto retire(Owner owner, CurrentUser caller, UUID templateId) {
        TemplateRow template = requireOwnedTemplate(owner, templateId.toString());
        jdbc.update("""
                UPDATE platform_templates
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ?
                """, template.id());
        jdbc.update("""
                UPDATE platform_template_versions
                SET status = 'RETIRED', updated_at = CURRENT_TIMESTAMP
                WHERE template_id = ? AND status <> 'RETIRED'
                """, template.id());
        audit(caller, owner, "TEMPLATE_RETIRED", templateId,
                Map.of("name", template.name()));
        return detail(owner, caller, templateId);
    }

    @Transactional(readOnly = true)
    public TemplateVersionViewDto versionView(CurrentUser caller, UUID templateId, UUID versionId) {
        Owner owner = requireWorkshopAdmin(caller);
        return versionView(owner, caller, templateId, versionId);
    }

    @Transactional(readOnly = true)
    public TemplateVersionViewDto versionViewForOrg(CurrentUser caller, UUID templateId,
                                                    UUID versionId) {
        Owner owner = requireOrgTemplateReader(caller);
        return versionView(owner, caller, templateId, versionId);
    }

    private TemplateVersionViewDto versionView(Owner owner, CurrentUser caller, UUID templateId,
                                               UUID versionId) {
        TemplateRow template = requireReadableTemplate(owner, templateId.toString());
        VersionRow version = findVersionForTemplate(template.id(), versionId.toString())
                .orElseThrow(ApiException::notFound);
        return versionView(version, caller.organisationId());
    }

    @Transactional(readOnly = true)
    public TemplateVersionViewDto preview(CurrentUser caller, UUID templateId, UUID versionId) {
        Owner owner = requireWorkshopAdmin(caller);
        return preview(owner, caller, templateId, versionId);
    }

    @Transactional(readOnly = true)
    public TemplateVersionViewDto previewForOrg(CurrentUser caller, UUID templateId,
                                                UUID versionId) {
        Owner owner = requireOrgTemplateReader(caller);
        return preview(owner, caller, templateId, versionId);
    }

    private TemplateVersionViewDto preview(Owner owner, CurrentUser caller, UUID templateId,
                                           UUID versionId) {
        TemplateRow template = requireReadableTemplate(owner, templateId.toString());
        VersionRow version;
        if (versionId != null) {
            version = findVersionForTemplate(template.id(), versionId.toString())
                    .orElseThrow(ApiException::notFound);
        } else {
            List<VersionRow> vList = versions(template.id());
            version = vList.stream().filter(v -> "DRAFT".equals(v.status())).findFirst()
                    .orElseGet(() -> findVersionInList(vList, template.currentPublishedVersionId()));
            if (version == null) {
                throw ApiException.notFound();
            }
        }
        return versionView(version, caller.organisationId());
    }

    @Transactional(readOnly = true)
    public List<TemplateVersionOptionDto> publishedVersions(CurrentUser caller) {
        return publishedVersions(requireWorkshopAdmin(caller));
    }

    @Transactional(readOnly = true)
    public List<TemplateVersionOptionDto> publishedVersionsForOrg(CurrentUser caller) {
        return publishedVersions(requireOrgTemplateReader(caller));
    }

    /**
     * TPL2-01: one availability rule for the version picker - visible
     * ownership plus the current PUBLISHED version of an ACTIVE template.
     */
    private List<TemplateVersionOptionDto> publishedVersions(Owner owner) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.scope, t.name, v.version_no,
                       t.service_type, t.vehicle_type
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE %s
                ORDER BY CASE WHEN t.scope = 'PLATFORM' THEN 0
                              WHEN t.scope = 'ORGANISATION' THEN 1 ELSE 2 END,
                         v.published_at DESC, t.name
                """.formatted(TemplateAvailability.AVAILABLE_SQL),
                (rs, i) -> new TemplateVersionOptionDto(
                        UUID.fromString(rs.getString("version_id")),
                        UUID.fromString(rs.getString("template_id")),
                        rs.getString("scope"),
                        rs.getString("name"),
                        rs.getInt("version_no"),
                        defaultServiceType(rs.getString("service_type")),
                        rs.getString("vehicle_type")),
                withOwner(owner));
    }

    public TemplateVersionInfo requirePublishedVersionInfo(UUID workshopId, UUID organisationId,
                                                           UUID versionId) {
        return loadVersionInfo(workshopId, organisationId, versionId, true);
    }

    // REQUIRES_NEW: callers such as the legacy job DTO mapper catch the
    // not-found ApiException and degrade gracefully; joining their
    // transaction would mark it rollback-only and turn the read into a 500.
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.REQUIRES_NEW,
            readOnly = true)
    public TemplateVersionInfo versionInfo(UUID workshopId, UUID organisationId, UUID versionId) {
        return loadVersionInfo(workshopId, organisationId, versionId, false);
    }

    private TemplateVersionInfo loadVersionInfo(UUID workshopId, UUID organisationId,
                                                UUID versionId, boolean activeOnly) {
        return jdbc.query("""
                SELECT v.id AS version_id, v.template_id, t.name, v.version_no,
                       t.service_type, t.vehicle_type, t.status AS template_status,
                       v.status AS version_status
                FROM platform_template_versions v
                JOIN platform_templates t ON t.id = v.template_id
                WHERE v.id = ?
                  AND %s
                """.formatted(TemplateAvailability.OWNER_SQL),
                (rs, i) -> {
            String tStatus = rs.getString("template_status");
            String vStatus = rs.getString("version_status");
            if (activeOnly && (!"PUBLISHED".equals(vStatus) || !"ACTIVE".equals(tStatus))) {
                return null;
            }
            return new TemplateVersionInfo(
                    UUID.fromString(rs.getString("version_id")),
                    UUID.fromString(rs.getString("template_id")),
                    rs.getString("name"),
                    rs.getInt("version_no"),
                    defaultServiceType(rs.getString("service_type")),
                    rs.getString("vehicle_type"));
        }, versionId.toString(),
                TemplateAvailability.orgArg(organisationId),
                TemplateAvailability.workshopArg(workshopId)).stream()
                .filter(java.util.Objects::nonNull)
                .findFirst()
                .orElseThrow(ApiException::notFound);
    }

    // ----------------------------------------------------------------- helpers

    private TemplateDetailDto buildDetail(Owner owner, TemplateRow template,
                                          UUID viewerOrganisationId) {
        List<VersionRow> vList = versions(template.id());
        Map<String, Integer> itemCounts = itemCountsByVersionIds(
                vList.stream().map(VersionRow::id).toList());
        VersionRow draft = owner.scope().equals(template.scope())
                ? vList.stream().filter(v -> "DRAFT".equals(v.status())).findFirst().orElse(null)
                : null;
        return new TemplateDetailDto(
                UUID.fromString(template.id()),
                template.code(),
                template.scope(),
                template.name(),
                template.description(),
                defaultServiceType(template.serviceType()),
                template.vehicleType(),
                apiStatus(template.status()),
                template.currentPublishedVersionId() == null
                        ? null : UUID.fromString(template.currentPublishedVersionId()),
                vList.stream().map(v -> new TemplateVersionSummaryDto(
                        UUID.fromString(v.id()), v.versionNo(), v.status(),
                        v.publishedAt() == null ? "" : v.publishedAt(),
                        itemCounts.getOrDefault(v.id(), 0))).toList(),
                draft == null ? null : versionView(draft, viewerOrganisationId),
                uuidOrNull(template.sourceTemplateId()),
                uuidOrNull(template.sourceTemplateVersionId()),
                template.clonedAt());
    }

    private TemplateVersionViewDto versionView(VersionRow version, UUID viewerOrganisationId) {
        String lang = languageContext.activeLanguage();
        List<TemplateCategoryViewDto> categories = jdbc.query("""
                SELECT tc.category_id, c.code AS category_code, c.name AS category_name,
                       tc.sort_order, tc.included
                FROM platform_template_categories tc
                JOIN platform_categories c ON c.id = tc.category_id
                WHERE tc.template_version_id = ?
                ORDER BY tc.sort_order, c.sort_order, c.code
                """, (rs, i) -> {
            String catId = rs.getString("category_id");
            String sourceName = rs.getString("category_name");
            String name = translations.resolve("CATEGORY", catId, "name", lang,
                    sourceName == null ? "" : sourceName);
            return new TemplateCategoryViewDto(
                    UUID.fromString(catId),
                    rs.getString("category_code"),
                    name,
                    rs.getInt("sort_order"),
                    rs.getBoolean("included"));
        }, version.id());

        List<ItemLinkRow> itemLinks = jdbc.query("""
                SELECT ti.item_version_id, ti.category_id, ti.sort_order
                FROM platform_template_items ti
                LEFT JOIN platform_template_categories tc
                       ON tc.template_version_id = ti.template_version_id
                      AND tc.category_id = ti.category_id
                WHERE ti.template_version_id = ? AND ti.included = TRUE
                  AND (tc.id IS NULL OR tc.included = TRUE)
                ORDER BY COALESCE(tc.sort_order, 2147483647), ti.sort_order, ti.id
                """, (rs, i) -> new ItemLinkRow(
                rs.getString("item_version_id"),
                rs.getString("category_id"),
                rs.getInt("sort_order")), version.id());

        List<TemplateItemViewDto> itemViews = new ArrayList<>(itemLinks.size());
        for (ItemLinkRow link : itemLinks) {
            PublishedItemDto published = masterContent.publishedItem(
                    viewerOrganisationId, UUID.fromString(link.itemVersionId()));
            ItemVersionDto v = published.version();
            String categoryLabel = translations.resolve("CATEGORY",
                    published.categoryId().toString(), "name", lang,
                    published.categoryLabelEn());
            String label = translations.resolve("ITEM",
                    published.versionId().toString(), "label", lang, v.labelEn());
            String instruction = translations.resolve("ITEM",
                    published.versionId().toString(), "instruction", lang, v.instructionEn());
            itemViews.add(new TemplateItemViewDto(
                    published.versionId(),
                    published.categoryId(),
                    link.sortOrder(),
                    published.stableCode(),
                    categoryLabel,
                    label,
                    instruction,
                    v.versionNo(),
                    v.resultOptions(),
                    v.severityPolicy(),
                    v.applicability(),
                    v.reasonCodes(),
                    v.noteRequirement(),
                    v.evidenceRequirement(),
                    v.minPhotos(),
                    v.equipmentIds(),
                    v.guideImageId(),
                    published.sampleData()));
        }
        return new TemplateVersionViewDto(
                UUID.fromString(version.id()),
                version.versionNo(),
                version.status(),
                version.publishedAt() == null ? "" : version.publishedAt(),
                categories,
                itemViews,
                stages.stages(version.id()));
    }

    private void copyVersionStructure(String fromVersionId, String toVersionId) {
        jdbc.update("""
                INSERT INTO platform_template_categories
                    (id, template_version_id, category_id, sort_order, included)
                SELECT UUID(), ?, category_id, sort_order, included
                FROM platform_template_categories
                WHERE template_version_id = ?
                """, toVersionId, fromVersionId);
        jdbc.update("""
                INSERT INTO platform_template_items
                    (id, template_version_id, item_version_id, category_id, sort_order, included)
                SELECT UUID(), ?, item_version_id, category_id, sort_order, included
                FROM platform_template_items
                WHERE template_version_id = ?
                """, toVersionId, fromVersionId);
        stages.copyStages(fromVersionId, toVersionId);
    }

    private TemplateRow requireOwnedTemplate(Owner owner, String templateId) {
        TemplateRow row = requireReadableTemplate(owner, templateId);
        if (!owner.scope().equals(row.scope())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "PLATFORM_TEMPLATE_READ_ONLY",
                    "error.template.readOnly", "This template is read-only for the caller's scope");
        }
        return row;
    }

    /**
     * TPL2-01 readable set: visible ownership ({@link TemplateAvailability#OWNER_SQL})
     * and, for PLATFORM rows only, a current published version - own
     * WORKSHOP/ORGANISATION rows stay readable in draft so their owners can
     * manage them.
     */
    private TemplateRow requireReadableTemplate(Owner owner, String templateId) {
        return jdbc.query("""
                SELECT t.id, t.code, t.scope, t.workshop_id, t.name, t.description,
                       t.service_type, t.vehicle_type, t.status, t.current_published_version_id,
                       t.updated_at, t.source_template_id, t.source_template_version_id,
                       t.cloned_at
                FROM platform_templates t
                WHERE t.id = ?
                  AND %s
                  AND (t.scope <> 'PLATFORM' OR %s)
                """.formatted(TemplateAvailability.OWNER_SQL,
                        TemplateAvailability.AVAILABLE_TEMPLATE_SQL),
                TEMPLATE_MAPPER, templateId,
                TemplateAvailability.orgArg(owner.organisationId()),
                TemplateAvailability.workshopArg(owner.workshopId())).stream()
                .findFirst()
                .orElseThrow(ApiException::notFound);
    }

    private void assertUniqueName(Owner owner, String name, String excludeTemplateId) {
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_templates
                WHERE %s AND LOWER(name) = LOWER(?)
                  AND (? IS NULL OR id <> ?)
                """.formatted(ownerMatch(owner)), Integer.class, ownerArg(owner), name,
                excludeTemplateId, excludeTemplateId);
        if (count != null && count > 0) {
            throw ApiException.conflict("TEMPLATE_NAME_EXISTS", "Template name already exists");
        }
    }

    private String uniqueName(Owner owner, String baseName) {
        String candidate = baseName.length() > 200 ? baseName.substring(0, 200) : baseName;
        Integer count = jdbc.queryForObject("""
                SELECT COUNT(*) FROM platform_templates
                WHERE %s AND LOWER(name) = LOWER(?)
                """.formatted(ownerMatch(owner)), Integer.class, ownerArg(owner), candidate);
        if (count == null || count == 0) {
            return candidate;
        }
        for (int n = 2; n < 50; n++) {
            String suffix = " " + n;
            String trimmed = baseName.length() + suffix.length() > 200
                    ? baseName.substring(0, 200 - suffix.length()) : baseName;
            candidate = trimmed + suffix;
            Integer existing = jdbc.queryForObject("""
                    SELECT COUNT(*) FROM platform_templates
                    WHERE %s AND LOWER(name) = LOWER(?)
                    """.formatted(ownerMatch(owner)), Integer.class, ownerArg(owner), candidate);
            if (existing == null || existing == 0) {
                return candidate;
            }
        }
        return candidate;
    }

    private boolean categoryExists(String categoryId) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM platform_categories WHERE id = ?", Integer.class, categoryId);
        return count != null && count > 0;
    }

    private List<VersionRow> versions(String templateId) {
        return jdbc.query("""
                SELECT id, template_id, version_no, status, published_at
                FROM platform_template_versions
                WHERE template_id = ?
                ORDER BY version_no DESC
                """, VERSION_MAPPER, templateId);
    }

    private Optional<VersionRow> latestVersion(String templateId) {
        return versions(templateId).stream().findFirst();
    }

    private Optional<VersionRow> findVersionForTemplate(String templateId, String versionId) {
        return jdbc.query("""
                SELECT id, template_id, version_no, status, published_at
                FROM platform_template_versions
                WHERE id = ? AND template_id = ?
                """, VERSION_MAPPER, versionId, templateId).stream().findFirst();
    }

    private Map<String, List<VersionRow>> versionsByTemplateIds(List<String> templateIds) {
        if (templateIds.isEmpty()) {
            return Map.of();
        }
        String placeholders = String.join(",", java.util.Collections.nCopies(templateIds.size(), "?"));
        Map<String, List<VersionRow>> result = new LinkedHashMap<>();
        jdbc.query("""
                SELECT id, template_id, version_no, status, published_at
                FROM platform_template_versions
                WHERE template_id IN (%s)
                ORDER BY template_id, version_no DESC
                """.formatted(placeholders), rs -> {
            String templateId = rs.getString("template_id");
            LocalDateTime published = JdbcTime.localDateTime(rs, "published_at");
            result.computeIfAbsent(templateId, ignored -> new ArrayList<>())
                    .add(new VersionRow(rs.getString("id"), templateId,
                            rs.getInt("version_no"), rs.getString("status"),
                            published == null ? null : published.toString()));
        }, templateIds.toArray());
        return result;
    }

    private Map<String, Integer> itemCountsByVersionIds(List<String> versionIds) {
        if (versionIds.isEmpty()) {
            return Map.of();
        }
        String placeholders = String.join(",", java.util.Collections.nCopies(versionIds.size(), "?"));
        Map<String, Integer> counts = new LinkedHashMap<>();
        jdbc.query("""
                SELECT template_version_id, COUNT(*) AS total
                FROM platform_template_items
                WHERE template_version_id IN (%s) AND included = TRUE
                GROUP BY template_version_id
                """.formatted(placeholders), rs -> {
            counts.put(rs.getString("template_version_id"), rs.getInt("total"));
        }, versionIds.toArray());
        return counts;
    }

    private static VersionRow findVersionInList(List<VersionRow> versions, String versionId) {
        if (versionId == null) {
            return null;
        }
        return versions.stream().filter(v -> versionId.equals(v.id())).findFirst().orElse(null);
    }

    private static UUID uuidOrNull(String value) {
        return value == null ? null : UUID.fromString(value);
    }

    private static String templateCode(Owner owner, String uuid) {
        return (owner.isWorkshop() ? "WS-" : "ORG-") + uuid.replace("-", "").toUpperCase();
    }

    private static String apiStatus(String dbStatus) {
        return "ACTIVE".equals(dbStatus) ? "PUBLISHED" : dbStatus;
    }

    private static String defaultServiceType(String value) {
        return value == null || value.isBlank() ? "FULL" : value;
    }

    private Owner requireWorkshopAdmin(CurrentUser caller) {
        if (!caller.isWorkshopAdmin() || caller.workshopId() == null) {
            throw ApiException.notFound();
        }
        return new Owner(SCOPE_WORKSHOP, caller.organisationId(), caller.workshopId());
    }

    /** ORG template management: ORG_OWNER/ORG_ADMIN only (TPL1-02 governance row). */
    private Owner requireOrgTemplateManager(CurrentUser caller) {
        if (!caller.hasOrgPermission(OrgPermission.ORG_TEMPLATES)) {
            throw ApiException.forbidden();
        }
        return new Owner(SCOPE_ORGANISATION, caller.requireOrg(), null);
    }

    /** ORG template read: every organisation role (Q142 keeps AREA_MANAGER read-only). */
    private Owner requireOrgTemplateReader(CurrentUser caller) {
        if (caller.effectiveOrgRole() == null) {
            throw ApiException.forbidden();
        }
        return new Owner(SCOPE_ORGANISATION, caller.requireOrg(), null);
    }

    private static Object[] withOwner(Owner owner, Object... extra) {
        Object[] ownerArgs = TemplateAvailability.ownerArgs(owner.organisationId(), owner.workshopId());
        Object[] all = java.util.Arrays.copyOf(ownerArgs, ownerArgs.length + extra.length);
        System.arraycopy(extra, 0, all, ownerArgs.length, extra.length);
        return all;
    }

    private static String ownerMatch(Owner owner) {
        return owner.isWorkshop()
                ? "scope = 'WORKSHOP' AND workshop_id = ?"
                : "scope = 'ORGANISATION' AND organisation_id = ?";
    }

    private static Object ownerArg(Owner owner) {
        return owner.isWorkshop()
                ? owner.workshopId().toString()
                : UuidBinaryConverter.toBytes(owner.organisationId());
    }

    private static Object ownerOrganisation(Owner owner) {
        return owner.organisationId() == null ? null
                : UuidBinaryConverter.toBytes(owner.organisationId());
    }

    private static String eligibilityScope(Owner owner) {
        return owner.isWorkshop() ? TemplateItemEligibility.WORKSHOP : TemplateItemEligibility.ORG;
    }

    private String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private void audit(CurrentUser actor, Owner owner, String action, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, "TEMPLATE", entityId.toString(), null, metadata,
                null, null, owner.organisationId(), owner.workshopId());
    }

    private static final RowMapper<TemplateRow> TEMPLATE_MAPPER = (rs, i) -> {
        LocalDateTime updated = JdbcTime.localDateTime(rs, "updated_at");
        LocalDateTime cloned = JdbcTime.localDateTime(rs, "cloned_at");
        return new TemplateRow(
                rs.getString("id"),
                rs.getString("code"),
                rs.getString("scope"),
                rs.getString("workshop_id"),
                rs.getString("name"),
                rs.getString("description"),
                rs.getString("service_type"),
                rs.getString("vehicle_type"),
                rs.getString("status"),
                rs.getString("current_published_version_id"),
                updated == null ? "" : updated.toString(),
                rs.getString("source_template_id"),
                rs.getString("source_template_version_id"),
                cloned == null ? null : cloned.toString());
    };

    private static final RowMapper<VersionRow> VERSION_MAPPER = (rs, i) -> {
        LocalDateTime published = JdbcTime.localDateTime(rs, "published_at");
        return new VersionRow(
                rs.getString("id"),
                rs.getString("template_id"),
                rs.getInt("version_no"),
                rs.getString("status"),
                published == null ? null : published.toString());
    };

    private record Owner(String scope, UUID organisationId, UUID workshopId) {
        String workshopIdString() {
            return workshopId == null ? null : workshopId.toString();
        }

        boolean isWorkshop() {
            return SCOPE_WORKSHOP.equals(scope);
        }

        boolean isOrganisation() {
            return SCOPE_ORGANISATION.equals(scope);
        }
    }

    private record TemplateRow(
            String id,
            String code,
            String scope,
            String workshopId,
            String name,
            String description,
            String serviceType,
            String vehicleType,
            String status,
            String currentPublishedVersionId,
            String updatedAt,
            String sourceTemplateId,
            String sourceTemplateVersionId,
            String clonedAt
    ) {
    }

    private record VersionRow(
            String id,
            String templateId,
            int versionNo,
            String status,
            String publishedAt
    ) {
    }

    private record ItemLinkRow(String itemVersionId, String categoryId, int sortOrder) {
    }

    private record CategorySpec(String categoryId, int sortOrder, boolean included) {
    }

    private record PreparedItem(PublishedItemDto published, int sortOrder) {
    }
}
