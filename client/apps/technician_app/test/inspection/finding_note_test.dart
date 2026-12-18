import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/finding_note.dart';
import 'package:technician_app/src/field_role.dart';

const Map<String, Map<String, String>> _bundleByLang = {
  'en': {
    'ISSUE_TYPE': 'Issue type',
    'LOCATION': 'Location',
    'COMPONENT': 'Component',
    'CONDITION': 'Condition',
    'CAUSE': 'Cause',
    'ACTION': 'Action',
    'URGENCY': 'Urgency',
    'DTC_COUNT': 'DTC count',
    'DTC_CODE': 'DTC code',
  },
  'ar': {
    'ISSUE_TYPE': 'نوع العطل',
    'LOCATION': 'الموقع',
    'COMPONENT': 'الجزء',
    'CONDITION': 'الحالة',
    'CAUSE': 'السبب',
    'ACTION': 'الإجراء',
    'URGENCY': 'الأولوية',
    'DTC_COUNT': 'عدد رموز الأعطال',
    'DTC_CODE': 'رمز العطل',
  },
  'es': {
    'ISSUE_TYPE': 'Tipo de problema',
    'LOCATION': 'Ubicación',
    'COMPONENT': 'Componente',
    'CONDITION': 'Condición',
    'CAUSE': 'Causa',
    'ACTION': 'Acción',
    'URGENCY': 'Urgencia',
    'DTC_COUNT': 'Cantidad de DTC',
    'DTC_CODE': 'Código DTC',
  },
  'fr': {
    'ISSUE_TYPE': 'Type de problème',
    'LOCATION': 'Emplacement',
    'COMPONENT': 'Composant',
    'CONDITION': 'État',
    'CAUSE': 'Cause',
    'ACTION': 'Action',
    'URGENCY': 'Urgence',
    'DTC_COUNT': 'Nombre de DTC',
    'DTC_CODE': 'Code DTC',
  },
};

/// The contract bundle is keyed by legacy field code; the composer keys labels
/// by role (C4-01), so map each code through the same legacy mapping.
Map<FieldRole, String> _labelsFor(String language) {
  final bundle = _bundleByLang[language] ?? const <String, String>{};
  final labels = <FieldRole, String>{};
  for (final entry in bundle.entries) {
    final role = FieldRole.legacyFromCode(entry.key);
    if (role != null) {
      labels[role] = entry.value;
    }
  }
  return labels;
}

File _contractFile() {
  for (final candidate in const [
    'docs/contracts/finding-note-cases.json',
    '../../../docs/contracts/finding-note-cases.json',
  ]) {
    final f = File(candidate);
    if (f.existsSync()) return f;
  }
  throw StateError('Could not locate docs/contracts/finding-note-cases.json');
}

void main() {
  test('reproduces all 10 contract cases in docs/contracts/finding-note-cases.json', () {
    final raw = _contractFile().readAsStringSync();
    final cases = jsonDecode(raw) as List<dynamic>;
    expect(cases.length, 10);

    for (final entry in cases) {
      final c = entry as Map<String, dynamic>;
      final name = c['name'] as String;
      final language = c['language'] as String;
      final resultCode = c['resultCode'] as String?;
      final values = (c['values'] as List<dynamic>)
          .map((item) {
            final v = item as Map<String, dynamic>;
            return FindingNoteValue(
              fieldCode: v['fieldCode'] as String,
              label: v['label'] as String?,
              valueIndex: v['valueIndex'] as String?,
              optionCode: v['optionCode'] as String?,
              optionLabel: v['optionLabel'] as String?,
              numericValue: v['numericValue'] as num?,
              unitCode: v['unitCode'] as String?,
              textValue: v['textValue'] as String?,
              sortOrder: (v['sortOrder'] as int?) ?? 0,
            );
          })
          .toList(growable: false);

      final actual = composeFindingNote(
        language: language,
        resultCode: resultCode,
        values: values,
        standardLabels: _labelsFor(language),
      );
      expect(actual, c['expected'] as String, reason: 'Case $name');
    }
  });
}
