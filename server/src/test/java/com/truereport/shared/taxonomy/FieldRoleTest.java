package com.truereport.shared.taxonomy;

import org.junit.jupiter.api.Test;

import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;

/**
 * C4-01: field-role metadata replaces magic codes. The legacy mapping table is
 * the transition contract mirrored by V192 - every entry here must match the
 * migration backfill (also proven against MySQL in
 * {@code FieldRoleBackfillMigrationTest}).
 */
class FieldRoleTest {

    /** Documented code-to-role mapping (the completion report's table). */
    private static final Map<String, FieldRole> EXPECTED = new LinkedHashMap<>();

    static {
        EXPECTED.put("ISSUE_TYPE", FieldRole.ISSUE_TYPE);
        EXPECTED.put("LOCATION", FieldRole.LOCATION);
        EXPECTED.put("COMPONENT", FieldRole.COMPONENT);
        EXPECTED.put("CONDITION", FieldRole.CONDITION);
        EXPECTED.put("CAUSE", FieldRole.CAUSE);
        EXPECTED.put("SEVERITY", FieldRole.SEVERITY);
        EXPECTED.put("MEASUREMENT", FieldRole.MEASUREMENT);
        EXPECTED.put("ACTION", FieldRole.CORRECTIVE);
        EXPECTED.put("URGENCY", FieldRole.URGENCY);
        EXPECTED.put("DTC_COUNT", FieldRole.DTC_COUNT);
        EXPECTED.put("DTC_CODE", FieldRole.DTC_CODE);
    }

    @Test
    void legacyMappingIsExactlyTheDocumentedTable() {
        assertEquals(EXPECTED, FieldRole.legacyCodeMapping());
    }

    @Test
    void everyLegacyCodeResolvesToItsRole() {
        for (Map.Entry<String, FieldRole> entry : EXPECTED.entrySet()) {
            assertSame(entry.getValue(), FieldRole.legacyFromCode(entry.getKey()),
                    entry.getKey());
            assertSame(entry.getValue(), FieldRole.resolve(null, entry.getKey()),
                    "fallback " + entry.getKey());
        }
    }

    @Test
    void legacyMappingIsCaseAndWhitespaceTolerant() {
        assertSame(FieldRole.LOCATION, FieldRole.legacyFromCode(" location "));
        assertSame(FieldRole.CORRECTIVE, FieldRole.legacyFromCode("action"));
    }

    @Test
    void unknownFieldHasNoRoleAndNeverCrashes() {
        assertNull(FieldRole.legacyFromCode("ODOMETER"));
        assertNull(FieldRole.legacyFromCode(""));
        assertNull(FieldRole.legacyFromCode(null));
        assertNull(FieldRole.resolve(null, "ODOMETER"));
        assertNull(FieldRole.resolve("NOT_A_ROLE", "ODOMETER"));
    }

    @Test
    void explicitMetadataWinsOverTheLegacyCode() {
        assertSame(FieldRole.CORRECTIVE, FieldRole.resolve("CORRECTIVE", "CONDITION"));
        assertSame(FieldRole.SEVERITY, FieldRole.resolve("severity", "CUSTOM_FIELD"));
    }

    @Test
    void unknownOrBlankStoredRoleFallsBackToTheCode() {
        assertSame(FieldRole.MEASUREMENT, FieldRole.resolve("RENAMED_ROLE", "MEASUREMENT"));
        assertSame(FieldRole.MEASUREMENT, FieldRole.resolve("", "MEASUREMENT"));
        assertSame(FieldRole.MEASUREMENT, FieldRole.resolve(null, "MEASUREMENT"));
    }

    @Test
    void parseAcceptsEveryStoredRole() {
        for (FieldRole role : FieldRole.values()) {
            assertSame(role, FieldRole.parse(role.name()));
            assertSame(role, FieldRole.parse(" " + role.name().toLowerCase() + " "));
        }
    }
}
