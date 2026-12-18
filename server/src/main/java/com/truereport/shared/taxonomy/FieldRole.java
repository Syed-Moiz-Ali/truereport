package com.truereport.shared.taxonomy;

import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;

/**
 * C4-01 field-role metadata: the semantic role of a platform issue field
 * ({@code platform_issue_fields.field_role}, V192). Consumers compare roles
 * instead of magic field codes; during the transition a field without an
 * explicit role falls back to the documented legacy code mapping below
 * (dual-read, exactly like V192's backfill).
 *
 * <p>The legacy mapping is the ONLY place field codes are interpreted. It is
 * mirrored by V192's SQL backfill; {@code FieldRoleBackfillMigrationTest}
 * proves both sides agree row-for-row. New fields may leave the role NULL
 * (they are then treated as custom content unless their code is legacy).
 */
public enum FieldRole {

    ISSUE_TYPE,
    LOCATION,
    COMPONENT,
    CONDITION,
    CAUSE,
    SEVERITY,
    MEASUREMENT,
    CORRECTIVE,
    URGENCY,
    DTC_COUNT,
    DTC_CODE;

    /** Transition mapping: legacy field code to semantic role (mirrors V192). */
    private static final Map<String, FieldRole> LEGACY_CODE_ROLES = legacyMapping();

    private static Map<String, FieldRole> legacyMapping() {
        Map<String, FieldRole> map = new LinkedHashMap<>();
        map.put("ISSUE_TYPE", ISSUE_TYPE);
        map.put("LOCATION", LOCATION);
        map.put("COMPONENT", COMPONENT);
        map.put("CONDITION", CONDITION);
        map.put("CAUSE", CAUSE);
        map.put("SEVERITY", SEVERITY);
        map.put("MEASUREMENT", MEASUREMENT);
        map.put("ACTION", CORRECTIVE);
        map.put("URGENCY", URGENCY);
        map.put("DTC_COUNT", DTC_COUNT);
        map.put("DTC_CODE", DTC_CODE);
        return Map.copyOf(map);
    }

    /** Read-only view of the transition mapping (documentation and tests). */
    public static Map<String, FieldRole> legacyCodeMapping() {
        return LEGACY_CODE_ROLES;
    }

    /** Parses a stored role; NULL, blank or unknown values return {@code null}. */
    public static FieldRole parse(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String normalized = value.trim().toUpperCase(Locale.ROOT);
        for (FieldRole role : values()) {
            if (role.name().equals(normalized)) {
                return role;
            }
        }
        return null;
    }

    /** Legacy role for a field code, or {@code null} when the code has no role. */
    public static FieldRole legacyFromCode(String fieldCode) {
        if (fieldCode == null || fieldCode.isBlank()) {
            return null;
        }
        return LEGACY_CODE_ROLES.get(fieldCode.trim().toUpperCase(Locale.ROOT));
    }

    /**
     * Dual-read resolution: explicit metadata wins; the legacy code mapping is
     * the transition fallback. Unknown code and no role returns {@code null}
     * (custom content, never an error).
     */
    public static FieldRole resolve(String fieldRole, String fieldCode) {
        FieldRole explicit = parse(fieldRole);
        return explicit != null ? explicit : legacyFromCode(fieldCode);
    }
}
