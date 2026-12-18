/// Pure composer for the customer-facing finding report line built from
/// structured technician selections. Mirrors `FindingNoteComposer.java`.
///
/// C4-01: fields are ordered and labelled by their [FieldRole] metadata; a
/// field without one falls back to the legacy code mapping, so existing
/// snapshots compose exactly as before.
library;

import 'package:technician_app/src/field_role.dart';

class FindingNoteValue {
  const FindingNoteValue({
    required this.fieldCode,
    this.fieldRole,
    this.label,
    this.valueIndex,
    this.optionCode,
    this.optionLabel,
    this.numericValue,
    this.unitCode,
    this.textValue,
    this.sortOrder = 0,
  });

  final String fieldCode;

  /// C4-01 served role metadata (null on old cached snapshots).
  final String? fieldRole;
  final String? label;
  final String? valueIndex;
  final String? optionCode;
  final String? optionLabel;
  final num? numericValue;
  final String? unitCode;
  final String? textValue;
  final int sortOrder;

  /// C4-01 dual-read role: metadata first, legacy code mapping second.
  FieldRole? get role => FieldRole.resolve(fieldRole, fieldCode);
}

const Set<String> _reportableResults = {
  'ATTENTION_RECOMMENDED',
  'DEFECT_FOUND',
};

const List<FieldRole> _headOrder = [
  FieldRole.location,
  FieldRole.component,
  FieldRole.issueType,
];

const List<FieldRole> _tailFixedOrder = [
  FieldRole.condition,
  FieldRole.cause,
  FieldRole.corrective,
  FieldRole.urgency,
];

const List<FieldRole> _dtcOrder = [FieldRole.dtcCount, FieldRole.dtcCode];

const Set<FieldRole> _excludedRoles = {
  FieldRole.severity,
  FieldRole.measurement,
};

// Last-resort English fallbacks for the single-word standard labels.
const Map<FieldRole, String> _defaultEnglishLabels = {
  FieldRole.location: 'Location',
  FieldRole.component: 'Component',
  FieldRole.condition: 'Condition',
  FieldRole.cause: 'Cause',
  FieldRole.corrective: 'Action',
  FieldRole.urgency: 'Urgency',
};

const int _maxLength = 400;
const String _headSep = ' \u2014 ';
const String _tailSep = '. ';

String composeFindingNote({
  required String language,
  required String? resultCode,
  required List<FindingNoteValue> values,
  Map<FieldRole, String> standardLabels = const <FieldRole, String>{},
}) {
  if (resultCode == null ||
      !_reportableResults.contains(resultCode) ||
      values.isEmpty) {
    return '';
  }

  final headParts = _buildHead(values);
  final tailSegments = _buildTail(values, standardLabels);

  if (headParts.isEmpty && tailSegments.isEmpty) {
    return '';
  }

  final head = headParts.join(_headSep);
  if (tailSegments.isEmpty) {
    return _capAtBoundary(headParts, const <String>[], '$head.');
  }
  final tail = '${tailSegments.join(_tailSep)}.';
  final full = head.isEmpty ? tail : '$head$_tailSep$tail';
  return _capAtBoundary(headParts, tailSegments, full);
}

List<String> _buildHead(List<FindingNoteValue> values) {
  final headParts = <String>[];
  final seenParts = <String>{};

  for (final role in _headOrder) {
    final fieldTexts = <String>{};
    for (final v in values) {
      if (v.role != role) {
        continue;
      }
      final text = _nonBlank(v.optionLabel) ?? _nonBlank(v.textValue);
      if (text == null) {
        continue;
      }
      fieldTexts.add(text);
    }
    if (fieldTexts.isNotEmpty) {
      final joined = fieldTexts.join(', ');
      if (seenParts.add(joined)) {
        headParts.add(joined);
      }
    }
  }
  return headParts;
}

List<String> _buildTail(
  List<FindingNoteValue> values,
  Map<FieldRole, String> standardLabels,
) {
  final segments = <String>[];
  final seenSegments = <String>{};

  for (final role in _tailFixedOrder) {
    _addTailRole(values, role, standardLabels, segments, seenSegments);
  }

  // Custom SELECT / TEXT fields (no role, or a role the note does not
  // render) ordered by sortOrder, then field code.
  final custom =
      values.where((v) => !_isRenderedByRole(v.role)).toList(growable: false)
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.fieldCode.compareTo(b.fieldCode);
        });

  final customGroups = <String, List<FindingNoteValue>>{};
  for (final v in custom) {
    customGroups.putIfAbsent(v.fieldCode, () => <FindingNoteValue>[]).add(v);
  }
  for (final group in customGroups.values) {
    _addTailGroup(null, group, standardLabels, segments, seenSegments);
  }

  for (final role in _dtcOrder) {
    _addTailRole(values, role, standardLabels, segments, seenSegments);
  }
  return segments;
}

/// Roles the note renders in a fixed position (or deliberately excludes).
bool _isRenderedByRole(FieldRole? role) =>
    role != null &&
    (_headOrder.contains(role) ||
        _tailFixedOrder.contains(role) ||
        _dtcOrder.contains(role) ||
        _excludedRoles.contains(role));

void _addTailRole(
  List<FindingNoteValue> values,
  FieldRole role,
  Map<FieldRole, String> standardLabels,
  List<String> segments,
  Set<String> seenSegments,
) {
  final matching = values.where((v) => v.role == role).toList(growable: false);
  if (matching.isNotEmpty) {
    _addTailGroup(role, matching, standardLabels, segments, seenSegments);
  }
}

void _addTailGroup(
  FieldRole? role,
  List<FindingNoteValue> group,
  Map<FieldRole, String> standardLabels,
  List<String> segments,
  Set<String> seenSegments,
) {
  final label = _resolveLabel(role, group.first.label, standardLabels);
  if (label == null) {
    return;
  }
  final formattedValues = <String>{};
  for (final v in group) {
    final formatted = _formatTailValue(v);
    if (formatted != null) {
      formattedValues.add(formatted);
    }
  }
  if (formattedValues.isEmpty) {
    return;
  }
  final segment = '$label: ${formattedValues.join(', ')}';
  if (seenSegments.add(segment)) {
    segments.add(segment);
  }
}

String? _resolveLabel(
  FieldRole? role,
  String? customLabel,
  Map<FieldRole, String> standardLabels,
) {
  if (role != null) {
    final provided = _nonBlank(standardLabels[role]);
    if (provided != null) {
      return provided;
    }
    final fallback = _defaultEnglishLabels[role];
    if (fallback != null) {
      return fallback;
    }
  }
  return _nonBlank(customLabel);
}

String? _formatTailValue(FindingNoteValue v) {
  final opt = _nonBlank(v.optionLabel);
  if (opt != null) {
    return opt;
  }
  final txt = _nonBlank(v.textValue);
  if (txt != null) {
    return txt;
  }
  final n = v.numericValue;
  if (n != null) {
    final numStr = _formatNumber(n);
    final unit = _nonBlank(v.unitCode);
    return unit != null ? '$numStr $unit' : numStr;
  }
  return null;
}

String _formatNumber(num n) {
  if (n is int) {
    return n.toString();
  }
  final d = n.toDouble();
  if (d == d.truncateToDouble()) {
    return d.toInt().toString();
  }
  var s = n.toString();
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

String _capAtBoundary(
  List<String> headParts,
  List<String> tailSegments,
  String full,
) {
  if (full.length <= _maxLength) {
    return full;
  }
  final head = headParts.join(_headSep);
  final trimmedTail = List<String>.of(tailSegments);
  while (trimmedTail.isNotEmpty) {
    trimmedTail.removeLast();
    final candidate = trimmedTail.isEmpty
        ? (head.isEmpty ? '' : '$head.')
        : (head.isEmpty
              ? '${trimmedTail.join(_tailSep)}.'
              : '$head$_tailSep${trimmedTail.join(_tailSep)}.');
    if (candidate.length <= _maxLength) {
      return candidate;
    }
  }
  final trimmedHead = List<String>.of(headParts);
  while (trimmedHead.length > 1) {
    trimmedHead.removeLast();
    final candidate = '${trimmedHead.join(_headSep)}.';
    if (candidate.length <= _maxLength) {
      return candidate;
    }
  }
  return '${full.substring(0, _maxLength - 1).trimRight()}.';
}

String? _nonBlank(String? value) {
  if (value == null) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
