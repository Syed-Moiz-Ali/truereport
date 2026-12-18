/// C4-01 field-role metadata (mirrors server `shared/taxonomy/FieldRole`).
///
/// Issue fields carry an explicit semantic role from the served metadata
/// (`IssueField.fieldRole`). During the transition a field without one falls
/// back to the documented legacy code mapping below (dual-read, exactly like
/// V192's backfill), so old cached snapshots keep working. Consumers compare
/// roles, never magic field codes.
enum FieldRole {
  issueType('ISSUE_TYPE'),
  location('LOCATION'),
  component('COMPONENT'),
  condition('CONDITION'),
  cause('CAUSE'),
  severity('SEVERITY'),
  measurement('MEASUREMENT'),
  corrective('CORRECTIVE'),
  urgency('URGENCY'),
  dtcCount('DTC_COUNT'),
  dtcCode('DTC_CODE');

  const FieldRole(this.wireName);

  /// The stored/served metadata name (`platform_issue_fields.field_role`).
  final String wireName;

  /// Transition mapping: legacy field code to semantic role (mirrors V192).
  static const Map<String, FieldRole> _legacyCodeRoles = {
    'ISSUE_TYPE': issueType,
    'LOCATION': location,
    'COMPONENT': component,
    'CONDITION': condition,
    'CAUSE': cause,
    'SEVERITY': severity,
    'MEASUREMENT': measurement,
    'ACTION': corrective,
    'URGENCY': urgency,
    'DTC_COUNT': dtcCount,
    'DTC_CODE': dtcCode,
  };

  /// Read-only view of the transition mapping (documentation and tests).
  static Map<String, FieldRole> get legacyCodeMapping =>
      Map.unmodifiable(_legacyCodeRoles);

  /// Parses a stored role; null, blank or unknown values return null.
  static FieldRole? parse(String? value) {
    final normalized = value?.trim().toUpperCase();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    for (final role in values) {
      if (role.wireName == normalized) {
        return role;
      }
    }
    return null;
  }

  /// Legacy role for a field code, or null when the code has no role.
  static FieldRole? legacyFromCode(String? fieldCode) {
    final normalized = fieldCode?.trim().toUpperCase();
    if (normalized == null || normalized.isEmpty) {
      return null;
    }
    return _legacyCodeRoles[normalized];
  }

  /// Dual-read resolution: explicit metadata wins, the legacy code mapping is
  /// the transition fallback. Unknown code and no role returns null (custom
  /// content, never an error).
  static FieldRole? resolve(String? fieldRole, String? fieldCode) =>
      parse(fieldRole) ?? legacyFromCode(fieldCode);
}
