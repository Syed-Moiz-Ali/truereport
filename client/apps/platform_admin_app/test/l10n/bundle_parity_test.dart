import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../languages/languages_test.dart';
import '../localization/translation_review_test.dart';
import '../profile/profile_test.dart';
import '../support/overrides.dart';

/// Bundle parity guard (W8a.5).
///
/// `UiStrings.call` returns '' for a key missing from the served bundle, and
/// hand-written test maps masked dozens of such keys for several waves. This
/// test makes that class of bug fail loudly:
///
/// - every `PlatformAdminKeys` constant referenced from `lib/` must resolve
///   to a key present in `en.json`, and present in every other bundle unless
///   it is listed in [_knownGaps] below;
/// - no bundle may carry orphan keys outside `en`;
/// - no bundle value may be empty/whitespace;
/// - every entry of the shell and per-wave test message maps must exist in
///   the platform-admin or common `en` bundle with the identical value, so a
///   golden can never again show copy the bundle does not have.
///
/// [_knownGaps] is the escape hatch for a referenced key that genuinely
/// cannot be translated yet (placeholder-only or code-like values are
/// inserted into every bundle verbatim instead — see [_identicalByDesign]).
/// W10 closed the referenced backlog: every set below is empty, and the
/// COPY/identical guards at the end of this file keep it closed.
const Map<String, Set<String>> _knownGaps = <String, Set<String>>{
  'ar': <String>{},
  'es': <String>{},
  'fr': <String>{},
};

/// Keys whose es/fr translation landed in W10 (58 shared + 7 fr-only).
const Set<String> _w10ClosedEsFr = <String>{
  'activity.action.masterItemIssueFieldsUpdated',
  'button.optionValue.edit',
  'dashboard.config.categories',
  'dashboard.config.items',
  'dashboard.config.templates',
  'dashboard.config.versions',
  'dashboard.days',
  'dashboard.flow.created',
  'dashboard.flow.empty',
  'dashboard.flow.published',
  'dashboard.insights.error',
  'dashboard.insights.retry',
  'dashboard.languages.draft',
  'dashboard.languages.live',
  'dashboard.languages.review',
  'dashboard.languages.translating',
  'dashboard.reports.activeLinks',
  'dashboard.reports.documentsFailed',
  'dashboard.reports.documentsReady',
  'dashboard.reports.exports',
  'dashboard.reports.revokedLinks',
  'dashboard.reports.versions',
  'dashboard.status.title',
  'dashboard.workshops.empty',
  'field.category.select',
  'field.workshop.emailHelper',
  'page.languages.app.common',
  'page.languages.app.platformAdmin',
  'page.languages.app.technician',
  'page.languages.app.workshopAdmin',
  'page.languages.apps.count',
  'page.languages.apps.noCatalog',
  'page.languages.apps.title',
  'page.profile.account',
  'page.profile.administration',
  'page.profile.advanced',
  'page.profile.changePassword',
  'page.profile.direction.ltr',
  'page.profile.direction.rtl',
  'page.profile.field.direction',
  'page.profile.field.email',
  'page.profile.field.language',
  'page.profile.field.name',
  'page.profile.field.password',
  'page.profile.field.role',
  'page.profile.health.issue',
  'page.profile.health.issues',
  'page.profile.password.confirm',
  'page.profile.password.current',
  'page.profile.password.currentInvalid',
  'page.profile.password.failed',
  'page.profile.password.mismatch',
  'page.profile.password.new',
  'page.profile.password.policy',
  'page.profile.password.required',
  'page.profile.password.rule',
  'page.profile.password.submit',
  'page.profile.password.success',
  'page.profile.password.title',
  'page.profile.password.unchanged',
  'page.profile.passwordMasked',
  'page.profile.preferences',
  'page.profile.seedConfirm',
  'page.translationReview.failedTitleCount',
  'settings.audit.eventsCountCapped',
};

/// Keys whose ar translation landed in W10.
const Set<String> _w10ClosedAr = <String>{
  'checklist.templates.structure',
  'field.item.maxTyreAge',
  'page.translationReview.approveSelectedBodyUi',
  'page.translationReview.bulkApproveCountUiWithSkipped',
  'page.translationReview.bulkApproveCountWithSkipped',
  'page.translationReview.failedErrorTruncated',
  'page.translationReview.failedTitleCount',
  'page.translationReview.generateBody',
  'page.translationReview.issue.more',
  'reference.impactConfirm',
  'reference.valueParentLabel',
};

/// Closed keys allowed to be byte-identical to English in a filled bundle:
/// app display names shipped untranslated in es/fr before W10, a
/// legitimate fr cognate, and the symbol-only password mask.
const Set<String> _identicalByDesign = <String>{
  'page.languages.app.technician',
  'page.languages.app.workshopAdmin',
  'page.profile.administration',
  'page.profile.passwordMasked',
};

/// Referenced keys allowed to stay byte-identical to English per language
/// (W11): role/product names, emails, direction tokens, symbols, and
/// legitimate cognates whose shipped spelling matches English. Everything
/// else referenced and prose-like must differ per language — see the
/// 'referenced prose keys read in their own language' test below.
const Map<String, Set<String>> _identicalByDesignByLang = <String, Set<String>>{
  'ar': <String>{
    'activity.role.workshopAdmin',
    'header.help.contact',
    'label.direction.ltr',
    'label.direction.rtl',
    'login.emailHint',
    'shortcut.ctrlK',
  },
  'es': <String>{
    'activity.role.platformAdmin',
    'activity.role.workshopAdmin',
    'auditDetailId',
    'dashRange14d',
    'dashRange30d',
    'dashRange7d',
    'dashTotalCount',
    'filter.audit.actor',
    'header.help.contact',
    'header.title',
    'label.direction.ltr',
    'label.direction.rtl',
    'login.emailHint',
    'nav.dashboard',
    'page.languages.app.technician',
    'page.languages.app.workshopAdmin',
    'page.profile.passwordMasked',
    'reference.toneInfo',
    'reference.toneNeutral',
    'tab.optionSets.enums',
    'table.audit.actor',
    'taxonomy.no',
    'translationReviewOriginManual',
    'audit.reason.legal',
    'shortcut.ctrlK',
  },
  'fr': <String>{
    'activity.reason.expansion',
    'auditDetailId',
    'checklistColVersion',
    'dashConfig',
    'field.measure.direction',
    'filter.audit.action',
    'header.help.contact',
    'header.notifications',
    'header.notifications.title',
    'label.direction.ltr',
    'label.direction.rtl',
    'login.emailHint',
    'page.languages.app.technician',
    'page.languages.app.workshopAdmin',
    'page.languages.sourceDefault',
    'page.profile.administration',
    'page.profile.passwordMasked',
    'reference.toneDanger',
    'reference.transitionsTitle',
    'templateVersionsMany',
    'templateVersionsOne',
    'workshopsColContact',
    'review.field.instruction',
    'review.field.description',
    'review.field.note',
    'audit.reason.expansion',
    'shortcut.ctrlK',
  },
};

/// Common-bundle keys allowed identical to English per language (W11.1):
/// role names only — every other referenced common prose key must differ.
const Map<String, Set<String>> _identicalByDesignCommonByLang =
    <String, Set<String>>{
      'ar': <String>{'role.workshopAdmin'},
      'es': <String>{'role.platformAdmin', 'role.workshopAdmin'},
      'fr': <String>{},
    };

void main() {
  const codes = <String>['en', 'ar', 'es', 'fr'];
  final bundles = <String, Map<String, dynamic>>{};
  for (final code in codes) {
    final file = File(
      '../../../server/src/main/resources/i18n/platform_admin/$code.json',
    );
    bundles[code] = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }
  final en = bundles['en']!;
  final commonEn = jsonDecode(
    File('../../../server/src/main/resources/i18n/common/en.json')
        .readAsStringSync(),
  ) as Map<String, dynamic>;

  Map<String, String> parsePlatformAdminKeys() {
    final source = File(
      '../../packages/l10n/lib/src/ui_messages/keys/platform_admin_keys.dart',
    ).readAsStringSync();
    final pattern = RegExp(
      r"static const\s+(\w+)\s*=\s*UiMessageKey\.platformAdmin\(\s*'([^']+)'",
      multiLine: true,
    );
    return <String, String>{
      for (final match in pattern.allMatches(source))
        match.group(1)!: match.group(2)!,
    };
  }

  Set<String> referencedConstantNames() {
    final pattern = RegExp(r'PlatformAdminKeys\.([A-Za-z0-9_]+)');
    final names = <String>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        for (final match in pattern.allMatches(entity.readAsStringSync())) {
          names.add(match.group(1)!);
        }
      }
    }
    return names;
  }

  test('bundles parse and carry no orphan keys outside en', () {
    for (final code in codes) {
      expect(bundles[code], isNotEmpty, reason: '$code bundle is empty');
    }
    final orphans = <String>[];
    for (final code in codes.skip(1)) {
      for (final key in bundles[code]!.keys) {
        if (!en.containsKey(key)) orphans.add('$code: $key');
      }
    }
    expect(
      orphans,
      isEmpty,
      reason: 'Keys present outside en.json:\n${orphans.join('\n')}',
    );
  });

  test('no bundle value is empty or whitespace', () {
    final violations = <String>[];
    for (final code in codes) {
      bundles[code]!.forEach((key, value) {
        if (value is String && value.trim().isEmpty) {
          violations.add('$code: $key');
        } else if (value is! String) {
          violations.add('$code: $key (non-string value)');
        }
      });
    }
    expect(
      violations,
      isEmpty,
      reason: 'Empty/whitespace values:\n${violations.join('\n')}',
    );
  });

  test('every referenced PlatformAdminKeys resolves in en and all bundles', () {
    final constants = parsePlatformAdminKeys();
    final referenced = referencedConstantNames();
    final missing = <String>[];
    for (final name in referenced) {
      final literal = constants[name];
      if (literal == null) {
        missing.add('$name: no such constant in platform_admin_keys.dart');
        continue;
      }
      if (!en.containsKey(literal)) {
        missing.add('$name ($literal): missing from en.json');
        continue;
      }
      for (final code in codes.skip(1)) {
        if (!bundles[code]!.containsKey(literal) &&
            !(_knownGaps[code]?.contains(literal) ?? false)) {
          missing.add('$name ($literal): missing from $code.json');
        }
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'Referenced keys missing from bundles:\n${missing.join('\n')}',
    );
  });

  test('test message maps match the en bundles exactly', () {
    final maps = <String, Map<String, String>>{
      'platformShellMessages': platformShellMessages,
      'w7aTestMessages': w7aTestMessages,
      'w7bTestMessages': w7bTestMessages,
      'w8aTestMessages': w8aTestMessages,
    };
    final mismatches = <String>[];
    maps.forEach((mapName, map) {
      map.forEach((key, value) {
        // Platform namespace wins, then the shared common namespace — the
        // same merge order the client's mergedMessages() applies.
        final bundleValue = en[key] ?? commonEn[key];
        if (bundleValue == null) {
          mismatches.add('$mapName: $key not in any en bundle (map: $value)');
        } else if (bundleValue != value) {
          mismatches.add('$mapName: $key map="$value" bundle="$bundleValue"');
        }
      });
    });
    expect(
      mismatches,
      isEmpty,
      reason:
          'Test-map divergences from the en bundles:\n'
          '${mismatches.join('\n')}',
    );
  });

  test('COPY.md rows are complete in all four languages and match bundles', () {
    final copy = File('../../../docs/redesign/platform/COPY.md')
        .readAsStringSync();
    final violations = <String>[];
    var rows = 0;
    for (final line in copy.split('\n')) {
      final match = RegExp(r"^\|\s*`([^`]+)`\s*\|").firstMatch(line);
      if (match == null) continue;
      rows++;
      final key = match.group(1)!;
      final parts = line.split('|');
      final cells = parts
          .sublist(1, parts.length - 1)
          .map((c) => c.trim().replaceAll('`', ''))
          .toList();
      if (cells.length != 5) {
        violations.add('$key: expected 5 cells, found ${cells.length}');
        continue;
      }
      final values = <String, String>{
        'en': cells[1],
        'ar': cells[2],
        'es': cells[3],
        'fr': cells[4],
      };
      values.forEach((code, value) {
        if (value.isEmpty || value == '—') {
          violations.add('$key: missing $code cell');
        } else if (bundles[code]!.containsKey(key) &&
            bundles[code]![key] != value) {
          violations.add(
            '$key: COPY $code cell "$value" != bundle "${bundles[code]![key]}"',
          );
        }
      });
    }
    expect(rows, greaterThan(0), reason: 'COPY.md table not found');
    expect(
      violations,
      isEmpty,
      reason: 'COPY.md completeness/drift:\n${violations.join('\n')}',
    );
  });

  test('W10-closed keys are translated, not identical to English', () {
    bool isProse(String v) =>
        RegExp(r'[A-Za-z]').hasMatch(v) && v.contains(' ');
    final violations = <String>[];
    void check(Set<String> keys, List<String> codes) {
      for (final key in keys) {
        if (_identicalByDesign.contains(key)) continue;
        final english = en[key];
        if (english == null || !isProse(english)) continue;
        for (final code in codes) {
          final value = bundles[code]![key];
          if (value == null) {
            violations.add('$key: missing from $code bundle');
          } else if (value.toLowerCase() == english.toLowerCase()) {
            violations.add(
              '$key: $code value still identical to English (case-insensitive)',
            );
          }
        }
      }
    }

    check(_w10ClosedEsFr, const <String>['es', 'fr']);
    check(_w10ClosedAr, const <String>['ar']);
    expect(
      violations,
      isEmpty,
      reason: 'Closed keys regressed to English:\n${violations.join('\n')}',
    );
  });

  test('referenced prose keys read in their own language', () {
    bool isProse(String v) {
      final stripped = v.replaceAll(RegExp(r'\{[^}]*\}'), '').trim();
      if (!RegExp(r'[A-Za-z]').hasMatch(stripped)) return false;
      if (stripped.contains('@')) return false;
      return stripped.contains(' ') || stripped.length >= 4;
    }

    final constants = parsePlatformAdminKeys();
    final violations = <String>[];
    for (final name in referencedConstantNames()) {
      final key = constants[name];
      if (key == null) continue;
      final english = en[key];
      if (english == null || !isProse(english)) continue;
      for (final code in const <String>['ar', 'es', 'fr']) {
        if (_identicalByDesignByLang[code]?.contains(key) ?? false) continue;
        final value = bundles[code]![key];
        // Case-insensitive on purpose: a value that only changes English's
        // casing (e.g. EN "Audit log" shipped as ES "Audit Log") is still
        // untranslated English and must fail here — TAIL.1.
        if (value != null && value.toLowerCase() == english.toLowerCase()) {
          violations.add(
            '$key: $code value identical to English (case-insensitive)',
          );
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'Referenced prose keys still reading in English:\n${violations.join('\n')}',
    );
  });

  test('referenced CommonKeys resolve and read in their own language', () {
    final commonBundles = <String, Map<String, dynamic>>{};
    for (final code in codes) {
      commonBundles[code] = jsonDecode(
        File('../../../server/src/main/resources/i18n/common/$code.json')
            .readAsStringSync(),
      ) as Map<String, dynamic>;
    }
    final commonEn = commonBundles['en']!;
    final commonKeysSource = File(
      '../../packages/l10n/lib/src/ui_messages/keys/common_keys.dart',
    ).readAsStringSync();
    final constPattern = RegExp(
      r"static const\s+(\w+)\s*=\s*UiMessageKey\.\w+\(\s*'([^']+)'",
      multiLine: true,
    );
    final constants = <String, String>{
      for (final m in constPattern.allMatches(commonKeysSource))
        m.group(1)!: m.group(2)!,
    };
    final refPattern = RegExp(r'CommonKeys\.([A-Za-z0-9_]+)');
    final referenced = <String>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        for (final m in refPattern.allMatches(entity.readAsStringSync())) {
          referenced.add(m.group(1)!);
        }
      }
    }
    bool isProse(String v) {
      final stripped = v.replaceAll(RegExp(r'\{[^}]*\}'), '').trim();
      if (!RegExp(r'[A-Za-z]').hasMatch(stripped)) return false;
      if (stripped.contains('@')) return false;
      return stripped.contains(' ') || stripped.length >= 4;
    }

    final violations = <String>[];
    for (final name in referenced) {
      final key = constants[name];
      if (key == null) {
        violations.add('$name: no such constant in common_keys.dart');
        continue;
      }
      final english = commonEn[key];
      if (english == null) {
        violations.add('$key: missing from common en.json');
        continue;
      }
      final englishText = english as String;
      for (final code in const <String>['ar', 'es', 'fr']) {
        final value = commonBundles[code]![key];
        if (value == null) {
          violations.add('$key: missing from common $code.json');
        } else if (isProse(englishText) &&
            value.toLowerCase() == englishText.toLowerCase() &&
            !(_identicalByDesignByLang[code]?.contains(key) ?? false) &&
            !(_identicalByDesignCommonByLang[code]?.contains(key) ?? false)) {
          violations.add('$key: $code value identical to English');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason: 'CommonKeys coverage gaps:\n${violations.join('\n')}',
    );
  });
}
