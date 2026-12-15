import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'l10n_gate_lib.dart' as gate;

/// L1-01 parity proof: every frozen JSON key converts to an ARB key whose
/// value equals the source JSON value byte-for-byte, modulo documented
/// waivers in arb/key-map.json (ICU-validity fixes, or omissions where the
/// source ICU syntax is unparseable and the en template fallback applies).
const _namespaces = <String>[
  'common',
  'platform_admin',
  'technician',
  'workshop_admin',
];
const _locales = <String>['en', 'ar', 'es', 'fr'];

Map<String, dynamic> _loadJson(String path) {
  final decoded = jsonDecode(File(path).readAsStringSync());
  return (decoded as Map).cast<String, dynamic>();
}

List<String> _selectorsOf(String value) {
  final re = RegExp(r'\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*,\s*([A-Za-z]+)\s*,');
  final out = re.allMatches(value).map((m) => '${m[1]}:${m[2]}').toList()
    ..sort();
  return out;
}

// Placeholder args use the shared ICU-clause-aware parser in
// l10n_gate_lib.dart (see gate.argsOf) — one semantics for all gates.

void main() {
  final cwd = Directory.current.path;
  final root = '$cwd/../../..';
  final keyMap = _loadJson('$cwd/arb/key-map.json');
  final namespaces = (keyMap['namespaces'] as Map).cast<String, dynamic>();
  // L1-02: waivers are sourced from the shrink-only arb/l10n-waivers.json
  // (asserted bidirectionally in l10n_gates_test.dart), not from key-map.
  final waiversDoc = _loadJson('$cwd/arb/l10n-waivers.json');
  final waivers = <String, Map<String, dynamic>>{};
  for (final w in (waiversDoc['waivers'] as List).cast<Map>()) {
    final m = w.cast<String, dynamic>();
    if (m['kind'] != 'icu-validity-fix') continue;
    waivers['${m['namespace']}|${m['locale']}|${m['key']}'] = m;
  }

  test('every frozen key converts byte-for-byte (modulo waivers)', () {
    var total = 0;
    var sourceMissing = 0;
    var waiverOmits = 0;
    for (final ns in _namespaces) {
      final nsMap = (namespaces[ns] as Map).cast<String, dynamic>();
      total += nsMap.length;
      final sources = <String, Map<String, dynamic>>{
        for (final loc in _locales)
          loc: _loadJson('$root/server/src/main/resources/i18n/$ns/$loc.json'),
      };
      final arbs = <String, Map<String, dynamic>>{
        for (final loc in _locales)
          loc: _loadJson('$cwd/arb/$ns/${ns}_$loc.arb')
            ..removeWhere((k, _) => k.startsWith('@')),
      };
      for (final entry in nsMap.entries) {
        final jsonKey = entry.key;
        final arbKey = (entry.value as Map)['arbKey'] as String;
        for (final loc in _locales) {
          final waiver = waivers['$ns|$loc|$jsonKey'];
          final arb = arbs[loc]!;
          if (!sources[loc]!.containsKey(jsonKey)) {
            sourceMissing++;
            expect(
              arb.containsKey(arbKey),
              isFalse,
              reason:
                  '$ns/$loc:$jsonKey missing in source must be absent in ARB',
            );
            continue;
          }
          if (waiver != null && waiver['after'] == null) {
            waiverOmits++;
            expect(
              arb.containsKey(arbKey),
              isFalse,
              reason: '$ns/$loc:$jsonKey invalid-ICU waiver must be omitted',
            );
            continue;
          }
          if (waiver != null) {
            // Hardened (L1-02): waiver.before must be the exact source value.
            expect(
              waiver['before'],
              sources[loc]![jsonKey],
              reason:
                  '$ns/$loc:$jsonKey waiver.before != source value (stale waiver?)',
            );
          }
          final expected =
              (waiver?['after'] as String?) ?? sources[loc]![jsonKey] as String;
          final actual = arb[arbKey];
          expect(
            actual,
            isA<String>(),
            reason: '$ns/$loc:$jsonKey ($arbKey) missing in ARB',
          );
          expect(
            actual,
            expected,
            reason: '$ns/$loc:$jsonKey value drift (modulo waiver)',
          );
          final actualStr = actual as String;
          expect(
            _selectorsOf(actualStr),
            _selectorsOf(expected),
            reason: '$ns/$loc:$jsonKey ICU selector drift vs expected',
          );
          expect(
            gate.argsOf(actualStr),
            gate.argsOf(expected),
            reason: '$ns/$loc:$jsonKey placeholder arg drift vs expected',
          );
        }
      }
    }
    expect(total, 4777, reason: 'frozen key universe size changed');
    // 56 missing instances over 39 distinct keys (L0 B1.1: platform ar8/es17/fr17 + technician ar14).
    expect(
      sourceMissing,
      56,
      reason: 'L0 missing-per-locale instance count changed',
    );
    expect(waiverOmits, 15, reason: 'invalid-ICU omissions changed');
  });

  test('en ICU plural keys round-trip as ICU plural (not flattened)', () {
    var pluralKeys = 0;
    for (final ns in _namespaces) {
      final enSource = _loadJson(
        '$root/server/src/main/resources/i18n/$ns/en.json',
      );
      final enArb = _loadJson('$cwd/arb/$ns/${ns}_en.arb')
        ..removeWhere((k, _) => k.startsWith('@'));
      final nsMap = (namespaces[ns] as Map).cast<String, dynamic>();
      for (final entry in nsMap.entries) {
        final enValue = enSource[entry.key] as String;
        if (!_selectorsOf(enValue).contains('count:plural')) continue;
        pluralKeys++;
        final arbKey = (entry.value as Map)['arbKey'] as String;
        final arbValue = enArb[arbKey] as String;
        expect(
          arbValue,
          contains(', plural,'),
          reason: '$ns:${entry.key} en ARB must keep ICU plural',
        );
        expect(
          _selectorsOf(arbValue),
          contains('count:plural'),
          reason: '$ns:${entry.key} en ARB plural selector lost',
        );
      }
    }
    expect(pluralKeys, 17, reason: 'en ICU plural key count changed');
  });

  test('ARB identifiers are valid Dart identifiers and collision-free', () {
    final ident = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
    for (final ns in _namespaces) {
      final nsMap = (namespaces[ns] as Map).cast<String, dynamic>();
      final seen = <String, String>{};
      for (final entry in nsMap.entries) {
        final arbKey = (entry.value as Map)['arbKey'] as String;
        expect(
          ident.hasMatch(arbKey),
          isTrue,
          reason: '$ns:${entry.key} -> "$arbKey" not a valid identifier',
        );
        expect(
          seen.containsKey(arbKey),
          isFalse,
          reason:
              '$ns arbKey collision: $arbKey '
              '(${seen[arbKey]} vs ${entry.key})',
        );
        seen[arbKey] = entry.key;
      }
    }
  });
}
