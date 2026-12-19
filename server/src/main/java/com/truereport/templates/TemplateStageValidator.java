package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * TPL4-01: the single validation rule for template-version stages, shared by
 * the platform and workshop save paths and by publish.
 *
 * <p>Structural rules (checked on every save): a stage has a name, ids refer
 * to stages of the same version, and every item version is assigned to at
 * most one stage and exists in the version. Completeness (checked at
 * publish only): once a version HAS stages, every executable item (included
 * item inside an included category) must be assigned to one, otherwise the
 * technician would get a partially grouped checklist.</p>
 */
public final class TemplateStageValidator {

    private TemplateStageValidator() {
    }

    /** One validated stage ready to persist; {@code code} is resolved once. */
    public record PlannedStage(
            String id,
            String code,
            String nameEn,
            String nameAr,
            int sortOrder,
            List<String> itemVersionIds,
            String prerequisiteStageCode
    ) {
        /** Compatibility constructor for callers that predate prerequisites. */
        public PlannedStage(String id, String code, String nameEn, String nameAr, int sortOrder,
                            List<String> itemVersionIds) {
            this(id, code, nameEn, nameAr, sortOrder, itemVersionIds, null);
        }
    }

    private static final int MAX_CODE = 60;
    private static final int MAX_NAME = 200;

    /**
     * Validates and normalises a requested stage list.
     *
     * @param requests           the requested stages (may be null)
     * @param existingCodeById   stage id -> code for the stages currently stored
     *                           on this version (rename keeps the code)
     * @param versionItemVersionIds item versions currently in the version
     * @return ordered planned stages; empty means "no stages configured"
     */
    public static List<PlannedStage> plan(
            List<TemplateStageRequest> requests,
            Map<String, String> existingCodeById,
            Set<String> versionItemVersionIds) {
        List<TemplateStageRequest> rows = requests == null ? List.of() : requests;
        List<FieldIssue> issues = new ArrayList<>();
        Set<String> usedCodes = new LinkedHashSet<>();
        Set<String> usedIds = new LinkedHashSet<>();
        Set<String> assignedItems = new LinkedHashSet<>();
        List<PlannedStage> planned = new ArrayList<>(rows.size());

        for (int i = 0; i < rows.size(); i++) {
            TemplateStageRequest row = rows.get(i);
            String field = "stages[" + i + "]";
            String nameEn = trimToNull(row == null ? null : row.nameEn());
            String nameAr = trimToNull(row == null ? null : row.nameAr());
            String id = trimToNull(row == null ? null : row.id());
            if (nameEn == null) {
                issues.add(FieldIssue.of(field + ".nameEn", "STAGE_NAME_REQUIRED",
                        "error.template.stageNameRequired"));
                continue;
            }
            if (nameEn.length() > MAX_NAME || (nameAr != null && nameAr.length() > MAX_NAME)) {
                issues.add(new FieldIssue(field + ".nameEn", "STAGE_NAME_TOO_LONG",
                        "error.template.stageNameTooLong", null, String.valueOf(MAX_NAME)));
            }
            String code;
            if (id != null) {
                code = existingCodeById.get(id);
                if (code == null) {
                    issues.add(new FieldIssue(field + ".id", "STAGE_ID_UNKNOWN",
                            "error.template.stageUnknown", null, id));
                    continue;
                }
                if (!usedIds.add(id)) {
                    issues.add(new FieldIssue(field + ".id", "STAGE_ID_DUPLICATE",
                            "error.template.stageDuplicate", null, id));
                    continue;
                }
            } else {
                code = uniqueCode(slug(nameEn), usedCodes);
            }
            usedCodes.add(code.toLowerCase(Locale.ROOT));

            List<String> itemVersionIds = row.itemVersionIds() == null
                    ? List.of() : row.itemVersionIds();
            List<String> kept = new ArrayList<>(itemVersionIds.size());
            for (int j = 0; j < itemVersionIds.size(); j++) {
                String itemVersionId = trimToNull(itemVersionIds.get(j));
                String itemField = field + ".itemVersionIds[" + j + "]";
                if (itemVersionId == null) {
                    issues.add(FieldIssue.of(itemField, "STAGE_ITEM_REQUIRED",
                            "error.template.stageItemRequired"));
                    continue;
                }
                if (!versionItemVersionIds.contains(itemVersionId)) {
                    issues.add(new FieldIssue(itemField, "STAGE_ITEM_UNKNOWN",
                            "error.template.stageItemUnknown", null, itemVersionId));
                    continue;
                }
                if (!assignedItems.add(itemVersionId)) {
                    issues.add(new FieldIssue(itemField, "STAGE_ITEM_DUPLICATE",
                            "error.template.stageItemDuplicate", null, itemVersionId));
                    continue;
                }
                kept.add(itemVersionId);
            }
            planned.add(new PlannedStage(id, code, nameEn, nameAr, i, kept,
                    trimToNull(row.prerequisiteStageCode())));
        }
        validatePrerequisites(planned, issues);
        if (!issues.isEmpty()) {
            throw ApiException.validation("TEMPLATE_STAGES_INVALID",
                    "One or more stages are not valid for this template version", issues);
        }
        return planned;
    }

    /**
     * Publish rule: with at least one stage configured, every executable item
     * must belong to exactly one stage. A version without stages is today's
     * behaviour and passes unchanged.
     */
    public static void requireCompleteForPublish(
            List<TemplateStageView> stages, List<String> executableItemVersionIds) {
        if (stages == null || stages.isEmpty()) {
            return;
        }
        Set<String> staged = new LinkedHashSet<>();
        for (TemplateStageView stage : stages) {
            staged.addAll(stage.itemVersionIds());
        }
        List<FieldIssue> issues = new ArrayList<>();
        for (int i = 0; i < executableItemVersionIds.size(); i++) {
            String itemVersionId = executableItemVersionIds.get(i);
            if (!staged.contains(itemVersionId)) {
                issues.add(new FieldIssue("items[" + i + "].itemVersionId",
                        "TEMPLATE_ITEM_UNSTAGED", "error.template.itemUnstaged", null,
                        itemVersionId));
            }
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("TEMPLATE_STAGES_INCOMPLETE",
                    "Every included item must belong to a stage before publishing", issues);
        }
    }

    /**
     * TPL4-02: publish rule for stage prerequisites. A prerequisite must name
     * a stage of the same version, never itself, and the chain must not loop -
     * a stage that can never become executable would silently deadlock the
     * technician. This re-checks stored data because a version can predate
     * the rule or be edited by an older client.
     */
    public static void requireSatisfiablePrerequisites(List<TemplateStageView> stages) {
        List<TemplateStageView> rows = stages == null ? List.of() : stages;
        Map<String, String> prerequisiteByCode = new LinkedHashMap<>();
        for (TemplateStageView stage : rows) {
            prerequisiteByCode.put(stage.code(), stage.prerequisiteStageCode());
        }
        List<FieldIssue> issues = new ArrayList<>();
        for (int i = 0; i < rows.size(); i++) {
            TemplateStageView stage = rows.get(i);
            String prerequisite = trimToNull(stage.prerequisiteStageCode());
            if (prerequisite == null) {
                continue;
            }
            String field = "stages[" + i + "].prerequisiteStageCode";
            if (prerequisite.equals(stage.code())) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_SELF",
                        "error.template.stagePrerequisiteSelf", null, prerequisite));
            } else if (!prerequisiteByCode.containsKey(prerequisite)) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_UNKNOWN",
                        "error.template.stagePrerequisiteUnknown", null, prerequisite));
            } else if (chainLoops(prerequisiteByCode, stage.code())) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_CYCLE",
                        "error.template.stagePrerequisiteCycle", null, prerequisite));
            }
        }
        if (!issues.isEmpty()) {
            throw ApiException.validation("TEMPLATE_STAGES_INVALID",
                    "Stage prerequisites are not satisfiable", issues);
        }
    }

    /** Prerequisite checks for a requested stage list (save path). */
    private static void validatePrerequisites(List<PlannedStage> planned, List<FieldIssue> issues) {
        Map<String, String> prerequisiteByCode = new LinkedHashMap<>();
        for (PlannedStage stage : planned) {
            prerequisiteByCode.put(stage.code(), trimToNull(stage.prerequisiteStageCode()));
        }
        for (int i = 0; i < planned.size(); i++) {
            PlannedStage stage = planned.get(i);
            String prerequisite = trimToNull(stage.prerequisiteStageCode());
            if (prerequisite == null) {
                continue;
            }
            String field = "stages[" + i + "].prerequisiteStageCode";
            if (prerequisite.equals(stage.code())) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_SELF",
                        "error.template.stagePrerequisiteSelf", null, prerequisite));
            } else if (!prerequisiteByCode.containsKey(prerequisite)) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_UNKNOWN",
                        "error.template.stagePrerequisiteUnknown", null, prerequisite));
            } else if (chainLoops(prerequisiteByCode, stage.code())) {
                issues.add(new FieldIssue(field, "STAGE_PREREQUISITE_CYCLE",
                        "error.template.stagePrerequisiteCycle", null, prerequisite));
            }
        }
    }

    /** True when following prerequisites from {@code code} returns to it. */
    private static boolean chainLoops(Map<String, String> prerequisiteByCode, String code) {
        Set<String> seen = new LinkedHashSet<>();
        String current = code;
        while (current != null && seen.add(current)) {
            current = prerequisiteByCode.get(current);
        }
        return current != null;
    }

    /** Lowercase api code from a display name; ASCII-only, dash separated. */
    static String slug(String name) {
        String slug = name == null ? "" : name.trim().toLowerCase(Locale.ROOT)
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+|-+$", "");
        if (slug.isEmpty()) {
            slug = "stage";
        }
        return slug.length() > MAX_CODE ? slug.substring(0, MAX_CODE) : slug;
    }

    private static String uniqueCode(String base, Set<String> usedCodes) {
        if (!usedCodes.contains(base.toLowerCase(Locale.ROOT))) {
            return base;
        }
        for (int n = 2; n < 1000; n++) {
            String suffix = "-" + n;
            String candidate = (base.length() + suffix.length() > MAX_CODE
                    ? base.substring(0, MAX_CODE - suffix.length()) : base) + suffix;
            if (!usedCodes.contains(candidate.toLowerCase(Locale.ROOT))) {
                return candidate;
            }
        }
        return base;
    }

    private static String trimToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
