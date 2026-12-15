import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'l10n_gate_lib.dart';
import 'l10n_gate_mapping.dart';

/// L1-02 shrink-only localization gates.
///
/// Every finding must be waived in arb/l10n-waivers.json and every waiver
/// must still be needed (exact bijection per kind). Failures print
/// `<namespace>/<locale> <jsonKey> [<kind>] <detail>` per finding.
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

Map<String, String> _arbValues(Map<String, dynamic> arb) => {
  for (final e in arb.entries)
    if (!e.key.startsWith('@')) e.key: e.value as String,
};

/// arbKey -> declared placeholder types, from en @metadata entries.
Map<String, Map<String, String>> _enTypes(Map<String, dynamic> enArb) {
  final out = <String, Map<String, String>>{};
  for (final e in enArb.entries) {
    if (!e.key.startsWith('@') || e.value is! Map) continue;
    final meta = (e.value as Map).cast<String, dynamic>();
    final placeholders = (meta['placeholders'] as Map?)
        ?.cast<String, dynamic>();
    if (placeholders == null) continue;
    out[e.key.substring(1)] = {
      for (final p in placeholders.entries)
        p.key: ((p.value as Map)['type'] as String? ?? 'String'),
    };
  }
  return out;
}

String _waiverId(Map<String, dynamic> w) =>
    '${w['namespace']}|${w['locale']}|${w['key']}|${w['kind']}';

void _expectBijection(
  String label,
  List<L10nFinding> findings,
  List<Map<String, dynamic>> waiversOfKind,
) {
  final findingIds = findings.map((f) => f.id).toSet();
  final waiverIds = waiversOfKind.map(_waiverId).toSet();
  final unwaived = findings.where((f) => !waiverIds.contains(f.id)).toList();
  final stale = waiversOfKind.where((w) => !findingIds.contains(_waiverId(w)));
  if (unwaived.isNotEmpty || stale.isNotEmpty) {
    fail(
      '$label gate failed\n'
      '${unwaived.map((f) => 'UNWAIVED: $f').join('\n')}\n'
      '${stale.map((w) => 'STALE WAIVER: ${w['namespace']}/${w['locale']} ${w['key']} [${w['kind']}] ${w['reason']}').join('\n')}',
    );
  }
}

void main() {
  final cwd = Directory.current.path;
  final root = '$cwd/../../..';
  final keyMap = _loadJson('$cwd/arb/key-map.json');
  final namespaces = (keyMap['namespaces'] as Map).cast<String, dynamic>();
  final waiversDoc = _loadJson('$cwd/arb/l10n-waivers.json');
  final waivers = (waiversDoc['waivers'] as List)
      .map((w) => (w as Map).cast<String, dynamic>())
      .toList();
  List<Map<String, dynamic>> ofKind(String kind) =>
      waivers.where((w) => w['kind'] == kind).toList();

  Map<String, String> revMap(String ns) {
    final m = (namespaces[ns] as Map).cast<String, dynamic>();
    return {
      for (final e in m.entries) (e.value as Map)['arbKey'] as String: e.key,
    };
  }

  Map<String, Map<String, String>> arbsOf(String ns) => {
    for (final loc in _locales)
      loc: _arbValues(_loadJson('$cwd/arb/$ns/${ns}_$loc.arb')),
  };

  test('gate completeness: missing waived, no orphans, no empty values', () {
    final missing = <L10nFinding>[];
    final blocking = <L10nFinding>[];
    for (final ns in _namespaces) {
      final findings = completenessFindings(
        namespace: ns,
        arbKeyToJsonKey: revMap(ns),
        arbsByLocale: arbsOf(ns),
      );
      for (final f in findings) {
        (f.kind == 'missing-in-locale' ? missing : blocking).add(f);
      }
    }
    if (blocking.isNotEmpty) {
      fail(
        'gate completeness (orphan/empty) failed\n'
        '${blocking.join('\n')}',
      );
    }
    // ARB-absent keys split two ways: source-missing (waived
    // missing-in-locale) and invalid-ICU omissions (waived icu-validity-fix,
    // bijection-checked in the icu-validity gate). Partition omits out here.
    final omitIds = ofKind('icu-validity-fix')
        .where((w) => w['after'] == null)
        .map((w) => '${w['namespace']}|${w['locale']}|${w['key']}')
        .toSet();
    final sourceMissing = missing
        .where(
          (f) => !omitIds.contains('${f.namespace}|${f.locale}|${f.jsonKey}'),
        )
        .toList();
    _expectBijection(
      'gate completeness',
      sourceMissing,
      ofKind('missing-in-locale'),
    );
  });

  test(
    'gate placeholders: arg sets equal en unless waived; num types hold',
    () {
      final findings = <L10nFinding>[];
      for (final ns in _namespaces) {
        final enArb = _loadJson('$cwd/arb/$ns/${ns}_en.arb');
        findings.addAll(
          placeholderFindings(
            namespace: ns,
            arbKeyToJsonKey: revMap(ns),
            arbsByLocale: arbsOf(ns),
            enTypesByArbKey: _enTypes(enArb),
          ),
        );
      }
      _expectBijection('gate placeholders', findings, ofKind('arg-mismatch'));
    },
  );

  test(
    'gate plurals: ICU skeleton preserved unless waived (incl. reverse)',
    () {
      final findings = <L10nFinding>[];
      for (final ns in _namespaces) {
        findings.addAll(
          pluralFindings(
            namespace: ns,
            arbKeyToJsonKey: revMap(ns),
            arbsByLocale: arbsOf(ns),
          ),
        );
      }
      _expectBijection('gate plurals', findings, ofKind('plural-drift'));
    },
  );

  test('gate duplicates + key-map stability: no findings tolerated', () {
    final findings = <L10nFinding>[];
    for (final ns in _namespaces) {
      final nsMap = (namespaces[ns] as Map).cast<String, dynamic>();
      findings.addAll(
        mappingFindings(
          namespace: ns,
          keyMapNs: {
            for (final e in nsMap.entries)
              e.key: (e.value as Map)['arbKey'] as String,
          },
        ),
      );
      findings.addAll(
        duplicateKeyFindings(
          namespace: ns,
          arbKeyToJsonKey: revMap(ns),
          rawByLocale: {
            for (final loc in _locales)
              loc: File('$cwd/arb/$ns/${ns}_$loc.arb').readAsStringSync(),
          },
        ),
      );
    }
    if (findings.isNotEmpty) {
      fail('gate duplicates/key-map failed\n${findings.join('\n')}');
    }
  });

  test('gate icu-validity: ARB-vs-source deltas exactly the waiver set', () {
    final findings = <L10nFinding>[];
    for (final ns in _namespaces) {
      final arbs = arbsOf(ns);
      for (final loc in _locales) {
        final source = _loadJson(
          '$root/server/src/main/resources/i18n/$ns/$loc.json',
        );
        for (final e in source.entries) {
          final arbKey =
              ((namespaces[ns] as Map)[e.key] as Map)['arbKey'] as String;
          final arbValue = arbs[loc]![arbKey];
          if (arbValue == null) {
            findings.add(
              L10nFinding(
                namespace: ns,
                locale: loc,
                jsonKey: e.key,
                kind: 'icu-validity-fix',
                detail: 'present in source, omitted from ARB (invalid ICU)',
              ),
            );
          } else if (arbValue != e.value) {
            findings.add(
              L10nFinding(
                namespace: ns,
                locale: loc,
                jsonKey: e.key,
                kind: 'icu-validity-fix',
                detail: 'ARB value differs from source (documented fix)',
              ),
            );
          }
        }
      }
    }
    _expectBijection('gate icu-validity', findings, ofKind('icu-validity-fix'));
  });

  test('icu-validity-fix waivers carry before==source and after==ARB', () {
    for (final w in ofKind('icu-validity-fix')) {
      final ns = w['namespace'] as String;
      final loc = w['locale'] as String;
      final key = w['key'] as String;
      final source = _loadJson(
        '$root/server/src/main/resources/i18n/$ns/$loc.json',
      );
      expect(
        source[key],
        w['before'],
        reason: '$ns/$loc $key waiver.before != source value',
      );
      final arbKey = ((namespaces[ns] as Map)[key] as Map)['arbKey'] as String;
      final arb = _arbValues(_loadJson('$cwd/arb/$ns/${ns}_$loc.arb'));
      if (w['after'] == null) {
        expect(
          arb.containsKey(arbKey),
          isFalse,
          reason: '$ns/$loc $key waived-omit but present in ARB',
        );
      } else {
        expect(
          arb[arbKey],
          w['after'],
          reason: '$ns/$loc $key waiver.after != ARB value',
        );
      }
    }
  });

  // --- Probe tests: synthetic violations must produce findings (bite proof).
  test('PROBE completeness: en-only temp key fails the gate', () {
    final findings = completenessFindings(
      namespace: 'probe',
      arbKeyToJsonKey: const {'probeKey': 'probe.key'},
      arbsByLocale: {
        'en': {'probeKey': 'Hello'},
        'ar': <String, String>{},
      },
    );
    expect(
      findings.map((f) => f.id),
      contains('probe|ar|probe.key|missing-in-locale'),
    );
  });

  test('PROBE placeholder: changed placeholder arg fails the gate', () {
    final findings = placeholderFindings(
      namespace: 'probe',
      arbKeyToJsonKey: const {'greeting': 'greeting'},
      arbsByLocale: {
        'en': {'greeting': 'Hello {name}'},
        'es': {'greeting': 'Hola {nombre}'},
      },
      enTypesByArbKey: const {
        'greeting': {'name': 'String'},
      },
    );
    expect(
      findings.map((f) => f.id),
      contains('probe|es|greeting|arg-mismatch'),
    );
  });

  test('PROBE plural: extra category in locale skeleton fails the gate', () {
    final findings = pluralFindings(
      namespace: 'probe',
      arbKeyToJsonKey: const {'items': 'items'},
      arbsByLocale: {
        'en': {'items': '{count, plural, =1{one} other{many}}'},
        'fr': {
          'items': '{count, plural, =1{un} other{plusieurs} few{quelques}}',
        },
        'ar': {'items': '{count} عنصر'},
      },
    );
    expect(
      findings.map((f) => f.id),
      containsAll(<String>[
        'probe|fr|items|plural-drift',
        'probe|ar|items|plural-drift',
      ]),
    );
  });

  test('PROBE control: complete synthetic ARB set passes all gates', () {
    final arbs = <String, Map<String, String>>{
      'en': {'items': '{count, plural, =1{one} other{many}}'},
      'fr': {'items': '{count, plural, =1{un} other{plusieurs}}'},
    };
    expect(
      completenessFindings(
        namespace: 'probe',
        arbKeyToJsonKey: const {'items': 'items'},
        arbsByLocale: arbs,
      ),
      isEmpty,
    );
    expect(
      placeholderFindings(
        namespace: 'probe',
        arbKeyToJsonKey: const {'items': 'items'},
        arbsByLocale: arbs,
        enTypesByArbKey: const {
          'items': {'count': 'num'},
        },
      ),
      isEmpty,
    );
    expect(
      pluralFindings(
        namespace: 'probe',
        arbKeyToJsonKey: const {'items': 'items'},
        arbsByLocale: arbs,
      ),
      isEmpty,
    );
  });
}
