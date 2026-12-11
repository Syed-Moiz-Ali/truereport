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
/// [_knownGaps] records pre-existing translation holes in referenced keys
/// (legacy dashboard/profile/apps keys never translated into ar/es/fr; the
/// client falls back to English per key, so these render correctly). Remove
/// an entry when the bundle is completed; adding a new key to `lib/` without
/// all four bundles fails here until it is either translated or justified in
/// this list.
const Map<String, Set<String>> _knownGaps = <String, Set<String>>{
  'ar': <String>{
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
  },
  'es': <String>{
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
  },
  'fr': <String>{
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
  },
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
}
