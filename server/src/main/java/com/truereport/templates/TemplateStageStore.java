package com.truereport.templates;

import com.truereport.shared.uuid.UuidV7;
import com.truereport.templates.TemplateStageValidator.PlannedStage;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * TPL4-01: all SQL for optional template stages (V198). Shared by the
 * platform template repository/service and the workshop template service so
 * there is one read and one write rule.
 *
 * <p>Stage rows belong to a template VERSION and are configuration, not
 * history: a draft copies them from its source version, and a published
 * version is never edited (its stages are frozen with it). Item mappings key
 * on {@code platform_template_items.id} with cascading foreign keys, so
 * replacing items or stages can never leave orphans.</p>
 */
@Repository
public class TemplateStageStore {

    private final JdbcTemplate jdbc;

    public TemplateStageStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Ordered stages of a version with their assigned item versions. */
    public List<TemplateStageView> stages(String templateVersionId) {
        Map<String, List<String>> itemsByStage = new LinkedHashMap<>();
        jdbc.query("""
                SELECT mis.stage_id, ti.item_version_id
                FROM platform_template_item_stages mis
                JOIN platform_template_items ti ON ti.id = mis.template_item_id
                WHERE ti.template_version_id = ?
                ORDER BY ti.sort_order, ti.id
                """, rs -> {
            itemsByStage.computeIfAbsent(rs.getString("stage_id"), ignored -> new ArrayList<>())
                    .add(rs.getString("item_version_id"));
        }, templateVersionId);
        return jdbc.query("""
                SELECT id, code, name_en, name_ar, sort_order, prerequisite_stage_code
                FROM platform_template_stages
                WHERE template_version_id = ?
                ORDER BY sort_order, code
                """, (rs, i) -> new TemplateStageView(
                rs.getString("id"), rs.getString("code"), rs.getString("name_en"),
                rs.getString("name_ar"), rs.getInt("sort_order"),
                itemsByStage.getOrDefault(rs.getString("id"), List.of()),
                rs.getString("prerequisite_stage_code")), templateVersionId);
    }

    /** Item version id -> stage id for everything currently assigned. */
    public Map<String, String> stageIdByItemVersion(String templateVersionId) {
        Map<String, String> result = new LinkedHashMap<>();
        jdbc.query("""
                SELECT ti.item_version_id, mis.stage_id
                FROM platform_template_item_stages mis
                JOIN platform_template_items ti ON ti.id = mis.template_item_id
                WHERE ti.template_version_id = ?
                """, rs -> {
            result.put(rs.getString("item_version_id"), rs.getString("stage_id"));
        }, templateVersionId);
        return result;
    }

    /**
     * Re-creates mappings after items were replaced. Only entries whose item
     * version survived in the version and whose stage still exists are
     * restored; everything else is dropped with the replaced rows.
     */
    public void restoreItemStages(String templateVersionId,
                                  Map<String, String> stageIdByItemVersion) {
        for (Map.Entry<String, String> entry : stageIdByItemVersion.entrySet()) {
            jdbc.update("""
                    INSERT INTO platform_template_item_stages (template_item_id, stage_id)
                    SELECT ti.id, s.id
                    FROM platform_template_items ti
                    JOIN platform_template_stages s ON s.id = ?
                    WHERE ti.template_version_id = ? AND ti.item_version_id = ?
                    """, entry.getValue(), templateVersionId, entry.getKey());
        }
    }

    /**
     * Replaces the whole stage configuration of a version (delete + insert in
     * one transaction). Existing stage ids are reused so a rename keeps the
     * stage identity and its generated code.
     */
    public void replaceStages(String templateVersionId, List<PlannedStage> stages) {
        jdbc.update("DELETE FROM platform_template_stages WHERE template_version_id = ?",
                templateVersionId);
        for (PlannedStage stage : stages) {
            String stageId = stage.id() == null ? UuidV7.generate().toString() : stage.id();
            jdbc.update("""
                    INSERT INTO platform_template_stages
                        (id, template_version_id, code, name_en, name_ar, sort_order,
                         prerequisite_stage_code, created_at, updated_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP)
                    """, stageId, templateVersionId, stage.code(), stage.nameEn(),
                    stage.nameAr(), stage.sortOrder(), stage.prerequisiteStageCode());
            for (String itemVersionId : stage.itemVersionIds()) {
                jdbc.update("""
                        INSERT INTO platform_template_item_stages (template_item_id, stage_id)
                        SELECT ti.id, ? FROM platform_template_items ti
                        WHERE ti.template_version_id = ? AND ti.item_version_id = ?
                        """, stageId, templateVersionId, itemVersionId);
            }
        }
    }

    /**
     * Copies stages (and their item assignments) from one version of a
     * template to another. Item assignments follow the pinned item version,
     * which copy paths preserve, and stage codes, which are copied verbatim.
     */
    public void copyStages(String fromVersionId, String toVersionId) {
        jdbc.update("""
                INSERT INTO platform_template_stages
                    (id, template_version_id, code, name_en, name_ar, sort_order,
                     prerequisite_stage_code, created_at, updated_at)
                SELECT UUID(), ?, code, name_en, name_ar, sort_order,
                       prerequisite_stage_code, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
                FROM platform_template_stages
                WHERE template_version_id = ?
                ORDER BY sort_order
                """, toVersionId, fromVersionId);
        jdbc.update("""
                INSERT INTO platform_template_item_stages (template_item_id, stage_id)
                SELECT ni.id, ns.id
                FROM platform_template_item_stages mis
                JOIN platform_template_items oi ON oi.id = mis.template_item_id
                JOIN platform_template_stages ost ON ost.id = mis.stage_id
                JOIN platform_template_items ni
                  ON ni.template_version_id = ? AND ni.item_version_id = oi.item_version_id
                JOIN platform_template_stages ns
                  ON ns.template_version_id = ? AND ns.code = ost.code
                WHERE oi.template_version_id = ?
                """, toVersionId, toVersionId, fromVersionId);
    }
}
