package com.truereport.technician;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.truereport.shared.error.ApiException;
import com.truereport.shared.i18n.ContentTranslationService;
import com.truereport.shared.i18n.LanguageCatalog;
import com.truereport.technician.TechnicianStore.ChecklistRow;
import com.truereport.technician.TechnicianStore.EvidenceRuleRow;
import com.truereport.technician.TechnicianStore.GradeBoundaryRow;
import com.truereport.technician.TechnicianStore.IssueFieldRow;
import com.truereport.technician.TechnicianStore.ItemRow;
import com.truereport.technician.TechnicianStore.JobRow;
import com.truereport.technician.TechnicianStore.MeasureBandRow;
import com.truereport.technician.TechnicianStore.OptionRow;
import com.truereport.technician.TechnicianStore.ScoreBandRow;
import com.truereport.technician.TechnicianStore.ScoringRuleRow;
import com.truereport.technician.TechnicianStore.StageRow;
import com.truereport.technician.api.TechnicianDtos.CategoryDto;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * M1-12: the job checklist snapshot is pinned at job creation (both actor
 * kinds, including the offline-replay create) and every execution surface
 * reads only that pin afterwards.
 *
 * <p>Guarantees:</p>
 * <ul>
 *   <li>the pin freezes the entire executed configuration - template
 *       structure, item versions, labels, options, bands, units, evidence
 *       rules, field roles, reason codes, stages, resolved translations for
 *       every served language, category weights, the scoring rule and the
 *       grade boundaries;</li>
 *   <li>a pin row that exists but does not verify (content hash, template
 *       version or readability) is a hard conflict - live configuration is
 *       never served in its place;</li>
 *   <li>jobs created before this card (no pin row) are repaired on first
 *       read from the job's own template version; the unique key on
 *       {@code platform_job_checklists.job_id} decides concurrent repairs -
 *       the loser re-reads the winner's row.</li>
 * </ul>
 */
@Service
public class JobSnapshotPinService {

    /** v2 = template fields/stages frozen; v3 adds translations and scoring. */
    static final int SCHEMA_VERSION = 3;

    static final String CONFLICT_CODE = "SNAPSHOT_PIN_CONFLICT";

    private final TechnicianStore store;
    private final ContentTranslationService contentTranslations;
    private final LanguageCatalog languages;
    private final ObjectMapper objectMapper;

    public JobSnapshotPinService(TechnicianStore store,
                                 ContentTranslationService contentTranslations,
                                 LanguageCatalog languages,
                                 ObjectMapper objectMapper) {
        this.store = store;
        this.contentTranslations = contentTranslations;
        this.languages = languages;
        this.objectMapper = objectMapper;
    }

    // --------------------------------------------------------------- records

    public record IssueFieldDef(IssueFieldRow row, List<OptionRow> options,
                                List<String> unitCodes) {
    }

    public record ItemConfig(ItemRow item, List<ScoreBandRow> scoreBands,
                             List<EvidenceRuleRow> evidenceRules,
                             List<IssueFieldDef> issueFields,
                             List<MeasureBandRow> measurementBands) {
    }

    /** One resolved translation frozen into the pin (served language included). */
    public record PinnedTranslation(String entityType, String entityId, String field,
                                    String lang, String body) {
    }

    /**
     * The scoring inputs frozen at pin time: per-category weights, the active
     * scoring rule and its grade boundaries. Scoring never reads the live rows
     * once this is pinned.
     */
    public record PinnedScoring(Map<String, BigDecimal> categoryWeights,
                                ScoringRuleRow scoringRule,
                                List<GradeBoundaryRow> gradeBoundaries) {
    }

    public record PinnedChecklist(List<CategoryDto> categories, List<ItemRow> items,
                                  Map<String, ItemConfig> configs, String snapshotHash,
                                  List<StageRow> stages,
                                  List<PinnedTranslation> translations,
                                  PinnedScoring scoring) {

        /** True for v3 pins (the translation set is frozen, even when empty). */
        public boolean hasTranslations() {
            return translations != null;
        }

        public String translation(String lang, String entityType, String entityId, String field) {
            if (translations == null) {
                return null;
            }
            for (PinnedTranslation row : translations) {
                if (row.lang().equals(lang) && row.entityType().equals(entityType)
                        && row.entityId().equals(entityId) && row.field().equals(field)) {
                    return row.body();
                }
            }
            return null;
        }
    }

    /**
     * The stored JSON shape. Unknown fields are ignored so a pin written by a
     * newer schema is still readable (missing sections stay null = legacy).
     */
    @JsonIgnoreProperties(ignoreUnknown = true)
    private record PinnedSnapshotPayload(int schemaVersion, String templateVersionId,
                                         List<CategoryDto> categories,
                                         List<ItemConfig> itemConfigs,
                                         List<StageRow> stages,
                                         List<PinnedTranslation> translations,
                                         PinnedScoring scoring) {
    }

    // ------------------------------------------------------------ pin at creation

    /**
     * Pins the snapshot for a freshly created job, in the creator's
     * transaction. Never re-pins: if a row already exists (replay of the same
     * create, repair race) the stored winner is verified and returned.
     */
    @Transactional
    public PinnedChecklist pinAtCreation(String jobId, String templateVersionId) {
        Optional<ChecklistRow> existing = store.checklist(jobId);
        if (existing.isPresent()) {
            return verify(existing.get(), jobId, templateVersionId);
        }
        PinnedSnapshotPayload payload = buildPayload(templateVersionId);
        String snapshotJson = json(payload);
        return persistOrWinner(jobId, templateVersionId, snapshotJson, sha256(snapshotJson));
    }

    // ---------------------------------------------------------------- read pin

    /**
     * The job's pinned snapshot. Legacy jobs (created before M1-12) have no
     * pin row: the first read repairs them from the job's own template
     * version. An existing pin is verified, never replaced - a mismatch is a
     * 409 conflict that needs administrator resolution.
     */
    @Transactional
    public PinnedChecklist require(JobRow job) {
        Optional<ChecklistRow> stored = store.checklist(job.id());
        if (stored.isPresent()) {
            return verify(stored.get(), job.id(), job.templateVersionId());
        }
        PinnedSnapshotPayload payload = buildPayload(job.templateVersionId());
        String snapshotJson = json(payload);
        return persistOrWinner(job.id(), job.templateVersionId(), snapshotJson,
                sha256(snapshotJson));
    }

    /**
     * Lenient metadata for job lists: the pinned item count when the pin is
     * readable, otherwise the live count. Execution surfaces never use this -
     * they call {@link #require} and fail on a bad pin.
     */
    @Transactional(readOnly = true)
    public int itemCount(JobRow job) {
        Optional<ChecklistRow> stored = store.checklist(job.id());
        if (stored.isPresent()) {
            try {
                JsonNode tree = objectMapper.readTree(stored.get().snapshotJson());
                if (tree.path("schemaVersion").asInt(0) >= 2) {
                    PinnedSnapshotPayload payload =
                            objectMapper.treeToValue(tree, PinnedSnapshotPayload.class);
                    if (payload != null && payload.itemConfigs() != null) {
                        return payload.itemConfigs().size();
                    }
                }
            } catch (JsonProcessingException ignored) {
                // metadata only: fall through to the live count
            }
        }
        return store.templateItemCount(job.templateVersionId());
    }

    // ------------------------------------------------------------- internals

    /**
     * One INSERT guarded by the {@code uq_platform_job_checklist} unique key:
     * a concurrent repair loses the race, re-reads the winner's row (locking
     * read - a plain read could miss a row committed after its read view) and
     * serves it instead of overwriting or failing.
     */
    PinnedChecklist persistOrWinner(String jobId, String templateVersionId, String snapshotJson,
                                    String hash) {
        ChecklistRow row;
        try {
            store.insertChecklist(jobId, templateVersionId, snapshotJson, hash);
            row = store.checklist(jobId).orElseThrow(() ->
                    new IllegalStateException("Pinned checklist missing after insert: " + jobId));
        } catch (DataIntegrityViolationException race) {
            row = store.lockChecklist(jobId).orElseThrow(() -> race);
        }
        return verify(row, jobId, templateVersionId);
    }

    private PinnedChecklist verify(ChecklistRow row, String jobId, String jobTemplateVersionId) {
        if (row.snapshotJson() == null || !sha256(row.snapshotJson()).equals(row.snapshotHash())) {
            throw pinConflict(jobId, "the stored snapshot hash does not match its content");
        }
        if (!jobTemplateVersionId.equals(row.templateVersionId())) {
            throw pinConflict(jobId, "the stored snapshot belongs to another template version");
        }
        PinnedSnapshotPayload payload;
        try {
            JsonNode tree = objectMapper.readTree(row.snapshotJson());
            if (tree.path("schemaVersion").asInt(0) < 2) {
                throw pinConflict(jobId, "the stored snapshot schema is not readable");
            }
            payload = objectMapper.treeToValue(tree, PinnedSnapshotPayload.class);
        } catch (JsonProcessingException exception) {
            throw pinConflict(jobId, "the stored snapshot is not readable");
        }
        if (payload == null || payload.itemConfigs() == null) {
            throw pinConflict(jobId, "the stored snapshot is incomplete");
        }
        if (!jobTemplateVersionId.equals(payload.templateVersionId())) {
            throw pinConflict(jobId, "the stored snapshot payload names another template version");
        }
        return parsed(payload, row.snapshotHash());
    }

    private PinnedChecklist parsed(PinnedSnapshotPayload payload, String hash) {
        List<ItemRow> items = new ArrayList<>(payload.itemConfigs().size());
        Map<String, ItemConfig> configs = new LinkedHashMap<>();
        for (ItemConfig entry : payload.itemConfigs()) {
            items.add(entry.item());
            configs.put(entry.item().itemCode(), entry);
        }
        List<CategoryDto> categories = payload.categories() == null
                ? categories(items) : payload.categories();
        List<StageRow> stages = payload.stages() == null ? List.of() : payload.stages();
        return new PinnedChecklist(categories, items, configs, hash, stages,
                payload.translations(), payload.scoring());
    }

    private PinnedSnapshotPayload buildPayload(String templateVersionId) {
        List<ItemRow> items = store.items(templateVersionId);
        Map<String, ItemConfig> configs = new LinkedHashMap<>();
        for (ItemRow item : items) {
            configs.put(item.itemCode(), config(item));
        }
        List<CategoryDto> categories = categories(items);
        return new PinnedSnapshotPayload(SCHEMA_VERSION, templateVersionId, categories,
                new ArrayList<>(configs.values()), store.stages(templateVersionId),
                translations(items, configs, categories), scoring(items));
    }

    private ItemConfig config(ItemRow item) {
        List<IssueFieldDef> fields = new ArrayList<>();
        for (IssueFieldRow field : store.issueFields(item.itemVersionId())) {
            fields.add(new IssueFieldDef(field,
                    store.options(field.id(), field.optionSetId()),
                    store.unitCodes(field.unitSetId())));
        }
        return new ItemConfig(item, store.scoreBands(item.itemVersionId()),
                store.evidenceRules(item.templateVersionId(), item.itemVersionId()), fields,
                store.measurementBands(item.itemVersionId()));
    }

    private List<CategoryDto> categories(List<ItemRow> items) {
        Map<String, CategoryDto> categories = new LinkedHashMap<>();
        for (ItemRow item : items) {
            categories.computeIfAbsent(item.categoryCode(), code -> new CategoryDto(
                    code, item.categoryNameEn(), item.categoryNameAr(), iconCode(code),
                    item.categorySortOrder()));
        }
        return categories.values().stream()
                .sorted(Comparator.comparingInt(CategoryDto::sortOrder)
                        .thenComparing(CategoryDto::code))
                .toList();
    }

    private static String iconCode(String categoryCode) {
        if (categoryCode == null) {
            return null;
        }
        return categoryCode.trim().toLowerCase(java.util.Locale.ROOT)
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+|-+$", "");
    }

    /**
     * Resolves the checklist translations for every served language at pin
     * time and stores the resolved bodies. A later translation edit (or a
     * later language addition) never rewrites an existing job.
     */
    private List<PinnedTranslation> translations(List<ItemRow> items,
                                                 Map<String, ItemConfig> configs,
                                                 List<CategoryDto> categories) {
        Map<String, Map<String, String>> itemEnglish = new LinkedHashMap<>();
        for (ItemRow item : items) {
            itemEnglish.put(item.itemVersionId(), Map.of(
                    "label", safe(item.labelEn()),
                    "instruction", safe(item.instructionEn()),
                    "standardSpec", safe(item.standardSpecEn())));
        }
        Map<String, Map<String, String>> optionEnglish = new LinkedHashMap<>();
        for (ItemConfig config : configs.values()) {
            for (IssueFieldDef field : config.issueFields()) {
                for (OptionRow option : field.options()) {
                    optionEnglish.put(option.id(), Map.of("label", safe(option.labelEn())));
                }
            }
        }
        Map<String, String> categoryIdByCode = new LinkedHashMap<>();
        for (ItemRow item : items) {
            categoryIdByCode.putIfAbsent(item.categoryCode(), item.categoryId());
        }
        Map<String, Map<String, String>> categoryEnglish = new LinkedHashMap<>();
        for (CategoryDto category : categories) {
            String categoryId = categoryIdByCode.get(category.code());
            if (categoryId != null) {
                categoryEnglish.put(categoryId, Map.of("name", safe(category.nameEn())));
            }
        }
        List<PinnedTranslation> rows = new ArrayList<>();
        for (String lang : languages.languages()) {
            if (lang.equals(languages.defaultLanguage())) {
                continue;
            }
            collect(rows, "ITEM", lang,
                    contentTranslations.resolveMany("ITEM", itemEnglish, lang));
            collect(rows, "OPTION_VALUE", lang,
                    contentTranslations.resolveMany("OPTION_VALUE", optionEnglish, lang));
            if (!categoryEnglish.isEmpty()) {
                collect(rows, "CATEGORY", lang,
                        contentTranslations.resolveMany("CATEGORY", categoryEnglish, lang));
            }
        }
        return rows;
    }

    private static void collect(List<PinnedTranslation> rows, String entityType, String lang,
                                Map<String, Map<String, String>> resolved) {
        resolved.forEach((entityId, fields) -> fields.forEach((field, body) ->
                rows.add(new PinnedTranslation(entityType, entityId, field, lang, body))));
    }

    private PinnedScoring scoring(List<ItemRow> items) {
        Map<String, BigDecimal> weights = new LinkedHashMap<>();
        for (ItemRow item : items) {
            if (item.categoryId() != null) {
                weights.computeIfAbsent(item.categoryId(), store::categoryWeight);
            }
        }
        ScoringRuleRow rule = store.activeScoringRule().orElse(null);
        List<GradeBoundaryRow> boundaries = rule == null
                ? List.of() : store.gradeBoundaries(rule.id());
        return new PinnedScoring(weights, rule, boundaries);
    }

    private static ApiException pinConflict(String jobId, String detail) {
        return new ApiException(HttpStatus.CONFLICT, CONFLICT_CODE,
                "error.technician.snapshotPinConflict",
                "The checklist snapshot for job " + jobId + " cannot be served ("
                        + detail + "); an administrator must resolve it");
    }

    private String json(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (JsonProcessingException exception) {
            throw new IllegalStateException("Unable to serialize pinned snapshot", exception);
        }
    }

    private static String safe(String value) {
        return value == null ? "" : value;
    }

    static String sha256(String value) {
        return sha256(value.getBytes(StandardCharsets.UTF_8));
    }

    static String sha256(byte[] value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value));
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException("SHA-256 is unavailable", exception);
        }
    }
}
