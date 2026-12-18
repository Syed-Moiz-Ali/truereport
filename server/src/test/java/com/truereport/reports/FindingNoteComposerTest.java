package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

class FindingNoteComposerTest {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private static Path contractFile() {
        Path direct = Path.of("docs/contracts/finding-note-cases.json");
        if (Files.exists(direct)) {
            return direct;
        }
        return Path.of("../docs/contracts/finding-note-cases.json");
    }

    @Test
    void reproducesEveryContractFixtureCase() throws Exception {
        JsonNode cases = MAPPER.readTree(contractFile().toFile());
        assertEquals(10, cases.size());
        for (JsonNode c : cases) {
            String name = c.get("name").asText();
            String language = c.get("language").asText();
            String resultCode = c.path("resultCode").isNull() ? null : c.get("resultCode").asText();
            List<FindingNoteComposer.NoteValue> values = new ArrayList<>();
            for (JsonNode v : c.get("values")) {
                values.add(new FindingNoteComposer.NoteValue(
                        textOrNull(v, "fieldCode"),
                        textOrNull(v, "label"),
                        textOrNull(v, "valueIndex"),
                        textOrNull(v, "optionCode"),
                        textOrNull(v, "optionLabel"),
                        v.path("numericValue").isNumber() ? v.path("numericValue").decimalValue() : null,
                        textOrNull(v, "unitCode"),
                        textOrNull(v, "textValue"),
                        v.path("sortOrder").asInt(0)));
            }
            String actual = FindingNoteComposer.compose(language, resultCode, values);
            assertEquals(c.get("expected").asText(), actual, "Mismatch on case: " + name);
        }
    }

    @Test
    void capsAt400CharsOnSegmentBoundaryAndCollapsesDuplicates() {
        List<FindingNoteComposer.NoteValue> dup = List.of(
                new FindingNoteComposer.NoteValue(
                        "LOCATION", "Location", null, "FRONT", "Front", null, null, null, 1),
                new FindingNoteComposer.NoteValue(
                        "COMPONENT", "Component", null, "FRONT", "Front", null, null, null, 2),
                new FindingNoteComposer.NoteValue(
                        "ISSUE_TYPE", "Issue Type", null, "WORN", "Worn", null, null, null, 3));
        assertEquals("Front \u2014 Worn.",
                FindingNoteComposer.compose("en", "DEFECT_FOUND", dup));

        String longText = "A".repeat(220);
        List<FindingNoteComposer.NoteValue> longValues = List.of(
                new FindingNoteComposer.NoteValue(
                        "LOCATION", "Location", null, "FRONT_LEFT", "Front Left", null, null, null, 1),
                new FindingNoteComposer.NoteValue(
                        "ISSUE_TYPE", "Issue Type", null, "WORN", "Worn", null, null, null, 2),
                new FindingNoteComposer.NoteValue(
                        "CUSTOM_A", "Observation A", null, null, null, null, null, longText, 8),
                new FindingNoteComposer.NoteValue(
                        "CUSTOM_B", "Observation B", null, null, null, null, null, longText, 9));
        String capped = FindingNoteComposer.compose("en", "DEFECT_FOUND", longValues);
        assertTrue(capped.length() <= 400, "Expected <= 400 chars, got " + capped.length());
        assertTrue(capped.endsWith("."));
        assertFalse(capped.contains("Observation B"));
    }

    @Test
    void snapshotBuilderAndViewMapperUseGeneratedNoteWhenLegacyNoteIsBlank() throws Exception {
        String snapshotJson = """
                {
                  "reportNumber": "JOB-J12-01",
                  "reportVersion": 1,
                  "finalizedAt": "2026-12-03T05:00:00",
                  "publishedAt": "2026-12-03T05:10:00",
                  "language": "ar",
                  "vehicle": {"make": "Toyota", "model": "Camry", "year": 2023},
                  "inspection": {"scope": "PRE_PURCHASE", "templateVersionNo": 1},
                  "workshop": {"name": "Al Noor"},
                  "technician": {"displayName": "Omar"},
                  "coverage": {"total": 2, "applicable": 2, "completed": 2, "notApplicable": 0, "notChecked": 0, "couldNotVerify": 0},
                  "summary": {"findingsCount": 2, "safetyCriticalCount": 0, "passedCount": 0, "coveragePercent": 100.0},
                  "notChecked": [],
                  "limitations": [],
                  "keyFindings": [
                    {
                      "stableCode": "BRK-PAD-01",
                      "labelEn": "Front Brake Pads",
                      "label": "تيل الفرامل الأمامي",
                      "resultCode": "DEFECT_FOUND",
                      "severityCode": "MAJOR",
                      "note": "",
                      "generatedNote": "أمامي يسار — تيل الفرامل — متآكل. الإجراء: استبدال.",
                      "noteLanguage": "ar",
                      "evidenceIds": [],
                      "measurements": []
                    },
                    {
                      "stableCode": "ENG-OIL-01",
                      "labelEn": "Engine Oil",
                      "label": "زيت المحرك",
                      "resultCode": "ATTENTION_RECOMMENDED",
                      "severityCode": "MINOR",
                      "note": "Legacy technician note",
                      "generatedNote": "",
                      "noteLanguage": "en",
                      "evidenceIds": [],
                      "measurements": []
                    }
                  ],
                  "categories": [
                    {
                      "labelEn": "Brakes",
                      "items": [
                        {
                          "stableCode": "BRK-PAD-01",
                          "labelEn": "Front Brake Pads",
                          "label": "تيل الفرامل الأمامي",
                          "resultCode": "DEFECT_FOUND",
                          "severityCode": "MAJOR",
                          "note": "",
                          "generatedNote": "أمامي يسار — تيل الفرامل — متآكل. الإجراء: استبدال.",
                          "noteLanguage": "ar",
                          "evidenceIds": [],
                          "measurements": []
                        },
                        {
                          "stableCode": "ENG-OIL-01",
                          "labelEn": "Engine Oil",
                          "label": "زيت المحرك",
                          "resultCode": "ATTENTION_RECOMMENDED",
                          "severityCode": "MINOR",
                          "note": "Legacy technician note",
                          "generatedNote": "",
                          "noteLanguage": "en",
                          "evidenceIds": [],
                          "measurements": []
                        }
                      ]
                    }
                  ]
                }
                """;
        ReportSnapshot snapshot = MAPPER.readValue(snapshotJson, ReportSnapshot.class);
        List<ReportSnapshot.ItemSnapshot> items = snapshot.categories().get(0).items();
        assertEquals("أمامي يسار — تيل الفرامل — متآكل. الإجراء: استبدال.",
                items.get(0).generatedNote());
        assertEquals("", items.get(0).note());

        ReportVersion version = new ReportVersion(
                UUID.randomUUID(), UUID.randomUUID(), 1, "JOB-J12-01",
                new byte[]{1}, snapshotJson, new byte[]{2},
                java.time.LocalDateTime.of(2026, 12, 3, 5, 0));
        Map<String, Object> view = new ReportViewMapper(MAPPER)
                .publicPage(version, List.of(), "ar", false, "qa-tok");
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> findings = (List<Map<String, Object>>) view.get("keyFindings");
        assertEquals(2, findings.size());
        assertEquals("أمامي يسار — تيل الفرامل — متآكل. الإجراء: استبدال.",
                findings.get(0).get("note"));
        assertEquals("ar", findings.get(0).get("noteLanguage"));
        assertEquals("rtl", findings.get(0).get("noteDir"));

        assertEquals("Legacy technician note", findings.get(1).get("note"));
        assertEquals("en", findings.get(1).get("noteLanguage"));
        assertEquals("ltr", findings.get(1).get("noteDir"));
    }

    @Test
    void explicitFieldRoleDrivesOrderingWithoutAnyMagicCode() {
        List<FindingNoteComposer.NoteValue> values = List.of(
                new FindingNoteComposer.NoteValue(
                        "F_CUSTOM_LOC", "LOCATION", "Location", null, "FL", "Front Left",
                        null, null, null, 9),
                new FindingNoteComposer.NoteValue(
                        "F_CUSTOM_ACT", "CORRECTIVE", "Recommended Action", null, "REPLACE",
                        "Replace", null, null, null, 8),
                new FindingNoteComposer.NoteValue(
                        "F_CUSTOM_DTC", "DTC_CODE", "DTC Code", null, null, "P0420",
                        null, null, null, 7));
        assertEquals("Front Left. Action: Replace. DTC code: P0420.",
                FindingNoteComposer.compose("en", "DEFECT_FOUND", values));
    }

    @Test
    void storedRoleWinsOverTheLegacyCode() {
        List<FindingNoteComposer.NoteValue> values = List.of(
                new FindingNoteComposer.NoteValue(
                        "CONDITION", "CORRECTIVE", "Legacy Condition", null, null, null,
                        null, null, "Worn", 1),
                new FindingNoteComposer.NoteValue(
                        "SEVERITY", "CONDITION", "Severity", null, null, "Major",
                        null, null, null, 2));
        assertEquals("Condition: Major. Action: Worn.",
                FindingNoteComposer.compose("en", "DEFECT_FOUND", values));
    }

    @Test
    void excludedRolesStayOutOfTheNote() {
        List<FindingNoteComposer.NoteValue> values = List.of(
                new FindingNoteComposer.NoteValue(
                        "CUSTOM_SEV", "SEVERITY", "Severity", null, null, "MAJOR",
                        null, null, null, 1));
        assertEquals("", FindingNoteComposer.compose("en", "DEFECT_FOUND", values));
    }

    @Test
    void fieldWithoutRoleStaysCustomAndNeverCrashes() {
        List<FindingNoteComposer.NoteValue> values = List.of(
                new FindingNoteComposer.NoteValue(
                        "ODOMETER", "Odometer", null, null, null, null, null, "12000", 4));
        assertEquals("Odometer: 12000.",
                FindingNoteComposer.compose("en", "DEFECT_FOUND", values));
    }

    private static String textOrNull(JsonNode node, String field) {
        JsonNode child = node.path(field);
        return child.isMissingNode() || child.isNull() ? null : child.asText();
    }
}
