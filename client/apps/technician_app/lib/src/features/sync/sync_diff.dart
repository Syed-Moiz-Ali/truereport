import 'dart:convert';

import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/inspection_models.dart';

/// One human-readable field comparison between server and yours.
class ConflictFieldDiff {
  const ConflictFieldDiff({
    required this.label,
    required this.serverValue,
    required this.yoursValue,
    required this.changed,
    this.ltr = false,
  });

  final String label;
  final String serverValue;
  final String yoursValue;
  final bool changed;

  /// Values are codes/numbers that must stay LTR inside RTL layouts.
  final bool ltr;
}

const String _emptyValue = '—';

/// Sentence-cases a served code/key into words: never shows a raw
/// enum, camelCase key, or snake_case code on screen.
String humanizeServedWords(String raw) {
  final spaced = raw
      .replaceAll('_', ' ')
      .replaceAllMapped(
        RegExp(r'(?<=[a-z0-9])(?=[A-Z])'),
        (match) => ' ${match[0]}',
      )
      .trim()
      .toLowerCase();
  if (spaced.isEmpty) {
    return spaced;
  }
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

String? _scalarText(Map<String, dynamic> map, List<String> keys) {
  for (final k in keys) {
    final v = map[k];
    if (v != null && '$v'.trim().isNotEmpty) {
      return '$v'.trim();
    }
  }
  return null;
}

/// One language's note cell. The legacy single `notes` field reads as the
/// English row so older queued payloads still diff instead of vanishing.
String _noteFor(Map<String, dynamic> map, String key) {
  final value = _scalarText(map, [key]);
  if (value != null) {
    return value;
  }
  if (key == 'notesEn') {
    return _scalarText(map, const ['notes']) ?? _emptyValue;
  }
  return _emptyValue;
}

/// Builds field-by-field diff rows from the client (AssessmentRequest)
/// and server (AssessmentDto) conflict payloads. Labels come from the
/// served result taxonomy, the item's served field/option labels, or
/// humanized words — never raw JSON, enums, or camelCase keys.
List<ConflictFieldDiff> buildConflictDiff({
  required UiStrings t,
  required String language,
  required String? clientJson,
  required String? serverJson,
  required ChecklistItem? item,
  List<ReferenceRecord> results = const <ReferenceRecord>[],
}) {
  final client = _flattenPayload(_asMap(clientJson));
  final server = _flattenPayload(_asMap(serverJson));

  String resultLabel(String? code) {
    if (code == null || code.trim().isEmpty) {
      return _emptyValue;
    }
    for (final r in results) {
      if (r.code == code) {
        final translated = t.raw(r.labelKey).trim();
        if (translated.isNotEmpty) {
          return translated;
        }
      }
    }
    switch (code.toUpperCase()) {
      case 'NO_ISSUE':
      case 'NO_ISSUE_OBSERVED':
        return t(TechnicianKeys.noIssueObserved);
      case 'ATTENTION_RECOMMENDED':
        return t(TechnicianKeys.attentionRecommended);
      case 'DEFECT_FOUND':
        return t(TechnicianKeys.defectFound);
      case 'NOT_APPLICABLE':
        return t(TechnicianKeys.notApplicable);
      case 'NOT_CHECKED':
        return t(TechnicianKeys.notChecked);
      default:
        return humanizeServedWords(code);
    }
  }

  String severityLabel(String? code) {
    if (code == null || code.trim().isEmpty) {
      return _emptyValue;
    }
    final field = item?.field('SEVERITY');
    if (field != null) {
      for (final option in field.options) {
        if (option.code.toUpperCase() == code.toUpperCase()) {
          return issueOptionLabel(t, option, language);
        }
      }
    }
    switch (code.toUpperCase()) {
      case 'MINOR':
        return t(TechnicianKeys.minor);
      case 'MODERATE':
        return t(TechnicianKeys.moderate);
      case 'MAJOR':
        return t(TechnicianKeys.major);
      case 'SAFETY_CRITICAL':
        return t(TechnicianKeys.safetyCritical);
      default:
        return humanizeServedWords(code);
    }
  }

  String fieldLabel(String fieldCode) {
    final field = item?.field(fieldCode);
    if (field != null) {
      final label = field.labelFor(language).trim();
      if (label.isNotEmpty) {
        return label;
      }
    }
    return humanizeServedWords(fieldCode);
  }

  String optionValueLabel(String fieldCode, String? optionCode) {
    if (optionCode == null || optionCode.trim().isEmpty) {
      return _emptyValue;
    }
    final field = item?.field(fieldCode);
    if (field != null) {
      for (final option in field.options) {
        if (option.code == optionCode) {
          return issueOptionLabel(t, option, language);
        }
      }
    }
    return humanizeServedWords(optionCode);
  }

  String measurementText(Map<String, dynamic> entry) {
    final val =
        _scalarText(entry, const ['numericValue', 'measurementValue']) ??
        _emptyValue;
    final unit = _scalarText(entry, const ['unitCode', 'measurementUnit']);
    var text = unit == null ? val : '$val $unit';
    // Band verdict: the served band this value falls in (labelled by the
    // band's own name when served, else its result label).
    final parsed = double.tryParse(val);
    if (parsed != null && item != null) {
      final fieldCode = '${entry['fieldCode'] ?? ''}';
      for (final band in item.measurementBands) {
        if (fieldCode.isNotEmpty && band.fieldCode != fieldCode) {
          continue;
        }
        if (!band.contains(parsed)) {
          continue;
        }
        final verdict = band.labelFor(language).trim().isNotEmpty
            ? band.labelFor(language).trim()
            : resultLabel(band.resultCode);
        if (verdict.trim().isNotEmpty && verdict != _emptyValue) {
          text = '$text · $verdict';
        }
        break;
      }
    }
    return text;
  }

  String issueValueText(Map<String, dynamic> entry) {
    final option = optionValueLabel(
      '${entry['fieldCode'] ?? ''}',
      entry['optionValueCode'] as String?,
    );
    if (option != _emptyValue) {
      return option;
    }
    final numeric = _scalarText(entry, const ['numericValue']);
    if (numeric != null) {
      final unit = _scalarText(entry, const ['unitCode']);
      return unit == null ? numeric : '$numeric $unit';
    }
    return _scalarText(entry, const ['textValue']) ?? _emptyValue;
  }

  final out = <ConflictFieldDiff>[];

  void addRow(
    String label,
    String serverValue,
    String yoursValue, {
    bool ltr = false,
  }) {
    if (serverValue == _emptyValue && yoursValue == _emptyValue) {
      return;
    }
    out.add(
      ConflictFieldDiff(
        label: label,
        serverValue: serverValue,
        yoursValue: yoursValue,
        changed: serverValue != yoursValue,
        ltr: ltr,
      ),
    );
  }

  addRow(
    t(TechnicianKeys.result),
    resultLabel(_scalarText(server, const ['resultCode', 'result'])),
    resultLabel(_scalarText(client, const ['resultCode', 'result'])),
  );
  addRow(
    t(TechnicianKeys.severity),
    severityLabel(_scalarText(server, const ['severityCode', 'severity'])),
    severityLabel(_scalarText(client, const ['severityCode', 'severity'])),
  );
  addRow(
    t(TechnicianKeys.technicianScore),
    _scalarText(server, const ['score']) ?? _emptyValue,
    _scalarText(client, const ['score']) ?? _emptyValue,
    ltr: true,
  );
  addRow(
    humanizeServedWords('bandResultCode'),
    resultLabel(_scalarText(server, const ['bandResultCode'])),
    resultLabel(_scalarText(client, const ['bandResultCode'])),
  );

  void addListRows({
    required String listKey,
    required String Function(Map<String, dynamic> entry) valueOf,
    bool ltr = false,
  }) {
    final serverEntries = _entryList(server, listKey);
    final clientEntries = _entryList(client, listKey);
    final keys = <(String, String)>{
      for (final e in [...serverEntries, ...clientEntries])
        ('${e['fieldCode'] ?? ''}', '${e['valueIndex'] ?? ''}'),
    };
    final sorted = keys.toList()
      ..sort((a, b) {
        final byField = a.$1.compareTo(b.$1);
        return byField != 0 ? byField : a.$2.compareTo(b.$2);
      });
    for (final (fieldCode, valueIndex) in sorted) {
      Map<String, dynamic>? findIn(List<Map<String, dynamic>> entries) {
        for (final e in entries) {
          if ('${e['fieldCode'] ?? ''}' == fieldCode &&
              '${e['valueIndex'] ?? ''}' == valueIndex) {
            return e;
          }
        }
        return null;
      }

      final serverEntry = findIn(serverEntries);
      final clientEntry = findIn(clientEntries);
      final needsIndex =
          valueIndex.isNotEmpty &&
          sorted.where((k) => k.$1 == fieldCode).length > 1;
      final label = needsIndex
          ? '${fieldLabel(fieldCode)} · $valueIndex'
          : fieldLabel(fieldCode);
      addRow(
        label,
        serverEntry == null ? _emptyValue : valueOf(serverEntry),
        clientEntry == null ? _emptyValue : valueOf(clientEntry),
        ltr: ltr,
      );
    }
  }

  addListRows(listKey: 'measurements', valueOf: measurementText, ltr: true);
  addListRows(listKey: 'issueValues', valueOf: issueValueText);

  addRow(
    '${t(TechnicianKeys.technicianNotes)} · EN',
    _noteFor(server, 'notesEn'),
    _noteFor(client, 'notesEn'),
  );
  addRow(
    '${t(TechnicianKeys.technicianNotes)} · AR',
    _noteFor(server, 'notesAr'),
    _noteFor(client, 'notesAr'),
  );
  final reasonCode =
      _scalarText(client, const ['reasonCode']) ??
      _scalarText(server, const ['reasonCode']);
  if (reasonCode != null) {
    addRow(
      humanizeServedWords('reasonCode'),
      humanizeServedWords(_scalarText(server, const ['reasonCode']) ?? '')
          .ifEmpty(_emptyValue),
      humanizeServedWords(_scalarText(client, const ['reasonCode']) ?? '')
          .ifEmpty(_emptyValue),
    );
  }

  // Any remaining scalar field renders humanized — never a raw key.
  const knownKeys = <String>{
    'id', 'jobId', 'itemCode', 'itemVersionId', 'baseVersion', 'clientRevision',
    'serverRevision', 'version', 'state', 'suggestedResultCode', 'suggestedScore',
    'bandResultCode', 'evidence', 'issueValues', 'measurements', 'resultCode',
    'result', 'severityCode', 'severity', 'score', 'notesEn', 'notesAr', 'notes',
    'reasonCode', 'measurementValue', 'measurement', 'measurementUnit', 'mutation',
    'reportLine',
  };
  final extraKeys = <String>{
    for (final map in [server, client])
      for (final entry in map.entries)
        if (!knownKeys.contains(entry.key) &&
            (entry.value is String ||
                entry.value is num ||
                entry.value is bool))
          entry.key,
  }.toList()..sort();
  String unknownValue(Map<String, dynamic> map, String key) {
    final value = _scalarText(map, [key]) ?? _emptyValue;
    // Enum-shaped served values render as words, never raw codes.
    if (RegExp(r'^[A-Z][A-Z0-9_]+$').hasMatch(value)) {
      return humanizeServedWords(value);
    }
    return value;
  }

  for (final key in extraKeys) {
    addRow(
      humanizeServedWords(key),
      unknownValue(server, key),
      unknownValue(client, key),
    );
  }

  return out;
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

List<Map<String, dynamic>> _entryList(Map<String, dynamic> map, String key) {
  final raw = map[key];
  if (raw is! List) {
    return const <Map<String, dynamic>>[];
  }
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList(growable: false);
}

Map<String, dynamic> _flattenPayload(Map<String, dynamic>? raw) {
  if (raw == null) return const {};
  final nested = raw['mutation'];
  if (nested is Map<String, dynamic>) {
    return {...raw, ...nested};
  }
  return raw;
}

Map<String, dynamic>? _asMap(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on Object {
    return null;
  }
}
