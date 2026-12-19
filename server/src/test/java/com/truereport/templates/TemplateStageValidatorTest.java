package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import com.truereport.shared.error.FieldIssue;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * TPL4-01 validator matrix: structural rules on every save, completeness only
 * at publish, and a version without stages keeps today's behaviour.
 */
class TemplateStageValidatorTest {

    private static final Set<String> ITEMS = Set.of("iv-1", "iv-2", "iv-3");

    private static TemplateStageRequest stage(String id, String name, String... itemIds) {
        return new TemplateStageRequest(id, name, null, null, List.of(itemIds));
    }

    private static TemplateStageRequest stageAfter(String name, String prerequisite,
                                                   String... itemIds) {
        return new TemplateStageRequest(null, name, null, null, List.of(itemIds), prerequisite);
    }

    @Test
    void emptyOrNullMeansNoStages() {
        assertTrue(TemplateStageValidator.plan(null, Map.of(), ITEMS).isEmpty());
        assertTrue(TemplateStageValidator.plan(List.of(), Map.of(), ITEMS).isEmpty());
    }

    @Test
    void normalisesOrderNamesAndDerivesCodes() {
        List<TemplateStageValidator.PlannedStage> planned = TemplateStageValidator.plan(
                List.of(stage(null, "  Pre-drive  ", "iv-1"),
                        stage(null, "Road Test", "iv-2")),
                Map.of(), ITEMS);
        assertEquals(2, planned.size());
        assertEquals("Pre-drive", planned.get(0).nameEn());
        assertEquals("pre-drive", planned.get(0).code());
        assertEquals(0, planned.get(0).sortOrder());
        assertEquals("road-test", planned.get(1).code());
        assertEquals(1, planned.get(1).sortOrder());
        assertEquals(List.of("iv-2"), planned.get(1).itemVersionIds());
    }

    @Test
    void duplicateNamesGetStableSuffixes() {
        List<TemplateStageValidator.PlannedStage> planned = TemplateStageValidator.plan(
                List.of(stage(null, "Check"), stage(null, "check"), stage(null, "Check")),
                Map.of(), ITEMS);
        assertEquals(List.of("check", "check-2", "check-3"),
                planned.stream().map(TemplateStageValidator.PlannedStage::code).toList());
    }

    @Test
    void existingStageKeepsItsCodeWhenRenamed() {
        List<TemplateStageValidator.PlannedStage> planned = TemplateStageValidator.plan(
                List.of(stage("stage-1", "New name")),
                Map.of("stage-1", "original"), ITEMS);
        assertEquals("original", planned.get(0).code());
        assertEquals("stage-1", planned.get(0).id());
    }

    @Test
    void blankNameIsRejected() {
        ApiException error = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(List.of(stage(null, "  ")), Map.of(), ITEMS));
        assertEquals("TEMPLATE_STAGES_INVALID", error.code());
        assertIssue(error, "stages[0].nameEn", "STAGE_NAME_REQUIRED");
    }

    @Test
    void unknownOrDuplicateStageIdIsRejected() {
        ApiException unknown = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(List.of(stage("ghost", "A")),
                        Map.of("stage-1", "a"), ITEMS));
        assertIssue(unknown, "stages[0].id", "STAGE_ID_UNKNOWN");

        ApiException duplicate = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stage("stage-1", "A"), stage("stage-1", "B")),
                        Map.of("stage-1", "a"), ITEMS));
        assertIssue(duplicate, "stages[1].id", "STAGE_ID_DUPLICATE");
    }

    @Test
    void itemMustExistInTheVersion() {
        ApiException error = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(List.of(stage(null, "A", "iv-1", "iv-x")),
                        Map.of(), ITEMS));
        assertIssue(error, "stages[0].itemVersionIds[1]", "STAGE_ITEM_UNKNOWN");
    }

    @Test
    void itemBelongsToAtMostOneStage() {
        ApiException across = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stage(null, "A", "iv-1"), stage(null, "B", "iv-1")),
                        Map.of(), ITEMS));
        assertIssue(across, "stages[1].itemVersionIds[0]", "STAGE_ITEM_DUPLICATE");

        ApiException within = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(List.of(stage(null, "A", "iv-1", "iv-1")),
                        Map.of(), ITEMS));
        assertIssue(within, "stages[0].itemVersionIds[1]", "STAGE_ITEM_DUPLICATE");
    }

    @Test
    void everyIssueIsReportedAtOnce() {
        ApiException error = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stage(null, "A", "iv-x"), stage(null, " ")), Map.of(), ITEMS));
        assertEquals(2, error.issues().size());
    }

    @Test
    void publishCompletenessOnlyAppliesWhenStagesExist() {
        TemplateStageValidator.requireCompleteForPublish(List.of(), List.of("iv-1", "iv-2"));
        List<TemplateStageView> stages = List.of(new TemplateStageView("s1", "pre", "Pre",
                null, 0, List.of("iv-1", "iv-2")));
        TemplateStageValidator.requireCompleteForPublish(stages, List.of("iv-1", "iv-2"));

        ApiException error = assertThrows(ApiException.class, () ->
                TemplateStageValidator.requireCompleteForPublish(stages, List.of("iv-1", "iv-2", "iv-3")));
        assertEquals("TEMPLATE_STAGES_INCOMPLETE", error.code());
        assertIssue(error, "items[2].itemVersionId", "TEMPLATE_ITEM_UNSTAGED");
    }

    @Test
    void prerequisiteIsKeptAndValidatedAsADag() {
        List<TemplateStageValidator.PlannedStage> planned = TemplateStageValidator.plan(
                List.of(stage(null, "Pre-drive", "iv-1"),
                        stageAfter("Road", "pre-drive", "iv-2"),
                        stageAfter("Post-drive", "road", "iv-3")),
                Map.of(), ITEMS);
        assertNull(planned.get(0).prerequisiteStageCode());
        assertEquals("pre-drive", planned.get(1).prerequisiteStageCode());
        assertEquals("road", planned.get(2).prerequisiteStageCode());
    }

    @Test
    void unknownSelfAndCyclicPrerequisitesAreRejected() {
        ApiException unknown = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stageAfter("Road", "ghost", "iv-1")), Map.of(), ITEMS));
        assertIssue(unknown, "stages[0].prerequisiteStageCode", "STAGE_PREREQUISITE_UNKNOWN");

        ApiException self = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stageAfter("Road", "road", "iv-1")), Map.of(), ITEMS));
        assertIssue(self, "stages[0].prerequisiteStageCode", "STAGE_PREREQUISITE_SELF");

        ApiException cycle = assertThrows(ApiException.class, () ->
                TemplateStageValidator.plan(
                        List.of(stageAfter("Pre", "road", "iv-1"),
                                stageAfter("Road", "pre", "iv-2")),
                        Map.of(), ITEMS));
        assertIssue(cycle, "stages[0].prerequisiteStageCode", "STAGE_PREREQUISITE_CYCLE");
        assertIssue(cycle, "stages[1].prerequisiteStageCode", "STAGE_PREREQUISITE_CYCLE");
    }

    @Test
    void publishRejectsStoredUnsatisfiablePrerequisites() {
        // Valid chain passes.
        TemplateStageValidator.requireSatisfiablePrerequisites(List.of(
                new TemplateStageView("s1", "pre", "Pre", null, 0, List.of("iv-1"), null),
                new TemplateStageView("s2", "road", "Road", null, 1, List.of("iv-2"), "pre")));

        ApiException unknown = assertThrows(ApiException.class, () ->
                TemplateStageValidator.requireSatisfiablePrerequisites(List.of(
                        new TemplateStageView("s1", "road", "Road", null, 0, List.of("iv-1"),
                                "ghost"))));
        assertEquals("TEMPLATE_STAGES_INVALID", unknown.code());
        assertIssue(unknown, "stages[0].prerequisiteStageCode", "STAGE_PREREQUISITE_UNKNOWN");

        ApiException cycle = assertThrows(ApiException.class, () ->
                TemplateStageValidator.requireSatisfiablePrerequisites(List.of(
                        new TemplateStageView("s1", "a", "A", null, 0, List.of("iv-1"), "b"),
                        new TemplateStageView("s2", "b", "B", null, 1, List.of("iv-2"), "a"))));
        assertIssue(cycle, "stages[0].prerequisiteStageCode", "STAGE_PREREQUISITE_CYCLE");
    }

    private static void assertIssue(ApiException error, String field, String code) {
        List<FieldIssue> issues = error.issues();
        assertTrue(issues.stream().anyMatch(issue ->
                        field.equals(issue.field()) && code.equals(issue.code())),
                () -> "expected " + field + "/" + code + " in " + issues);
    }
}
