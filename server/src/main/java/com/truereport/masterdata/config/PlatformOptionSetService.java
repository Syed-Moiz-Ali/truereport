package com.truereport.masterdata.config;

import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetCapabilities;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionSetRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueDto;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueRequest;
import com.truereport.masterdata.config.PlatformMasterDtos.OptionValueUpdateRequest;
import com.truereport.localization.DynamicContentTranslations;
import com.truereport.masterdata.GeneratedMasterCodes;
import com.truereport.shared.audit.FieldAuditService;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import com.truereport.shared.i18n.OptionLabelKeys;
import com.truereport.localization.TranslationGate;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.OrgPermission;
import com.truereport.shared.security.PlatformPermission;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

@Service
public class PlatformOptionSetService {

    /** Bounded attempts when a concurrent writer takes a generated code first. */
    private static final int CODE_ATTEMPTS = 5;

    private final OptionSetRepository repository;
    private final FieldAuditService audit;
    private final TranslationGate translationGate;
    private final DynamicContentTranslations translations;
    private final ContentLocalizer localizer;
    private final com.truereport.shared.i18n.RequestLanguageContext languageContext;
    private final com.truereport.shared.i18n.ContentAuthoring authoring;

    public PlatformOptionSetService(OptionSetRepository repository, FieldAuditService audit,
                                    TranslationGate translationGate,
                                    DynamicContentTranslations translations,
                                    ContentLocalizer localizer,
                                    com.truereport.shared.i18n.RequestLanguageContext languageContext,
                                    com.truereport.shared.i18n.ContentAuthoring authoring) {
        this.repository = repository;
        this.audit = audit;
        this.translationGate = translationGate;
        this.translations = translations;
        this.localizer = localizer;
        this.languageContext = languageContext;
        this.authoring = authoring;
    }

    @Transactional(readOnly = true)
    public List<OptionSetDto> list(CurrentUser actor, String issueFieldId) {
        List<OptionSetDto> sets = issueFieldId == null || issueFieldId.isBlank()
                ? repository.findAll()
                : repository.findByDomainKey(OptionSetScopes.forField(issueFieldId));
        return localizer.optionSets(sets, languageContext.activeLanguage())
                .stream()
                .filter(dto -> isVisible(dto, actor))
                .map(dto -> withCapabilities(dto, actor))
                .toList();
    }

    /**
     * O5-01 tenant listing: same visibility rule (global + own organisation),
     * entered only by an organisation-scoped role. The org id always comes
     * from the session - no request carries an organisation.
     */
    @Transactional(readOnly = true)
    public List<OptionSetDto> listForOrg(CurrentUser actor, String issueFieldId) {
        requireOrgRole(actor);
        return list(actor, issueFieldId);
    }

    @Transactional(readOnly = true)
    public OptionSetDto get(String id, CurrentUser actor) {
        return withCapabilities(localizer.optionSet(
                requireVisible(repository.findById(id).orElseThrow(ApiException::notFound), actor),
                languageContext.activeLanguage()), actor);
    }

    @Transactional(readOnly = true)
    public List<OptionValueDto> values(CurrentUser actor, String id) {
        requireVisible(repository.findById(id).orElseThrow(ApiException::notFound), actor);
        return localizer.optionValues(repository.values(id), languageContext.activeLanguage());
    }

    @Transactional
    public OptionSetDto create(CurrentUser actor, OptionSetRequest request, HttpServletRequest http) {
        UUID ownerOrganisationId = createOwner(actor);
        String kind = normalizeKind(request.setKind());
        requireBusinessKind(kind, "created by clients");
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), request.nameEn())
                : source(request.translations(), "name", firstNonBlank(request.name(), request.nameEn()));
        if (name == null) {
            throw ApiException.validation("NAME_REQUIRED", "Name is required",
                    List.of(FieldIssue.of("name", "REQUIRED", "error.field.invalid")));
        }
        String targetStatus = normalizeStatus(request.status());
        String domainKey = normalizeFieldDomainKey(request.domainKey());
        int sortOrder = request.sortOrder() == null ? 0 : request.sortOrder();
        String status = targetStatus == null ? "ACTIVE" : targetStatus;
        String requestedCode = blankToNull(request.code());
        // DEC-01: the backend owns the code; a caller-sent code stays accepted.
        OptionSetDto created = requestedCode != null
                ? insertRequestedCode(requestedCode, name, request.translations(), sortOrder,
                        status, kind, domainKey, ownerOrganisationId)
                : insertGeneratedCode(actor, request.copyOf(), name, request.translations(),
                        sortOrder, status, kind, domainKey, ownerOrganisationId);
        authoring.publish("OPTION_SET", created.id(), Map.of("name", name));
        audit.record(actor, "OPTION_SET_CREATED", "OPTION_SET", created.id(), null, created, null, http);
        return withCapabilities(created, actor);
    }

    private OptionSetDto insertRequestedCode(String requestedCode, String name,
                                             Map<String, Map<String, String>> translations,
                                             int sortOrder, String status, String kind,
                                             String domainKey, UUID ownerOrganisationId) {
        String code = requireCode(requestedCode);
        if (repository.findByCode(code).isPresent()) {
            throw ApiException.conflict("OPTION_SET_EXISTS", "Option set code already exists");
        }
        return repository.insert(code, name, translations, sortOrder, status, kind, domainKey,
                ownerOrganisationId);
    }

    /**
     * DEC-01: server-generated code. A {@code copyOf} source keeps the readable
     * {@code _COPY} family (the source must be visible to the caller, so a
     * cross-tenant duplicate is the same neutral 404 as every other id).
     *
     * <p>{@code uq_platform_option_set_code} is global, so two duplicates of the
     * same source can race between the existence check and the insert. The
     * loser catches the duplicate-key statement error and retries the next
     * candidate on the same transaction - MySQL does not abort a transaction on
     * a duplicate-key error, and the failed INSERT wrote nothing (the
     * translation overlays are saved only after it succeeds).</p>
     */
    private OptionSetDto insertGeneratedCode(CurrentUser actor, String copyOf, String name,
                                             Map<String, Map<String, String>> translations,
                                             int sortOrder, String status, String kind,
                                             String domainKey, UUID ownerOrganisationId) {
        OptionSetDto source = null;
        String sourceId = blankToNull(copyOf);
        if (sourceId != null) {
            source = requireVisible(
                    repository.findById(sourceId).orElseThrow(ApiException::notFound), actor);
        }
        for (int attempt = 0; attempt < CODE_ATTEMPTS; attempt++) {
            String code = source == null
                    ? GeneratedMasterCodes.generate("SET", name)
                    : copyCode(source.code(), attempt);
            if (repository.findByCode(code).isPresent()) {
                continue;
            }
            try {
                return repository.insert(code, name, translations, sortOrder, status, kind,
                        domainKey, ownerOrganisationId);
            } catch (DuplicateKeyException concurrentWriter) {
                // Another transaction took the candidate: try the next one.
            }
        }
        throw ApiException.conflict("OPTION_SET_EXISTS", "Option set code already exists");
    }

    /** {@code BASE_COPY}, then {@code BASE_COPY2}, ... within VARCHAR(60). */
    private static String copyCode(String sourceCode, int attempt) {
        String root = sourceCode == null || sourceCode.isBlank()
                ? "SET" : sourceCode.trim().toUpperCase(Locale.ROOT);
        String suffix = attempt == 0 ? "_COPY" : "_COPY" + (attempt + 1);
        int keep = Math.min(root.length(), 60 - suffix.length());
        return root.substring(0, keep) + suffix;
    }

    @Transactional
    public OptionSetDto update(CurrentUser actor, String id, OptionSetRequest request,
                               HttpServletRequest http) {
        OptionSetDto existing = repository.findById(id).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, existing);
        requireBusinessKind(existing.setKind(), "renamed or updated by clients");
        if (existing.codeLocked()) {
            throw codesLocked();
        }
        String name = request.translations() == null || request.translations().get("name") == null
                ? firstNonBlank(request.name(), request.nameEn()) : source(request.translations(), "name", firstNonBlank(request.name(), request.nameEn()));
        String targetStatus = normalizeStatus(request.status());
        if ("RETIRED".equals(targetStatus)) {
            throw ApiException.unprocessable("OPTION_SET_RETIRE_REQUIRED",
                    "Retire an option set through the retire endpoint");
        }
        if (statusChangeToActive(existing.status(), targetStatus)) {
            translationGate.requireOverlaysApproved("OPTION_SET", id);
        }
        String domainKey = normalizeFieldDomainKey(request.domainKey());
        if (domainKey != null && !domainKey.equalsIgnoreCase(existing.domainKey())
                && repository.optionSetInUse(id)) {
            throw ApiException.conflict("OPTION_SET_IN_USE",
                    "An option set in use cannot be re-scoped to another field");
        }
        repository.update(id, name,
                request.translations(),
                request.sortOrder(), targetStatus, domainKey);
        OptionSetDto updated = repository.findById(id).orElse(existing);
        authoring.publish("OPTION_SET", id, Map.of("name", name == null ? updated.name() : name));
        audit.record(actor, "OPTION_SET_UPDATED", "OPTION_SET", id, existing, updated, null, http);
        return withCapabilities(updated, actor);
    }

    @Transactional
    public OptionSetDto retire(CurrentUser actor, String id, HttpServletRequest http) {
        OptionSetDto existing = repository.findById(id).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, existing);
        requireBusinessKind(existing.setKind(), "retired by clients");
        if (existing.codeLocked()) {
            throw codesLocked();
        }
        repository.retire(id);
        OptionSetDto updated = repository.findById(id).orElse(existing);
        audit.record(actor, "OPTION_SET_RETIRED", "OPTION_SET", id, existing, updated, null, http);
        return withCapabilities(updated, actor);
    }

    @Transactional
    public OptionValueDto addValue(CurrentUser actor, String setId, OptionValueRequest request,
                                   HttpServletRequest http) {
        OptionSetDto set = repository.findById(setId).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, set);
        requireBusinessKind(set.setKind(), "edited by clients");
        if (set.codeLocked()) {
            throw codesLocked();
        }
        translationGate.requireNewContentAllowed("Option value");
        String label = firstNonBlank(request.label(), source(request.translations(), "label", request.labelEn()));
        translations.requireEnglishSource("label", label);
        // DEC-01: the backend owns the code; a caller-sent code stays accepted.
        String code = request.code() != null && !request.code().isBlank()
                ? requireCode(request.code())
                : GeneratedMasterCodes.generate("VAL", label);
        if (repository.findValueByCode(setId, code).isPresent()) {
            throw ApiException.conflict("OPTION_VALUE_EXISTS", "Option value code already exists");
        }
        Map<String, Map<String, String>> valueTranslations = request.translations();
        boolean allLiveProvided = translationGate.translationProvidedForLive(
                valueTranslations, "label");
        String labelKey = resolveLabelKey(request.labelKey(), set.code(), code, null);
        OptionValueDto created = repository.insertValue(setId, code, label.trim(), labelKey,
                valueTranslations, request.sortOrder() == null ? 0 : request.sortOrder(),
                request.metadataJson(), allLiveProvided ? "ACTIVE" : "DRAFT");
        OptionValueDto result = repository.findValue(created.id()).orElse(created);
        authoring.publish("OPTION_VALUE", result.id(), Map.of("label", label.trim()));
        audit.record(actor, "OPTION_VALUE_CREATED", "OPTION_VALUE", result.id(), null, result, null, http);
        return result;
    }

    @Transactional
    public OptionValueDto updateValue(CurrentUser actor, String setId, String valueId,
                                      OptionValueUpdateRequest request, HttpServletRequest http) {
        OptionSetDto set = repository.findById(setId).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, set);
        requireBusinessKind(set.setKind(), "edited by clients");
        OptionValueDto existing = repository.findValue(valueId).orElseThrow(ApiException::notFound);
        if (set.codeLocked() && request.status() != null && !request.status().isBlank()
                && !request.status().trim().equalsIgnoreCase(existing.status())) {
            throw codesLocked();
        }
        String label = request.translations() == null || request.translations().get("label") == null
                ? firstNonBlank(request.label(), request.labelEn()) : source(request.translations(), "label", firstNonBlank(request.label(), request.labelEn()));
        String targetStatus = normalizeStatus(request.status());
        if (statusChangeToActive(existing.status(), targetStatus)) {
            translationGate.requireOverlaysApproved("OPTION_VALUE", valueId);
        }
        String labelKey = resolveLabelKey(request.labelKey(), set.code(), existing.code(),
                existing.labelKey());
        repository.updateValue(valueId, label, labelKey,
                request.translations(), request.sortOrder(),
                request.metadataJson(), targetStatus);
        OptionValueDto updated = repository.findValue(valueId).orElse(existing);
        authoring.publish("OPTION_VALUE", valueId,
                Map.of("label", label == null ? updated.label() : label));
        audit.record(actor, "OPTION_VALUE_UPDATED", "OPTION_VALUE", valueId, existing, updated, null, http);
        return updated;
    }

    @Transactional
    public OptionValueDto retireValue(CurrentUser actor, String setId, String valueId,
                                      String replacementCode, HttpServletRequest http) {
        OptionSetDto set = repository.findById(setId).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, set);
        requireBusinessKind(set.setKind(), "edited by clients");
        if (set.codeLocked()) {
            throw codesLocked();
        }
        // QB-3 additive alias (D6): the path segment accepts either the value
        // ID (kept) or its code. Codes are resolved within the set so
        // `/values/QA-V-001/retire` works alongside `/values/{id}/retire`.
        OptionValueDto existing = repository.findValue(valueId).orElse(null);
        if (existing == null && valueId != null) {
            existing = repository.findValueByCode(setId, valueId.trim().toUpperCase(Locale.ROOT))
                    .orElse(null);
        }
        if (existing == null) {
            throw ApiException.notFound();
        }
        String resolvedId = existing.id();
        if (repository.valueInUse(resolvedId)) {
            if (replacementCode == null || replacementCode.isBlank()) {
                throw ApiException.conflict("OPTION_IN_USE",
                        "Option value is in use; provide a replacement code before retiring");
            }
            OptionValueDto replacement = repository.findValueByCode(setId, replacementCode)
                    .orElseThrow(() -> ApiException.unprocessable("OPTION_REPLACEMENT_NOT_FOUND",
                            "Replacement option value was not found"));
            repository.replaceInUse(resolvedId, replacement.id());
        }
        repository.retireValue(resolvedId);
        OptionValueDto updated = repository.findValue(resolvedId).orElse(existing);
        audit.record(actor, "OPTION_VALUE_RETIRED", "OPTION_VALUE", resolvedId, existing, updated, null, http);
        return updated;
    }

    @Transactional
    public List<OptionValueDto> reorderValues(CurrentUser actor, String setId,
                                              List<String> orderedIds) {
        OptionSetDto set = repository.findById(setId).orElseThrow(ApiException::notFound);
        requireSetWrite(actor, set);
        requireBusinessKind(set.setKind(), "reordered by clients");
        if (orderedIds != null && !orderedIds.isEmpty()) {
            repository.reorderValues(setId, orderedIds);
        }
        return repository.values(setId);
    }

    private static ApiException codesLocked() {
        return ApiException.unprocessable("OPTION_SET_CODES_LOCKED",
                "Codes are backend-defined for this option set");
    }

    /** Defaults to the legacy CHECKLIST kind; only known kinds are accepted. */
    private static String normalizeKind(String requested) {
        if (requested == null || requested.isBlank()) {
            return "CHECKLIST";
        }
        String kind = requested.trim().toUpperCase(Locale.ROOT);
        if (!List.of("BUSINESS", "CHECKLIST", "STATUS", "ENUM").contains(kind)) {
            throw ApiException.validation("OPTION_SET_KIND_INVALID",
                    "Unknown option set kind",
                    List.of(FieldIssue.of("setKind", "INVALID", "error.field.invalid")));
        }
        return kind;
    }

    /**
     * STATUS/ENUM sets are backend-owned taxonomy: every write is refused with
     * the kind named. BUSINESS/CHECKLIST sets remain admin-managed.
     */
    private static void requireBusinessKind(String kind, String action) {
        if (OptionSetCapabilities.isBusinessKind(kind)) {
            return;
        }
        String normalized = kind.trim().toUpperCase(Locale.ROOT);
        throw ApiException.unprocessable("OPTION_SET_BACKEND_DEFINED",
                        normalized + " option sets are backend-defined and cannot be " + action)
                .property("kind", normalized)
                .property("reason", "BACKEND_LOCKED");
    }

    /**
     * O3-02: the only client-settable domain scope is field-specific
     * ({@code FIELD:{issueFieldId}}), and the field must exist. Issue fields
     * are platform master data, so the field id namespace is the whole
     * context check available before tenant ownership (O5).
     */
    private String normalizeFieldDomainKey(String requested) {
        String value = blankToNull(requested);
        if (value == null) {
            return null;
        }
        String fieldId = OptionSetScopes.fieldId(value);
        if (fieldId == null || fieldId.isBlank()) {
            throw ApiException.unprocessable("OPTION_SET_DOMAIN_KEY_INVALID",
                    "Only field-specific domain keys are supported (FIELD:{issueFieldId})");
        }
        if (!repository.issueFieldExists(fieldId)) {
            throw ApiException.unprocessable("OPTION_SET_FIELD_UNKNOWN",
                            "Field-scoped option set must reference an existing issue field")
                    .property("fieldId", fieldId);
        }
        return OptionSetScopes.forField(fieldId);
    }

    // ------------------------------------------------------- O5-01 ownership

    /** Platform authority (any PLATFORM_* sub-role) sees every option set. */
    private static boolean isPlatformCaller(CurrentUser actor) {
        return actor != null && actor.platformRole() != null;
    }

    /**
     * O5-01 visibility rule (§18): platform admins see all; a tenant sees
     * platform-global sets (no owner) plus its own organisation's sets.
     * Another organisation's set is indistinguishable from a missing one.
     */
    private static boolean isVisible(OptionSetDto set, CurrentUser actor) {
        if (set == null) {
            return false;
        }
        if (isPlatformCaller(actor)) {
            return true;
        }
        String owner = set.organisationId();
        if (owner == null || owner.isBlank()) {
            return true;
        }
        return actor != null && actor.organisationId() != null
                && owner.equals(actor.organisationId().toString());
    }

    private static OptionSetDto requireVisible(OptionSetDto set, CurrentUser actor) {
        if (!isVisible(set, actor)) {
            throw ApiException.notFound();
        }
        return set;
    }

    /**
     * O5-01 write rule: platform-global sets are platform-OWNER only;
     * tenant-owned sets are writable only by their organisation's
     * OWNER/ADMIN. Visibility is checked first, so a cross-tenant id is a
     * neutral 404, and a tenant touching a global set gets the plain 403.
     */
    private static void requireSetWrite(CurrentUser actor, OptionSetDto set) {
        requireVisible(set, actor);
        if (isGlobal(set)) {
            actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
            return;
        }
        if (!ownsSet(actor, set)) {
            throw ApiException.forbidden();
        }
        actor.requireOrgPermission(OrgPermission.ORG_OPTION_SETS);
    }

    /** O5-01 create owner: the session organisation for tenants, NULL for platform. */
    private static UUID createOwner(CurrentUser actor) {
        if (isPlatformCaller(actor)) {
            actor.requirePlatformPermission(PlatformPermission.MASTER_WRITE);
            return null;
        }
        actor.requireOrgPermission(OrgPermission.ORG_OPTION_SETS);
        return actor.requireOrg();
    }

    /** Tenant entry point: an organisation-scoped role is required to manage org sets. */
    private static void requireOrgRole(CurrentUser actor) {
        if (actor == null || actor.effectiveOrgRole() == null) {
            throw ApiException.forbidden();
        }
        actor.requireOrg();
    }

    private static boolean isGlobal(OptionSetDto set) {
        return set.organisationId() == null || set.organisationId().isBlank();
    }

    private static boolean ownsSet(CurrentUser actor, OptionSetDto set) {
        return actor != null && actor.organisationId() != null
                && !isGlobal(set)
                && set.organisationId().equals(actor.organisationId().toString());
    }

    /** Fills caller-dependent capabilities onto a set read from the repository. */
    private static OptionSetDto withCapabilities(OptionSetDto dto, CurrentUser actor) {
        return dto.withCapabilities(
                OptionSetCapabilities.of(dto.setKind(), dto.codeLocked(), canWrite(dto, actor)));
    }

    private static boolean canWrite(OptionSetDto set, CurrentUser actor) {
        if (!isVisible(set, actor)) {
            return false;
        }
        if (isGlobal(set)) {
            return actor != null && PlatformPermission.forRole(actor.platformRole())
                    .contains(PlatformPermission.MASTER_WRITE);
        }
        return ownsSet(actor, set) && actor.hasOrgPermission(OrgPermission.ORG_OPTION_SETS);
    }

    private static String normalizeStatus(String status) {
        if (status == null || status.isBlank()) {
            return null;
        }
        String normalized = status.trim().toUpperCase(Locale.ROOT);
        if (!List.of("ACTIVE", "DRAFT", "RETIRED").contains(normalized)) {
            throw ApiException.unprocessable("INVALID_STATUS", "Invalid status");
        }
        return normalized;
    }

    private static boolean statusChangeToActive(String current, String target) {
        return "ACTIVE".equals(target) && !"ACTIVE".equals(current);
    }

    private static String requireCode(String code) {
        if (code == null || code.isBlank()) {
            throw ApiException.validation("CODE_REQUIRED", "Code is required",
                    List.of(FieldIssue.of("code", "REQUIRED", "error.field.invalid")));
        }
        return code.trim().toUpperCase(Locale.ROOT);
    }

    /**
     * An explicit key wins; otherwise an existing key is kept and a new value
     * gets the deterministic {@code option.<set>.<value>} convention.
     */
    private static String resolveLabelKey(String requested, String setCode, String valueCode,
                                          String current) {
        String explicit = blankToNull(requested);
        if (explicit != null) {
            if (!OptionLabelKeys.isValid(explicit)) {
                throw ApiException.validation("LABEL_KEY_INVALID",
                        "Option label key must be a dotted lowerCamel catalog key",
                        List.of(FieldIssue.of("labelKey", "INVALID",
                                "error.optionValue.labelKeyInvalid")));
            }
            return explicit;
        }
        String existing = blankToNull(current);
        return existing == null ? OptionLabelKeys.generate(setCode, valueCode) : existing;
    }

    private String source(Map<String, Map<String, String>> provided, String field, String legacyEn) {
        String translated = translations.source(provided, field, null);
        return translated == null || translated.isBlank() ? blankToNull(legacyEn) : translated;
    }

    private static String firstNonBlank(String preferred, String fallback) {
        if (preferred != null && !preferred.isBlank()) {
            return preferred.trim();
        }
        return blankToNull(fallback);
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}

