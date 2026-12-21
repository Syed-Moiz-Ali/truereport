package com.truereport.masterdata;

import com.truereport.localization.DynamicContentTranslations;
import com.truereport.localization.TranslationFieldRegistry;
import com.truereport.localization.TranslationGate;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryRequest;
import com.truereport.masterdata.api.CategoryVersionDto;
import com.truereport.masterdata.config.ContentLocalizer;
import com.truereport.masterdata.config.MasterContentOwnership;
import com.truereport.masterdata.config.PlatformContentStore;
import com.truereport.masterdata.config.PlatformContentStore.CategoryRow;
import com.truereport.masterdata.config.PlatformContentStore.CategoryVersionRow;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentAuthoring;
import com.truereport.shared.i18n.RequestLanguageContext;
import com.truereport.shared.security.CurrentUser;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static com.truereport.masterdata.MasterContentSupport.firstNonBlank;
import static com.truereport.masterdata.MasterContentSupport.notBlank;
import static com.truereport.masterdata.MasterContentSupport.providedTranslations;

/**
 * ARCH-01 (spec C §19 "Categories"): category lifecycle, revisions and
 * ordering, extracted verbatim from {@link MasterContentService}. Transaction
 * boundaries are the ones the facade methods carried before the split.
 */
@Service
public class MasterCategoryService {

    private final PlatformContentStore content;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;
    private final ContentLocalizer localizer;
    private final RequestLanguageContext languageContext;
    private final FieldAuditService auditService;
    private final ContentAuthoring authoring;

    public MasterCategoryService(PlatformContentStore content,
                                 TranslationGate translationGate,
                                 DynamicContentTranslations translations,
                                 ContentLocalizer localizer,
                                 RequestLanguageContext languageContext,
                                 FieldAuditService auditService,
                                 ContentAuthoring authoring) {
        this.content = content;
        this.translationGate = translationGate;
        this.translations = translations;
        this.localizer = localizer;
        this.languageContext = languageContext;
        this.auditService = auditService;
        this.authoring = authoring;
    }

    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories() {
        return listCategories(null, null);
    }

    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories(String lang) {
        return listCategories(null, lang);
    }

    /**
     * C6-01: platform callers see every category; a tenant sees global plus
     * its own organisation's (the org comes from the session only).
     */
    @Transactional(readOnly = true)
    public List<CategoryDto> listCategories(CurrentUser actor, String lang) {
        return localizer.categories(content.categories(), language(lang)).stream()
                .filter(category ->
                        MasterContentOwnership.isVisible(category.organisationId(), actor))
                .map(category -> visibleCount(category, actor))
                .toList();
    }

    /** C6-01: a tenant only counts global + its own items; platform counts every row. */
    private CategoryDto visibleCount(CategoryDto category, CurrentUser actor) {
        if (actor == null || actor.organisationId() == null) {
            return category;
        }
        return category.withItemCount(
                content.countVisibleItems(category.id().toString(), actor.organisationId()));
    }

    @Transactional
    public CategoryDto createCategory(CurrentUser actor, CategoryRequest request) {
        UUID owner = MasterContentOwnership.createOwner(actor);
        translationGate.requireNewContentAllowed("Category");
        String code = resolveCode(request);
        String name = firstNonBlank(request.name(), source(request.translations(), "name", resolveLabelEn(request)));
        translations.requireEnglishSource("name", name);
        if (content.categoryByCode(code).isPresent()) {
            throw ApiException.conflict("CATEGORY_EXISTS", "Category slug already exists");
        }
        String status = request.active() == null || request.active() ? "ACTIVE" : "RETIRED";
        if (request.status() != null && request.active() == null) {
            status = request.status();
        }
        boolean wantsActive = "ACTIVE".equals(status);
        // FIX.3/D-FF-05: fold legacy nameAr/labelAr into the translations map
        // so create-time authored text persists as reviewable rows.
        Map<String, Map<String, String>> categoryTranslations = translations.mergeLegacy(
                providedTranslations(request.translations()),
                Map.of("name", firstNonBlank(request.nameAr(), request.labelAr())));
        boolean allLiveProvided = translationGate.translationProvidedForLive(
                categoryTranslations, "name");
        CategoryDto created = content.createCategory(code, name.trim(), categoryTranslations,
                request.sortOrder() == null ? 0 : request.sortOrder(),
                wantsActive && allLiveProvided ? "ACTIVE" : (wantsActive ? "DRAFT" : status),
                owner);
        authoring.publish("CATEGORY", created.id().toString(), Map.of("name", name.trim()));
        audit(actor, "MASTER_CATEGORY_CREATED", "CATEGORY", created.id(), Map.of("code", code));
        return created;
    }

    @Transactional
    public CategoryDto updateCategory(CurrentUser actor, UUID id, CategoryRequest request) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        String status = requestedStatus(request);
        if (status != null && !Set.of("ACTIVE", "DRAFT", "RETIRED").contains(status)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "INVALID_STATUS",
                    "error.status.invalid", "Invalid category status");
        }
        if ("RETIRED".equals(status)) {
            return retireCategory(actor, id);
        }
        boolean wantsActive = "ACTIVE".equals(status);
        // C1-01: edits never mutate the ACTIVE row. They land on the single draft
        // revision; activation is what promotes it after the overlay gate passes.
        CategoryVersionRow draft = content.draftCategoryVersion(id.toString())
                .orElseGet(() -> content.createCategoryDraft(id.toString()));
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), resolveLabelEn(request))
                : source(request.translations(), "name", firstNonBlank(request.name(), resolveLabelEn(request)));
        if (name.isBlank()) {
            name = draft.name();
        }
        content.updateCategoryDraft(draft.id(), name, request.sortOrder(),
                translations.mergeLegacy(providedTranslations(request.translations()),
                        Map.of("name", firstNonBlank(request.nameAr(), request.labelAr()))));
        authoring.publish("CATEGORY", draft.id(), Map.of("name", name));
        audit(actor, "MASTER_CATEGORY_DRAFT_UPDATED", "CATEGORY", id,
                Map.of("code", current.code(), "version", String.valueOf(draft.versionNo())));
        if (wantsActive) {
            return activateCategoryDraft(actor, id, UUID.fromString(draft.id()));
        }
        return content.categoryDto(id.toString());
    }

    /** C1-01: admin edit context - active row plus its pending draft revision. */
    @Transactional(readOnly = true)
    public CategoryDto category(UUID id) {
        return category(null, id);
    }

    /** C6-01: cross-tenant category ids answer the same neutral 404. */
    @Transactional(readOnly = true)
    public CategoryDto category(CurrentUser actor, UUID id) {
        CategoryDto category = content.categoryDto(id.toString());
        MasterContentOwnership.requireVisible(category.organisationId(), actor);
        return visibleCount(category, actor);
    }

    @Transactional(readOnly = true)
    public List<CategoryVersionDto> categoryVersions(UUID id) {
        return categoryVersions(null, id);
    }

    @Transactional(readOnly = true)
    public List<CategoryVersionDto> categoryVersions(CurrentUser actor, UUID id) {
        CategoryRow category = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireVisible(category.organisationId(), actor);
        return content.categoryVersions(id.toString()).stream()
                .map(version -> content.categoryVersionDto(version.id())).toList();
    }

    @Transactional
    public CategoryVersionDto createCategoryDraft(CurrentUser actor, UUID id) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        if ("RETIRED".equals(current.status())) {
            throw ApiException.conflict("CATEGORY_RETIRED", "Retired categories cannot be edited");
        }
        CategoryVersionRow draft = content.createCategoryDraft(id.toString());
        audit(actor, "MASTER_CATEGORY_DRAFT_CREATED", "CATEGORY", id,
                Map.of("code", current.code(), "version", String.valueOf(draft.versionNo())));
        return content.categoryVersionDto(draft.id());
    }

    @Transactional
    public CategoryVersionDto updateCategoryDraft(CurrentUser actor, UUID id, UUID versionId,
                                                  CategoryRequest request) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        content.requireCategoryDraft(id.toString(), versionId.toString());
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), resolveLabelEn(request))
                : source(request.translations(), "name",
                        firstNonBlank(request.name(), resolveLabelEn(request)));
        if (name.isBlank()) {
            name = content.categoryVersion(versionId.toString()).orElseThrow().name();
        }
        CategoryVersionRow updated = content.updateCategoryDraft(versionId.toString(), name,
                request.sortOrder(),
                translations.mergeLegacy(providedTranslations(request.translations()),
                        Map.of("name", firstNonBlank(request.nameAr(), request.labelAr()))));
        authoring.publish("CATEGORY", updated.id(), Map.of("name", name));
        audit(actor, "MASTER_CATEGORY_DRAFT_UPDATED", "CATEGORY", id,
                Map.of("version", String.valueOf(updated.versionNo())));
        return content.categoryVersionDto(updated.id());
    }

    /**
     * C1-01 activation gate. Keeps the L3-02 overlay requirement but returns a
     * structured 409 whose rows name the exact locale/state and the next action
     * instead of the old dead end (edit applied, activation impossible).
     */
    @Transactional
    public CategoryDto activateCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        CategoryVersionRow draft = content.requireCategoryDraft(id.toString(), versionId.toString());
        List<com.truereport.shared.i18n.TranslationReviewRequiredException.Issue> blockers =
                translationGate.overlayIssues("CATEGORY", draft.id(),
                                TranslationFieldRegistry.fieldsFor("CATEGORY")).stream()
                        .map(issue -> new com.truereport.shared.i18n.TranslationReviewRequiredException.Issue(
                                issue.entityType(), issue.entityId(), issue.field(), issue.lang(),
                                issue.reason(), issue.covered(), issue.required(),
                                nextAction(issue.field(), issue.lang(), issue.reason())))
                        .toList();
        if (!blockers.isEmpty()) {
            throw new com.truereport.shared.i18n.TranslationReviewRequiredException(blockers);
        }
        content.promoteCategoryDraft(id.toString(), versionId.toString(), actor.userId());
        audit(actor, "MASTER_CATEGORY_ACTIVATED", "CATEGORY", id,
                Map.of("version", String.valueOf(draft.versionNo())));
        return content.categoryDto(id.toString());
    }

    @Transactional
    public void discardCategoryDraft(CurrentUser actor, UUID id, UUID versionId) {
        CategoryRow current = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, current.organisationId());
        content.discardCategoryDraft(id.toString(), versionId.toString());
        audit(actor, "MASTER_CATEGORY_DRAFT_DISCARDED", "CATEGORY", id,
                Map.of("version", versionId.toString()));
    }

    private static String requestedStatus(CategoryRequest request) {
        if (request.active() != null) {
            return request.active() ? "ACTIVE" : "RETIRED";
        }
        return request.status();
    }

    private static String nextAction(String field, String lang, String reason) {
        String target = (lang == null || lang.isBlank() ? "the live" : lang) + " translation of " + field;
        return switch (reason == null ? "" : reason) {
            case "MISSING" -> "Add the " + target + ", get it reviewed, then activate again";
            case "STALE" -> "Re-author the " + target + " against the new source text, "
                    + "get it reviewed, then activate again";
            default -> "Review and approve the " + target + ", then activate again";
        };
    }

    @Transactional
    public CategoryDto retireCategory(CurrentUser actor, UUID id) {
        CategoryRow category = content.category(id.toString()).orElseThrow(ApiException::notFound);
        MasterContentOwnership.requireWrite(actor, category.organisationId());
        long itemCount = content.countVisibleItems(id.toString(), actor.organisationId());
        if (itemCount > 0) {
            throw ApiException.conflict("CATEGORY_IN_USE",
                    "Category still contains " + itemCount + " item(s); retire or move them first");
        }
        content.retireCategory(id.toString());
        audit(actor, "MASTER_CATEGORY_RETIRED", "CATEGORY", id, Map.of("code", category.code()));
        return content.categoryDto(id.toString());
    }

    @Transactional(readOnly = true)
    public List<CategoryDto> listActiveCategories() {
        return listActiveCategories(null);
    }

    /** C6-01: the workshop picker shows global plus the caller organisation's content. */
    @Transactional(readOnly = true)
    public List<CategoryDto> listActiveCategories(CurrentUser actor) {
        return localizer.categories(content.activeCategories(), languageContext.activeLanguage())
                .stream()
                .filter(category ->
                        MasterContentOwnership.isVisible(category.organisationId(), actor))
                .toList();
    }

    @Transactional
    public List<CategoryDto> reorderCategories(CurrentUser actor, List<String> orderedIds) {
        for (String id : orderedIds == null ? List.<String>of() : orderedIds) {
            CategoryRow category = content.category(id).orElseThrow(ApiException::notFound);
            MasterContentOwnership.requireWrite(actor, category.organisationId());
        }
        if (orderedIds != null && !orderedIds.isEmpty()) {
            content.reorderCategories(orderedIds);
        }
        audit(actor, "MASTER_CATEGORY_REORDERED", "CATEGORY", null,
                Map.of("count", String.valueOf(orderedIds == null ? 0 : orderedIds.size())));
        return content.categories();
    }

    private String language(String lang) {
        return languageContext.resolve(lang);
    }

    private String source(Map<String, Map<String, String>> provided, String field, String fallback) {
        String translated = translations.source(provided, field, null);
        return firstNonBlank(translated, fallback);
    }

    private String resolveCode(CategoryRequest request) {
        // DEC-01: a category code is generated when the caller sends neither a
        // code nor a slug; the name is the only business input required.
        String value = notBlank(request.code()) ? request.code()
                : notBlank(request.slug()) ? request.slug()
                : GeneratedMasterCodes.generate("CAT",
                        firstNonBlank(firstNonBlank(request.nameEn(), request.labelEn()), request.name()));
        return value.trim();
    }

    private String resolveLabelEn(CategoryRequest request) {
        String value = notBlank(request.nameEn()) ? request.nameEn() : request.labelEn();
        return value == null ? "" : value.trim();
    }

    private void audit(CurrentUser actor, String action, String entityType, UUID entityId,
                       Map<String, String> metadata) {
        auditService.record(actor, action, entityType,
                entityId == null ? null : entityId.toString(), null, metadata, null, null);
    }
}
