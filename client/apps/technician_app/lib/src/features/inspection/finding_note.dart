/// Pure composer for the customer-facing finding report line built from
/// structured technician selections. Mirrors `FindingNoteComposer.java`.
library;

class FindingNoteValue {
  const FindingNoteValue({
    required this.fieldCode,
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
  final String? label;
  final String? valueIndex;
  final String? optionCode;
  final String? optionLabel;
  final num? numericValue;
  final String? unitCode;
  final String? textValue;
  final int sortOrder;
}

const Set<String> _reportableResults = {
  'ATTENTION_RECOMMENDED',
  'DEFECT_FOUND',
};

// gate-allow: codes - report-line field order, not taxonomy (mirrors server FindingNoteComposer).
const List<String> _headOrder = ['LOCATION', 'COMPONENT', 'ISSUE_TYPE'];

// gate-allow: codes - report-line field order, not taxonomy (mirrors server FindingNoteComposer).
const List<String> _tailFixedOrder = [
  'CONDITION',
  'CAUSE',
  'ACTION',
  'URGENCY',
];

// gate-allow: codes - report-line field order, not taxonomy (mirrors server FindingNoteComposer).
const List<String> _dtcOrder = ['DTC_COUNT', 'DTC_CODE'];

const Set<String> _excludedFields = {'SEVERITY', 'MEASUREMENT'};

// Standard segment codes whose labels come from the caller via
// standardLabels (resolved through TechnicianKeys — see
// _segmentLabels in item_report_line.dart). Multiword labels
// (ISSUE_TYPE, DTC_COUNT, DTC_CODE) have no English defaults here.
const Set<String> _standardSegmentCodes = {
  'ISSUE_TYPE',
  'LOCATION',
  'COMPONENT',
  'CONDITION',
  'CAUSE',
  'ACTION',
  'URGENCY',
  'DTC_COUNT',
  'DTC_CODE',
};

// Last-resort English fallbacks for the single-word standard labels.
const Map<String, String> _defaultEnglishLabels = {
  'LOCATION': 'Location',
  'COMPONENT': 'Component',
  'CONDITION': 'Condition',
  'CAUSE': 'Cause',
  'ACTION': 'Action',
  'URGENCY': 'Urgency',
};

const int _maxLength = 400;
const String _headSep = ' \u2014 ';
const String _tailSep = '. ';

String composeFindingNote({
  required String language,
  required String? resultCode,
  required List<FindingNoteValue> values,
  Map<String, String> standardLabels = const <String, String>{},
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

  for (final code in _headOrder) {
    final fieldTexts = <String>{};
    for (final v in values) {
      if (v.fieldCode != code) {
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
  Map<String, String> standardLabels,
) {
  final segments = <String>[];
  final seenSegments = <String>{};

  for (final code in _tailFixedOrder) {
    _addTailField(values, code, standardLabels, segments, seenSegments);
  }

  final custom =
      values
          .where((v) => !_isKnownNonCustom(v.fieldCode))
          .toList(growable: false)
        ..sort((a, b) {
          final cmp = a.sortOrder.compareTo(b.sortOrder);
          return cmp != 0 ? cmp : a.fieldCode.compareTo(b.fieldCode);
        });

  final customGroups = <String, List<FindingNoteValue>>{};
  for (final v in custom) {
    customGroups.putIfAbsent(v.fieldCode, () => <FindingNoteValue>[]).add(v);
  }
  for (final group in customGroups.values) {
    _addTailGroup(
      group.first.fieldCode,
      group,
      standardLabels,
      segments,
      seenSegments,
    );
  }

  for (final code in _dtcOrder) {
    _addTailField(values, code, standardLabels, segments, seenSegments);
  }
  return segments;
}

bool _isKnownNonCustom(String code) =>
    _headOrder.contains(code) ||
    _tailFixedOrder.contains(code) ||
    _dtcOrder.contains(code) ||
    _excludedFields.contains(code);

void _addTailField(
  List<FindingNoteValue> values,
  String fieldCode,
  Map<String, String> standardLabels,
  List<String> segments,
  Set<String> seenSegments,
) {
  final matching = values
      .where((v) => v.fieldCode == fieldCode)
      .toList(growable: false);
  if (matching.isNotEmpty) {
    _addTailGroup(fieldCode, matching, standardLabels, segments, seenSegments);
  }
}

void _addTailGroup(
  String fieldCode,
  List<FindingNoteValue> group,
  Map<String, String> standardLabels,
  List<String> segments,
  Set<String> seenSegments,
) {
  final label = _resolveLabel(fieldCode, group.first.label, standardLabels);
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
  String fieldCode,
  String? customLabel,
  Map<String, String> standardLabels,
) {
  if (_standardSegmentCodes.contains(fieldCode)) {
    final provided = _nonBlank(standardLabels[fieldCode]);
    if (provided != null) {
      return provided;
    }
    return _defaultEnglishLabels[fieldCode];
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
