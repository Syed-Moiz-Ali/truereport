import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ratchet allowlist for raw `Color(0x...)` occurrences across `lib/`.
///
/// Later waves shrink this map toward zero (with `PtPalette` as the sole
/// allowed palette file). The test fails if any unlisted file adds a raw hex
/// colour or if a listed file exceeds its W0 baseline count.
const Map<String, int> rawColorAllowlist = <String, int>{
  'lib/src/components/platform_chips.dart': 2,
  'lib/src/components/platform_shell_sheets.dart': 1,
  'lib/src/features/checklist/catalog/catalog_ui.dart': 8,
  'lib/src/features/dashboard/platform_charts.dart': 10,
  'lib/src/features/dashboard/platform_quality_charts.dart': 1,
  'lib/src/features/dashboard/trellis/trellis_attention_sheet.dart': 1,
  'lib/src/features/dashboard/trellis/trellis_modules.dart': 1,
  'lib/src/features/dashboard/trellis/trellis_ribbon.dart': 3,
  'lib/src/features/dashboard/trellis/trellis_ui.dart': 16,
  'lib/src/features/master_library/master_item_editor_screen.dart': 1,
  'lib/src/features/master_library/master_library_screen.dart': 2,
  'lib/src/features/reference/reference_rows.dart': 1,
  'lib/src/features/settings/settings_tokens.dart': 20,
  'lib/src/features/workshops/atlas/atlas_ui.dart': 8,
  'lib/src/platform_theme.dart': 11,
};

/// Brand / structural literals allowed in `Text('...')` across `lib/`.
const Set<String> brandTextAllowlist = <String>{"'TrueReport'", "'404'"};

/// Ratchet allowlist for pre-existing hardcoded `Text('...')` literals in `lib/`
/// so no new hardcoded copy can be introduced during the rebuild.
const Map<String, int> legacyTextLiteralBudget = <String, int>{
  'lib/src/components/platform_context_bar.dart': 1,
  'lib/src/features/audit/audit_log_screen.dart': 1,
  'lib/src/features/dashboard/platform_charts.dart': 1,
  'lib/src/features/dashboard/platform_quality_charts.dart': 9,
  'lib/src/features/governance/config_health_screen.dart': 1,
  'lib/src/features/languages/languages_screen.dart': 1,
  'lib/src/features/localization/translation_review_screen.dart': 1,
  'lib/src/features/master_library/categories_screen.dart': 2,
  'lib/src/features/master_library/master_item_editor_screen.dart': 2,
  'lib/src/features/master_library/master_library_screen.dart': 2,
  'lib/src/features/master_library/option_sets_screen.dart': 1,
  'lib/src/features/templates/template_builder_screen.dart': 1,
  'lib/src/features/templates/templates_screen.dart': 1,
  'lib/src/features/workshops/atlas/workshop_grid_view.dart': 1,
};

int countRawHexColors(String source) =>
    RegExp(r'Color\(0x').allMatches(source).length;

List<String> findDisallowedTextLiterals(String source) {
  final pattern = RegExp(r"Text\(\s*'[^']*'");
  final bad = <String>[];
  for (final match in pattern.allMatches(source)) {
    final snippet = match.group(0) ?? '';
    final literal = snippet.substring(snippet.indexOf("'"));
    if (literal.startsWith(r"'$")) continue;
    if (brandTextAllowlist.contains(literal)) continue;
    bad.add(literal);
  }
  return bad;
}

const Set<String> paletteAllowlist = <String>{
  'lib/src/ui/pt_palette.dart',
};

String? checkRawColorRatchet(
  Map<String, String> sourcesByRelativePath, {
  Map<String, int> allowlist = rawColorAllowlist,
}) {
  for (final entry in sourcesByRelativePath.entries) {
    if (paletteAllowlist.contains(entry.key)) continue;
    final count = countRawHexColors(entry.value);
    if (count == 0) continue;
    final allowed = allowlist[entry.key];
    if (allowed == null) {
      return 'Unlisted file ${entry.key} contains $count raw Color(0x...)';
    }
    if (count > allowed) {
      return '${entry.key} increased raw Color(0x...) from $allowed to $count';
    }
  }
  return null;
}

String? checkTextLiteralRatchet(
  Map<String, String> sourcesByRelativePath, {
  Map<String, int> budget = legacyTextLiteralBudget,
}) {
  for (final entry in sourcesByRelativePath.entries) {
    final bad = findDisallowedTextLiterals(entry.value);
    if (bad.isEmpty) continue;
    final allowed = budget[entry.key] ?? 0;
    if (bad.length > allowed) {
      return '${entry.key} has ${bad.length} disallowed Text literals '
          '(budget $allowed): $bad';
    }
  }
  return null;
}

void main() {
  Map<String, String> readDartSourcesUnder(String relativeDir) {
    final dir = Directory(relativeDir);
    if (!dir.existsSync()) return const <String, String>{};
    final out = <String, String>{};
    for (final file in dir.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final normalized = file.path.replaceAll('\\', '/');
      final idx = normalized.indexOf('lib/');
      final rel = idx >= 0 ? normalized.substring(idx) : normalized;
      out[rel] = file.readAsStringSync();
    }
    return out;
  }

  test('ratchet detectors catch new raw colours and hardcoded Text literals', () {
    expect(
      checkRawColorRatchet(<String, String>{
        'lib/src/new_file.dart': 'const c = Color(0xFF123456);',
      }),
      isNotNull,
    );
    expect(
      checkRawColorRatchet(<String, String>{
        'lib/src/platform_theme.dart': List.filled(12, 'Color(0xFF000000)').join(' '),
      }),
      isNotNull,
    );
    expect(
      checkTextLiteralRatchet(<String, String>{
        'lib/src/new_file.dart': "child: Text('New hardcoded string')",
      }),
      isNotNull,
    );
    expect(
      checkTextLiteralRatchet(<String, String>{
        'lib/src/new_file.dart': "child: Text('TrueReport')",
      }),
      isNull,
    );
  });

  test('raw Color(0x...) count never exceeds the W0 ratchet allowlist', () {
    final sources = readDartSourcesUnder('lib');
    expect(sources, isNotEmpty);
    expect(checkRawColorRatchet(sources), isNull);
  });

  test('no new hardcoded Text(\'...\') literals outside brand allowlist', () {
    final sources = readDartSourcesUnder('lib');
    expect(sources, isNotEmpty);
    expect(checkTextLiteralRatchet(sources), isNull);
  });
}
