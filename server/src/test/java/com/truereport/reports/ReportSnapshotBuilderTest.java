package com.truereport.reports;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (reports): ReportSnapshotBuilder pure mapping — item
 * grouping/counts (incl. NOT_APPLICABLE exclusion), safety-critical
 * counting via flag and severity, key-findings severity ordering,
 * measurements numeric handling, category label fallbacks, coverage
 * percent, VIN masking, customer masking, note sanitization (exact PII
 * values, VIN and email patterns), localized limitations/disclaimer
 * selection, and blank-field defaults.
 */
class ReportSnapshotBuilderTest {

    private final ObjectMapper mapper = new ObjectMapper();
    private final ReportSnapshotBuilder builder = new ReportSnapshotBuilder(mapper);

    private JsonNode parse(String json) {
        try {
            return mapper.readTree(json);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private static String item(String rulesExtra, String assessmentExtra) {
        return """
                {"item": {%s}, "assessment": {%s}, "evidence": []}
                """.formatted(rulesExtra, assessmentExtra);
    }

    @Test
    void buildsFullEnglishSnapshotWithCountsAndSanitization() {
        String brakeRules = """
                "stableCode":"BRK-01","labelEn":"Brake pedal","labelAr":"دواسة الفرامل",
                "label":"Brake pedal","instructionEn":"Press the pedal","instructionAr":"اضغط الدواسة",
                "instruction":"Press the pedal firmly","standardSpecEn":"Min 10mm",
                "categoryLabelEn":"Brakes","categoryLabelAr":"فرامل","categoryLabel":"Brakes",
                "safetyCritical":true""";
        String json = """
                {
                  "reference": "RPT-1042", "language": "en",
                  "finalizedAt": "2026-12-01T10:00:00Z",
                  "score": 74, "gradeCode": "B", "safetyCapApplied": true,
                  "safetyCapReason": "safety cap reason",
                  "vehicleMake": "Toyota", "vehicleModel": "Yaris", "vehicleYear": 2022,
                  "vehicleVin": "9BWZZZ377VT123456", "odometerValue": 45200,
                  "odometerUnit": "KM", "vehicleType": "SEDAN",
                  "transmission": "AUTOMATIC", "fuelType": "PETROL",
                  "scope": "FULL", "templateVersionNo": 3,
                  "workshopName": "Workshop A", "workshopBranch": "Main branch",
                  "technicianName": "Tech A", "customerName": "E2E Customer",
                  "customerPhone": "+971500000001", "customerEmail": "cust@example.test",
                  "vehiclePlate": "DXB-1234",
                  "items": [
                    {"item": {%s},
                     "assessment": {
                       "resultCode": "DEFECT_FOUND", "severityCode": "SAFETY_CRITICAL",
                       "note": "Call +971500000001 re VIN 1HGCM82633A004352, mail cust@example.test, plate DXB-1234, reg 9BWZZZ377VT123456",
                       "noteLanguage": "en", "reasonCode": "WORN", "reasonText": "Pedal worn",
                       "generatedNote": "Plate DXB-1234 noted",
                       "measurements": [
                         {"fieldCode":"PEDAL","valueIndex":"0","numericValue":4.5,"unitCode":"mm","resultCode":"DEFECT_FOUND","score":30},
                         {"fieldCode":"TEXTF","valueIndex":"1","numericValue":"n/a","unitCode":"","resultCode":"NO_ISSUE_OBSERVED"}
                       ]},
                     "evidence": [{"evidenceId":"ev-1"},{"evidenceId":"ev-2"}]},
                    %s,
                    %s,
                    %s,
                    %s,
                    %s,
                    %s,
                    %s
                  ]
                }
                """.formatted(
                brakeRules,
                item("""
                        "stableCode":"BRK-02","labelEn":"Brake hose","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"ATTENTION_RECOMMENDED\",\"severityCode\":\"MAJOR\""),
                item("""
                        "stableCode":"BRK-03","labelEn":"Brake servo","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"DEFECT_FOUND\",\"severityCode\":\"SAFETY_CRITICAL\""),
                item("""
                        "stableCode":"BRK-04","labelEn":"Handbrake","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"NO_ISSUE_OBSERVED\""),
                item("""
                        "stableCode":"BRK-05","labelEn":"ABS module","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"NOT_CHECKED\",\"reasonCode\":\"NO_ACCESS\""),
                item("""
                        "stableCode":"BRK-06","labelEn":"Brake lines","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"COULD_NOT_VERIFY\",\"reasonText\":\"Locked bay\""),
                item("""
                        "stableCode":"BRK-07","labelEn":"Spare wheel","categoryLabelEn":"Brakes",
                        "categoryLabelAr":"فرامل","safetyCritical":false""",
                        "\"resultCode\":\"NOT_APPLICABLE\""),
                item("""
                        "stableCode":"MISC-01","labelEn":"Mirror","safetyCritical":false""",
                        "\"resultCode\":\"DEFECT_FOUND\",\"severityCode\":\"MINOR\""));

        ReportSnapshot snapshot = builder.build(parse(json), "hash-abc");

        assertEquals("RPT-1042", snapshot.reportNumber());
        assertEquals(1, snapshot.reportVersion());
        assertEquals("2026-12-01T10:00:00Z", snapshot.finalizedAt());
        assertEquals(snapshot.finalizedAt(), snapshot.publishedAt());
        assertEquals("hash-abc", snapshot.verificationHash());
        assertEquals("en", snapshot.language());

        assertEquals("Toyota", snapshot.vehicle().make());
        assertEquals(2022, snapshot.vehicle().year());
        assertEquals("****3456", snapshot.vehicle().vinMasked());
        assertEquals(45200, snapshot.vehicle().odometerValue());
        assertEquals("FULL", snapshot.inspection().scope());
        assertEquals(3, snapshot.inspection().templateVersionNo());
        assertEquals("Workshop A", snapshot.workshop().name());
        assertEquals("Tech A", snapshot.technician().displayName());
        assertEquals("E2E C***", snapshot.customerName());

        assertEquals(74, snapshot.score());
        assertEquals("B", snapshot.gradeCode());
        assertTrue(snapshot.safetyCapApplied());
        assertEquals("safety cap reason", snapshot.safetyCapReason());

        ReportSnapshot.Coverage coverage = snapshot.coverage();
        assertEquals(8, coverage.total());
        assertEquals(7, coverage.applicable());
        assertEquals(5, coverage.completed());
        assertEquals(1, coverage.notApplicable());
        assertEquals(1, coverage.notChecked());
        assertEquals(1, coverage.couldNotVerify());

        assertEquals(4, snapshot.summary().findingsCount());
        assertEquals(2, snapshot.summary().safetyCriticalCount(),
                "flagged item + severity-flagged item");
        assertEquals(1, snapshot.summary().passedCount());
        assertEquals(71.4, snapshot.summary().coveragePercent(), 0.001);

        // Key findings: SAFETY_CRITICAL first (encounter order), then MAJOR, MINOR last.
        assertEquals(4, snapshot.keyFindings().size());
        assertEquals("BRK-01", snapshot.keyFindings().get(0).stableCode());
        assertEquals("BRK-03", snapshot.keyFindings().get(1).stableCode());
        assertEquals("BRK-02", snapshot.keyFindings().get(2).stableCode());
        assertEquals("MISC-01", snapshot.keyFindings().get(3).stableCode());

        // Categories: Brakes (6 items, ar label from first entry) + Other checks fallback.
        assertEquals(2, snapshot.categories().size());
        ReportSnapshot.Category brakes = snapshot.categories().get(0);
        assertEquals("Brakes", brakes.labelEn());
        assertEquals("فرامل", brakes.labelAr());
        assertEquals("Brakes", brakes.label());
        assertEquals(6, brakes.items().size());
        ReportSnapshot.Category other = snapshot.categories().get(1);
        assertEquals("Other checks", other.labelEn());
        assertEquals("Other checks", other.labelAr(), "ar label falls back to the en category");
        assertEquals(1, other.items().size());

        // Not-checked list: reason text wins, else reason code.
        assertEquals(2, snapshot.notChecked().size());
        assertEquals("NO_ACCESS", snapshot.notChecked().get(0).reason());
        assertEquals("Locked bay", snapshot.notChecked().get(1).reason());
        assertEquals("NOT_CHECKED", snapshot.notChecked().get(0).resultCode());
        assertEquals("COULD_NOT_VERIFY", snapshot.notChecked().get(1).resultCode());

        // First item detail: measurements, evidence, sanitization, fallbacks.
        ReportSnapshot.ItemSnapshot first = brakes.items().get(0);
        assertEquals("Press the pedal firmly", first.instruction());
        assertEquals("Min 10mm", first.standardSpec(), "standardSpec falls back to standardSpecEn");
        assertEquals(List.of("ev-1", "ev-2"), first.evidenceIds());
        assertEquals(2, first.measurements().size());
        assertEquals(0, first.measurements().get(0).numericValue().compareTo(
                new java.math.BigDecimal("4.5")));
        assertEquals(30, first.measurements().get(0).score());
        assertNull(first.measurements().get(1).numericValue(), "non-numeric measurement value is null");
        assertNull(first.measurements().get(1).score(), "missing measurement score is null");

        String note = first.note();
        assertFalse(note.contains("+971500000001"), note);
        assertFalse(note.contains("cust@example.test"), note);
        assertFalse(note.contains("DXB-1234"), note);
        assertFalse(note.contains("9BWZZZ377VT123456"), note);
        assertFalse(note.contains("1HGCM82633A004352"), note);
        assertTrue(note.contains("[redacted VIN]"), note);
        assertTrue(note.contains("[redacted]"), note);
        assertEquals("Plate [redacted] noted", first.generatedNote());
        assertEquals("Pedal worn", first.reasonText());

        assertTrue(snapshot.disclaimer().contains("not a warranty"), snapshot.disclaimer());
        assertEquals(4, snapshot.limitations().size());
        assertTrue(snapshot.limitations().get(0).startsWith("Visual inspection only"));
    }

    @Test
    void defaultsArabicMessagesAndZeroCoverage() {
        String json = """
                {"language": "ar", "vehicleVin": "AB12",
                 "items": [
                   {"item": {"stableCode":"X-1","labelEn":"Thing"},
                    "assessment": {"resultCode":"NOT_APPLICABLE"}, "evidence": []}
                 ]}
                """;
        ReportSnapshot snapshot = builder.build(parse(json), "h2");

        assertEquals("REPORT", snapshot.reportNumber(), "blank reference defaults to REPORT");
        assertEquals("ar", snapshot.language());
        assertNull(snapshot.score());
        assertNull(snapshot.gradeCode());
        assertFalse(snapshot.safetyCapApplied());
        assertNull(snapshot.safetyCapReason());
        assertNull(snapshot.vehicle().year());
        assertNull(snapshot.vehicle().odometerValue());
        assertEquals("****", snapshot.vehicle().vinMasked(), "short VIN fully masked");
        assertNull(snapshot.inspection().templateVersionNo());
        assertNull(snapshot.customerName(), "blank customer name masks to null");

        assertEquals(1, snapshot.coverage().total());
        assertEquals(0, snapshot.coverage().applicable());
        assertEquals(0.0, snapshot.summary().coveragePercent(), 0.001,
                "zero applicable yields 0.0 coverage");
        assertTrue(snapshot.categories().isEmpty());
        assertTrue(snapshot.keyFindings().isEmpty());
        assertEquals(4, snapshot.limitations().size());
        assertFalse(snapshot.disclaimer().contains("not a warranty"),
                "arabic disclaimer is localized, not the English constant: " + snapshot.disclaimer());
    }

    @Test
    void emptySnapshotAndVinVariants() {
        ReportSnapshot empty = builder.build(parse("{\"items\":[]}"), "h3");
        assertEquals("en", empty.language(), "missing language defaults to en");
        assertEquals(0, empty.coverage().total());
        assertEquals("", empty.vehicle().vinMasked(), "missing VIN masks to empty");
        assertTrue(empty.disclaimer().contains("not a warranty"));

        assertEquals("****BCDE", builder.build(parse(
                "{\"vehicleVin\":\"ABCDE\",\"items\":[]}"), "h").vehicle().vinMasked());
        assertEquals("****3456", builder.build(parse(
                "{\"vehicleVin\":\" 9BWZZZ377VT123456 \",\"items\":[]}"), "h").vehicle().vinMasked(),
                "surrounding whitespace trimmed before masking");

        ReportSnapshot unknownLang = builder.build(parse(
                "{\"language\":\"xx\",\"items\":[]}"), "h");
        assertEquals("xx", unknownLang.language());
        assertEquals(4, unknownLang.limitations().size());
    }
}
