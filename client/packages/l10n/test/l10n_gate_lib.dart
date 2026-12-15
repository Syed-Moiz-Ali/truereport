/// Pure gate functions for L1-02 localization CI gates.
///
/// Findings are computed over in-memory ARB/source maps so synthetic
/// violations can be probed without touching files (see
/// l10n_gates_test.dart). Every finding prints as
/// `<namespace>/<locale> <jsonKey> [<kind>] <detail>` — never just a count.
///
/// Waivers live in arb/l10n-waivers.json and are shrink-only: the gates test
/// asserts an exact bijection between findings and waivers per kind, so a
/// stale waiver (finding fixed, entry left) fails just like an unwaived
/// finding.
library;

class L10nFinding {
  const L10nFinding({
    required this.namespace,
    required this.locale,
    required this.jsonKey,
    required this.kind,
    required this.detail,
  });

  final String namespace;
  final String locale;
  final String jsonKey;
  final String kind;
  final String detail;

  String get id => '$namespace|$locale|$jsonKey|$kind';

  @override
  String toString() => '$namespace/$locale $jsonKey [$kind] $detail';

  @override
  bool operator ==(Object other) =>
      other is L10nFinding &&
      namespace == other.namespace &&
      locale == other.locale &&
      jsonKey == other.jsonKey &&
      kind == other.kind;

  @override
  int get hashCode => Object.hash(namespace, locale, jsonKey, kind);
}

final _selectorRe = RegExp(
  r'\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*,\s*([A-Za-z]+)\s*,',
);
final _simpleRe = RegExp(r'\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*\}');

/// Sorted-unique placeholder arg names with ICU clause semantics: selector
/// args at depth 0, plus simple `{arg}` placeholders nested inside plural
/// clause bodies. Clause-body delimiters themselves (`=1{one}`) are NOT
/// placeholders — a naive regex would misread the body text as one.
List<String> argsOf(String value) {
  final args = <String>[];
  void add(String a) {
    if (!args.contains(a)) args.add(a);
  }

  var i = 0;
  while (i < value.length) {
    if (value[i] != '{') {
      i++;
      continue;
    }
    final sel = _selectorRe.matchAsPrefix(value, i);
    if (sel != null) {
      add(sel[1]!);
      final close = _matchingBrace(value, i);
      if (close < 0) break;
      final kwEnd = value.indexOf(sel[2]!, i) + sel[2]!.length;
      final bodyStart = value.indexOf(',', kwEnd);
      if (bodyStart >= 0 && bodyStart < close) {
        var j = bodyStart + 1;
        while (j < close) {
          while (j < close &&
              (value[j] == ' ' ||
                  value[j] == '\t' ||
                  value[j] == '\n' ||
                  value[j] == '\r')) {
            j++;
          }
          if (j >= close) break;
          while (j < close && value[j] != '{') {
            j++;
          }
          if (j < close && value[j] == '{') {
            final cEnd = _matchingBrace(value, j);
            if (cEnd < 0) break;
            final content = value.substring(j + 1, cEnd);
            for (final m in _simpleRe.allMatches(content)) {
              add(m[1]!);
            }
            j = cEnd + 1;
          }
        }
      }
      i = close + 1;
      continue;
    }
    final sim = _simpleRe.matchAsPrefix(value, i);
    if (sim != null) {
      add(sim[1]!);
      i += sim[0]!.length;
      continue;
    }
    i++;
  }
  args.sort();
  return args;
}

/// ICU selector args (first capture of each `{arg, keyword,`).
Set<String> selectorArgsOf(String value) =>
    _selectorRe.allMatches(value).map((m) => m[1]!).toSet();

int _matchingBrace(String text, int open) {
  var depth = 0;
  for (var i = open; i < text.length; i++) {
    if (text[i] == '{') depth++;
    if (text[i] == '}') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// Plural/select skeleton: `arg:keyword(label,label)` per selector, sorted.
List<String> skeletonOf(String value) {
  final out = <String>[];
  for (final m in _selectorRe.allMatches(value)) {
    final arg = m[1]!;
    final keyword = m[2]!;
    final labels = <String>[];
    final open = value.indexOf('{', m.start);
    final kwEnd = value.indexOf(keyword, m.start) + keyword.length;
    final bodyStart = value.indexOf(',', kwEnd);
    final close = open < 0 ? -1 : _matchingBrace(value, open);
    if (close > 0 && bodyStart >= 0 && keyword == 'plural') {
      var i = bodyStart + 1;
      while (i < close) {
        while (i < close && RegExp(r'\s').hasMatch(value[i])) {
          i++;
        }
        if (i >= close) break;
        final labelStart = i;
        while (i < close && value[i] != '{') {
          i++;
        }
        labels.add(value.substring(labelStart, i).trim());
        if (i < close && value[i] == '{') {
          final end = _matchingBrace(value, i);
          if (end < 0) break;
          i = end + 1;
        }
      }
    }
    labels.sort();
    out.add('$arg:$keyword(${labels.join(',')})');
  }
  out.sort();
  return out;
}

bool _listEq(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Gate (a): completeness — missing per locale, orphans, empty values.
List<L10nFinding> completenessFindings({
  required String namespace,
  required Map<String, String> arbKeyToJsonKey,
  required Map<String, Map<String, String>> arbsByLocale,
}) {
  final findings = <L10nFinding>[];
  final en = arbsByLocale['en']!;
  for (final entry in arbsByLocale.entries) {
    final loc = entry.key;
    final arb = entry.value;
    for (final e in arb.entries) {
      if (e.value.trim().isEmpty) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: loc,
            jsonKey: arbKeyToJsonKey[e.key] ?? e.key,
            kind: 'empty-value',
            detail: 'empty ARB value for ${e.key}',
          ),
        );
      }
    }
    if (loc == 'en') continue;
    for (final ak in en.keys) {
      if (!arb.containsKey(ak)) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: loc,
            jsonKey: arbKeyToJsonKey[ak] ?? ak,
            kind: 'missing-in-locale',
            detail: 'absent in $loc ARB (en template fallback)',
          ),
        );
      }
    }
    for (final ak in arb.keys) {
      if (!en.containsKey(ak)) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: loc,
            jsonKey: arbKeyToJsonKey[ak] ?? ak,
            kind: 'orphan-key',
            detail: 'present in $loc ARB but absent from en template',
          ),
        );
      }
    }
  }
  return findings;
}

/// Gate (b): placeholder arg sets equal en's; selector args must be declared
/// `num` in the en @metadata types (`enTypesByArbKey`).
List<L10nFinding> placeholderFindings({
  required String namespace,
  required Map<String, String> arbKeyToJsonKey,
  required Map<String, Map<String, String>> arbsByLocale,
  required Map<String, Map<String, String>> enTypesByArbKey,
}) {
  final findings = <L10nFinding>[];
  final en = arbsByLocale['en']!;
  for (final entry in arbsByLocale.entries) {
    final loc = entry.key;
    if (loc == 'en') continue;
    for (final e in entry.value.entries) {
      final enValue = en[e.key];
      if (enValue == null) continue;
      final enArgs = argsOf(enValue);
      final locArgs = argsOf(e.value);
      if (!_listEq(enArgs, locArgs)) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: loc,
            jsonKey: arbKeyToJsonKey[e.key] ?? e.key,
            kind: 'arg-mismatch',
            detail: 'en args $enArgs != $loc args $locArgs',
          ),
        );
      }
      final declared = enTypesByArbKey[e.key] ?? const <String, String>{};
      for (final arg in selectorArgsOf(e.value)) {
        final type = declared[arg];
        if (type != null && type != 'num') {
          findings.add(
            L10nFinding(
              namespace: namespace,
              locale: loc,
              jsonKey: arbKeyToJsonKey[e.key] ?? e.key,
              kind: 'arg-mismatch',
              detail:
                  'placeholder $arg used as ICU selector in $loc '
                  'but en metadata declares type $type (must be num)',
            ),
          );
        }
      }
    }
  }
  return findings;
}

/// Gate (c): ICU plural/select skeleton preserved per locale (incl. reverse:
/// locale has a selector where en has none).
List<L10nFinding> pluralFindings({
  required String namespace,
  required Map<String, String> arbKeyToJsonKey,
  required Map<String, Map<String, String>> arbsByLocale,
}) {
  final findings = <L10nFinding>[];
  final en = arbsByLocale['en']!;
  for (final entry in arbsByLocale.entries) {
    final loc = entry.key;
    if (loc == 'en') continue;
    for (final e in entry.value.entries) {
      final enValue = en[e.key];
      if (enValue == null) continue;
      final enSkel = skeletonOf(enValue);
      final locSkel = skeletonOf(e.value);
      if (!_listEq(enSkel, locSkel)) {
        findings.add(
          L10nFinding(
            namespace: namespace,
            locale: loc,
            jsonKey: arbKeyToJsonKey[e.key] ?? e.key,
            kind: 'plural-drift',
            detail: 'en skeleton $enSkel != $loc skeleton $locSkel',
          ),
        );
      }
    }
  }
  return findings;
}
