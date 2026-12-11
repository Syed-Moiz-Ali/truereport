import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// T0 hygiene ratchets for the Torque rebuild. Every count below was frozen
/// at the T0 baseline (see docs/redesign/technician/AUDIT.md § debt); later
/// waves may only lower them. A new offender fails immediately.

Map<String, String> _readSources(String root, {bool dartOnly = true}) {
  final dir = Directory(root);
  final out = <String, String>{};
  if (!dir.existsSync()) return out;
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File &&
        entity.path.endsWith('.dart') &&
        (!dartOnly || true)) {
      final normalized = entity.path.replaceAll('\\', '/');
      final idx = normalized.indexOf('lib/');
      if (idx < 0) continue;
      out[normalized.substring(idx)] = entity.readAsStringSync();
    }
  }
  return out;
}

int _lineCount(String source) {
  if (source.isEmpty) return 0;
  return source.split('\n').length - (source.endsWith('\n') ? 1 : 0);
}

void _checkRatchet(
  String label,
  Map<String, String> sources,
  Map<String, int> allowlist,
  int Function(String) countOf,
) {
  final violations = <String>[];
  sources.forEach((file, source) {
    final count = countOf(source);
    final allowed = allowlist[file] ?? 0;
    if (count > allowed) {
      violations.add('$file: $count > $allowed');
    }
  });
  expect(
    violations,
    isEmpty,
    reason: '$label ratchet:\n${violations.join('\n')}',
  );
}

/// Files over the 400-line cap at T0 freeze (must only shrink).
const Set<String> _oversizedAllowlist = <String>{
  'lib/src/features/inspection/assessment_screen.dart',
  'lib/src/features/inspection/evidence_upload_queue.dart',
  'lib/src/features/inspection/item_sheet_view.dart',
  'lib/src/features/inspection/job_board_page.dart',
  'lib/src/features/inspection/job_board_view.dart',
  'lib/src/features/inspection/photo_markup_page.dart',
  'lib/src/features/jobs/bay_board.dart',
  'lib/src/features/review/summary_page.dart',
  'lib/src/features/review/summary_view.dart',
  'lib/src/features/sync/conflict_view.dart',
  'lib/src/features/sync/sync_conflict_page.dart',
  'lib/src/features/sync/sync_view.dart',
  'lib/src/inspection_models.dart',
  'lib/src/offline/offline_store.dart',
  'lib/src/technician_api.dart',
  'lib/src/ui/pit_board.dart',
  'lib/src/ui/pit_controls.dart',
  'lib/src/ui/pit_feedback.dart',
  'lib/src/ui/pit_surfaces.dart',
};

/// torque_palette.dart is the single hex source (T1); exempt from counts.
const String _paletteFile = 'lib/src/ui/torque/torque_palette.dart';

const Map<String, int> _rawHexAllowlist = <String, int>{
  'lib/src/features/review/signature_screen.dart': 2,
};
const int _rawHexTotalAllowlist = 2;

const Map<String, int> _colorsAllowlist = <String, int>{};
const int _colorsTotalAllowlist = 0;

const Map<String, int> _appBarAllowlist = <String, int>{
  'lib/src/technician_router.dart': 2,
};
const Map<String, int> _listTileAllowlist = <String, int>{};
const Map<String, int> _cardAllowlist = <String, int>{};
const Map<String, int> _circularProgressAllowlist = <String, int>{
  'lib/src/features/inspection/fieldwork/fieldwork_evidence_viewer.dart': 1,
  'lib/src/features/inspection/photo_markup_page.dart': 2,
};
const Map<String, int> _materialPageRouteAllowlist = <String, int>{
  'lib/src/features/inspection/assessment_screen.dart': 2,
  'lib/src/features/jobs/bay_home_page.dart': 1,
};

const Map<String, int> _labelHintAllowlist = <String, int>{
  'lib/src/features/inspection/assessment_screen.dart': 1,
  'lib/src/features/profile/profile_view.dart': 1,
  'lib/src/features/sync/sync_conflict_page.dart': 3,
  'lib/src/technician_router.dart': 1,
};

/// Feature files still importing the pit kit at T1 freeze. Each Torque
/// wave removes its screens from this set; the exact-set assertion in the
/// migration test makes the list shrink-only.
const Set<String> _pitMigrationAllowlist = <String>{
  'lib/src/features/inspection/assessment_screen.dart',
  'lib/src/features/inspection/assignment_invitation.dart',
  'lib/src/features/inspection/evidence_capture_sheet.dart',
  'lib/src/features/inspection/fieldwork/fieldwork_evidence_viewer.dart',
  'lib/src/features/inspection/item_sheet_view.dart',
  'lib/src/features/inspection/job_board_page.dart',
  'lib/src/features/inspection/job_board_view.dart',
  'lib/src/features/inspection/photo_markup_page.dart',
  'lib/src/features/inspection/vehicle_photo_gate.dart',
  'lib/src/features/jobs/bay_board.dart',
  'lib/src/features/jobs/bay_filter_sheet.dart',
  'lib/src/features/jobs/bay_home_page.dart',
  'lib/src/features/profile/inbox_view.dart',
  'lib/src/features/profile/profile_page.dart',
  'lib/src/features/profile/profile_view.dart',
  'lib/src/features/review/completed_view.dart',
  'lib/src/features/review/signature/signature_pad.dart',
  'lib/src/features/review/signature_view.dart',
  'lib/src/features/review/summary_view.dart',
  'lib/src/features/review/technician_completed_page.dart',
  'lib/src/features/sync/conflict_view.dart',
  'lib/src/features/sync/sync_format.dart',
  'lib/src/features/sync/sync_screen.dart',
  'lib/src/features/sync/sync_view.dart',
};

void main() {
  final lib = _readSources('lib');

  test('lib sources are present', () {
    expect(lib.length, greaterThan(50));
  });

  test('no file over 400 lines beyond the frozen allowlist', () {
    final offenders = <String>{
      for (final e in lib.entries)
        if (_lineCount(e.value) > 400) e.key,
    };
    expect(
      offenders,
      _oversizedAllowlist,
      reason:
          'Oversized set changed. New files over 400 lines must be split; '
          'shrinking the allowlist is expected as waves land.',
    );
  });

  test('raw Color(0x...) never exceeds the allowlist (palette exempt)', () {
    // torque_palette.dart is the single hex source (exempt, unlimited);
    // pit_tokens.dart is the legacy holdout frozen at 19 (T1.1) and only
    // shrinks as pit screens die. Everything else shares the 2-hex budget.
    final withoutPalette = Map<String, String>.from(lib)
      ..remove(_paletteFile)
      ..remove('lib/src/ui/pit_tokens.dart');
    _checkRatchet('Color(0x', withoutPalette, _rawHexAllowlist, (s) {
      return RegExp(r'Color\(0x').allMatches(s).length;
    });
    final total = withoutPalette.values.fold<int>(
      0,
      (sum, s) => sum + RegExp(r'Color\(0x').allMatches(s).length,
    );
    expect(total, lessThanOrEqualTo(_rawHexTotalAllowlist));
    final pitHex = RegExp(r'Color\(0x')
        .allMatches(lib['lib/src/ui/pit_tokens.dart'] ?? '')
        .length;
    expect(
      pitHex,
      lessThanOrEqualTo(19),
      reason: 'pit_tokens legacy hex grew to $pitHex (frozen at 19, T1.1)',
    );
  });

  test('Colors.* never exceeds the allowlist', () {
    _checkRatchet('Colors.', lib, _colorsAllowlist, (s) {
      return RegExp(r'\bColors\.').allMatches(s).length;
    });
    final total = lib.values.fold<int>(
      0,
      (sum, s) => sum + RegExp(r'\bColors\.').allMatches(s).length,
    );
    expect(total, lessThanOrEqualTo(_colorsTotalAllowlist));
  });

  test('features may import pit_* only from the migration allowlist', () {
    String resolve(String fromRel, String uri) {
      if (uri.startsWith('package:technician_app/')) {
        return 'lib/${uri.substring('package:technician_app/'.length)}';
      }
      if (uri.startsWith('package:') || uri.startsWith('dart:')) return '';
      final dir = fromRel.contains('/')
          ? fromRel.substring(0, fromRel.lastIndexOf('/'))
          : '';
      final parts = <String>[...dir.split('/').where((p) => p.isNotEmpty)];
      for (final seg in uri.split('/')) {
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
        } else if (seg != '.' && seg.isNotEmpty) {
          parts.add(seg);
        }
      }
      return parts.join('/');
    }

    final pitPattern = RegExp(r'^lib/src/ui/pit(_\w+)?\.dart$');
    final directive = RegExp(r"""(?:import|export)\s+'([^']+)'""");
    final importers = <String>{};
    lib.forEach((fromRel, source) {
      if (!fromRel.startsWith('lib/src/features/')) return;
      for (final m in directive.allMatches(source)) {
        if (pitPattern.hasMatch(resolve(fromRel, m.group(1)!))) {
          importers.add(fromRel);
          break;
        }
      }
    });
    expect(
      importers,
      _pitMigrationAllowlist,
      reason:
          'Pit importer set changed. New pit imports are forbidden; '
          'migrated files must be removed from the allowlist.',
    );
  });

  test('Material chrome never exceeds the T0 allowlist', () {
    _checkRatchet('AppBar', lib, _appBarAllowlist, (s) {
      return RegExp(r'\bAppBar\s*\(').allMatches(s).length;
    });
    _checkRatchet('ListTile', lib, _listTileAllowlist, (s) {
      return RegExp(r'\bListTile\s*\(').allMatches(s).length;
    });
    _checkRatchet('Card', lib, _cardAllowlist, (s) {
      return RegExp(r'\bCard\s*\(').allMatches(s).length;
    });
    _checkRatchet(
      'CircularProgressIndicator',
      lib,
      _circularProgressAllowlist,
      (s) {
        return RegExp(r'\bCircularProgressIndicator\s*\(').allMatches(s).length;
      },
    );
    _checkRatchet('MaterialPageRoute', lib, _materialPageRouteAllowlist, (s) {
      return RegExp(r'\bMaterialPageRoute\b').allMatches(s).length;
    });
  });

  test('no dead lib files (zero importers)', () {
    String resolve(String fromRel, String uri) {
      if (uri.startsWith('package:technician_app/')) {
        return 'lib/${uri.substring('package:technician_app/'.length)}';
      }
      if (uri.startsWith('package:') || uri.startsWith('dart:')) return '';
      final dir = fromRel.contains('/')
          ? fromRel.substring(0, fromRel.lastIndexOf('/'))
          : '';
      final parts = <String>[...dir.split('/').where((p) => p.isNotEmpty)];
      for (final seg in uri.split('/')) {
        if (seg == '..') {
          if (parts.isNotEmpty) parts.removeLast();
        } else if (seg != '.' && seg.isNotEmpty) {
          parts.add(seg);
        }
      }
      return parts.join('/');
    }

    final referenced = <String>{};
    final directive = RegExp(r"""(?:import|export)\s+'([^']+)'""");
    lib.forEach((fromRel, source) {
      for (final m in directive.allMatches(source)) {
        final target = resolve(fromRel, m.group(1)!);
        if (target.isNotEmpty) referenced.add(target);
      }
    });
    final dead = <String>[];
    for (final rel in lib.keys) {
      final base = rel.split('/').last;
      if (base == 'main.dart' || base == 'app.dart') continue;
      if (rel.contains('_io.dart') ||
          rel.contains('_web.dart') ||
          rel.contains('_stub.dart')) {
        continue;
      }
      if (lib[rel]!.contains(RegExp(r'^\s*part\s+of\s', multiLine: true))) {
        continue;
      }
      if (!referenced.contains(rel)) dead.add(rel);
    }
    expect(dead, isEmpty, reason: 'Dead lib files:\n${dead.join('\n')}');
  });

  test('no DateTime.now() in tests outside support/clock.dart', () {
    final violations = <String>[];
    final pattern = RegExp(r'DateTime\.now\(');
    for (final entity in Directory('test').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalized = entity.path.replaceAll('\\', '/');
      if (normalized.endsWith('test/support/clock.dart')) continue;
      if (normalized.endsWith('test/hygiene_test.dart')) continue;
      final lines = entity.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trimLeft().startsWith('//')) continue;
        if (pattern.hasMatch(lines[i])) {
          violations.add('$normalized:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('no hardcoded Text literals beyond the brand allowlist', () {
    const brandAllowlist = <String>{'TR'};
    final violations = <String>[];
    final pattern = RegExp(r"Text\(\s*'([^']*)'");
    lib.forEach((file, source) {
      for (final m in pattern.allMatches(source)) {
        final literal = m.group(1)!;
        if (literal.startsWith(r'$')) continue;
        if (brandAllowlist.contains(literal)) continue;
        violations.add('$file: Text(\'$literal\')');
      }
    });
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('raw label/title/hint strings never exceed the T0 allowlist', () {
    _checkRatchet('label/title/hint literals', lib, _labelHintAllowlist, (s) {
      return RegExp(r"(?:label|title|hint|hintText|labelText):\s*'[^']*'")
          .allMatches(s)
          .where((m) => !m.group(0)!.contains(":'\$"))
          .length;
    });
  });
}
