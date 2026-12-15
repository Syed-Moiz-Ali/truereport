/// Duplicate-key and key-map stability gates (L1-02 gate d).
///
/// Split from l10n_gate_lib.dart to respect the 400-line new-file cap.
/// Identifier recomputation mirrors generate_ui_keys.dart:114-167 and
/// tools/loc/convert_json_to_arb.mjs — drift between the three is a failure.
library;

import 'l10n_gate_lib.dart';

/// Gate (d1): duplicate keys in raw ARB text (per file, metadata included).
List<L10nFinding> duplicateKeyFindings({
  required String namespace,
  required Map<String, String> arbKeyToJsonKey,
  required Map<String, String> rawByLocale,
}) {
  final findings = <L10nFinding>[];
  // Top-level ARB keys only: converter emits exactly two-space indent;
  // deeper lines are @metadata (description/placeholders/type) nesting.
  final keyRe = RegExp(r'^  "([^"]+)"\s*:', multiLine: true);
  for (final entry in rawByLocale.entries) {
    final seen = <String>{};
    for (final m in keyRe.allMatches(entry.value)) {
      final rawKey = m[1]!;
      if (rawKey.startsWith('@')) continue;
      if (!seen.add(rawKey)) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: entry.key,
            jsonKey: arbKeyToJsonKey[rawKey] ?? rawKey,
            kind: 'duplicate-key',
            detail: 'raw ARB key "$rawKey" occurs more than once',
          ),
        );
      }
    }
  }
  return findings;
}

const _dartKeywords = <String>{
  'abstract',
  'as',
  'assert',
  'async',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'type',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
};

String _lowerFirst(String s) =>
    s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
String _upperFirst(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Port of generate_ui_keys.dart toCamel (kept in lockstep; the converter
/// ports the same algorithm — drift between the three is a gate failure).
String toCamelIdentifier(String key) {
  final parts = key
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'kEmpty';
  var name = _lowerFirst(parts.first);
  for (var i = 1; i < parts.length; i++) {
    name += _upperFirst(parts[i]);
  }
  if (name.isEmpty) name = 'kEmpty';
  final first = name.codeUnitAt(0);
  final startsDigit = first >= 0x30 && first <= 0x39;
  if (startsDigit || _dartKeywords.contains(name)) {
    name = 'k${_upperFirst(name)}';
  }
  return name;
}

String _snakeIdentifier(String key) {
  var name = key
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (name.isEmpty) name = 'kEmpty';
  final first = name.codeUnitAt(0);
  final startsDigit = first >= 0x30 && first <= 0x39;
  if (startsDigit || _dartKeywords.contains(name)) {
    name = 'k${_upperFirst(name)}';
  }
  return name;
}

/// Gate (d2): duplicate identifiers + unstable mapping vs key-map.json.
/// [keyMapNs] maps jsonKey -> arbKey for one namespace.
List<L10nFinding> mappingFindings({
  required String namespace,
  required Map<String, String> keyMapNs,
}) {
  final findings = <L10nFinding>[];
  final seen = <String, String>{};
  final jsonKeys = keyMapNs.keys.toList()..sort();
  for (final jk in jsonKeys) {
    final base = toCamelIdentifier(jk);
    String expected;
    if (!seen.containsKey(base) || seen[base] == jk) {
      expected = base;
    } else {
      final sn = _snakeIdentifier(jk);
      if (!seen.containsKey(sn) || seen[sn] == jk) {
        expected = sn;
      } else {
        var suffix = 2;
        var candidate = '${sn}_$suffix';
        while (seen.containsKey(candidate) && seen[candidate] != jk) {
          suffix++;
          candidate = '${sn}_$suffix';
        }
        expected = candidate;
      }
    }
    seen[expected] = jk;
    final actual = keyMapNs[jk]!;
    if (actual != expected) {
      findings.add(
        L10nFinding(
          namespace: namespace,
          locale: 'en',
          jsonKey: jk,
          kind: 'unstable-mapping',
          detail: 'key-map arbKey "$actual" != recomputed "$expected"',
        ),
      );
    }
  }
  final byArbKey = <String, List<String>>{};
  for (final e in keyMapNs.entries) {
    byArbKey.putIfAbsent(e.value, () => []).add(e.key);
  }
  for (final e in byArbKey.entries) {
    if (e.value.length > 1) {
      for (final jk in e.value) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: 'en',
            jsonKey: jk,
            kind: 'duplicate-identifier',
            detail: 'arbKey "${e.key}" shared by ${e.value.join(', ')}',
          ),
        );
      }
    }
  }
  return findings;
}
