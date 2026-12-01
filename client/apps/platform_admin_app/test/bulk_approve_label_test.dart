import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_screen.dart';

UiMessageStrings stringsWith(Map<String, String> flat) {
  final catalog = <String, String>{...flat};
  return UiMessageStrings(
    catalogs: {
      'en': {'platform_admin': catalog},
    },
    activeLanguage: 'en',
    defaultLanguage: 'en',
  );
}

void main() {
  group('bulkApproveCountLabel (QB-8)', () {
    test('uses WithSkipped copy when skipped > 0 and keys exist', () {
      final strings = stringsWith({
        'page.translationReview.bulkApproveCountWithSkipped':
            '{eligible} eligible, {skipped} safety-critical skipped',
        'page.translationReview.bulkApproveCountUiWithSkipped':
            '{eligible} eligible, {skipped} safety-critical skipped',
        'page.translationReview.bulkApproveCount':
            'Approve all {count} pending',
        'page.translationReview.bulkApproveCountUi':
            'Approve all {count} strings',
      });

      expect(
        bulkApproveCountLabel(strings, uiText: false, eligible: 3, skipped: 2),
        '3 eligible, 2 safety-critical skipped',
      );
      expect(
        bulkApproveCountLabel(strings, uiText: true, eligible: 3, skipped: 2),
        '3 eligible, 2 safety-critical skipped',
      );
    });

    test('falls back to legacy copy when skipped is zero', () {
      final strings = stringsWith({
        'page.translationReview.bulkApproveCountWithSkipped':
            '{eligible} eligible, {skipped} safety-critical skipped',
        'page.translationReview.bulkApproveCount':
            'Approve all {count} pending',
        'page.translationReview.bulkApproveCountUi':
            'Approve all {count} strings',
      });

      expect(
        bulkApproveCountLabel(strings, uiText: false, eligible: 3, skipped: 0),
        'Approve all 3 pending',
      );
    });

    test('falls back when the bundle predates the new keys', () {
      final strings = stringsWith({
        'page.translationReview.bulkApproveCount':
            'Approve all {count} pending',
        'page.translationReview.bulkApproveCountUi':
            'Approve all {count} strings',
      });

      expect(
        bulkApproveCountLabel(strings, uiText: false, eligible: 3, skipped: 2),
        'Approve all 3 pending',
      );
    });
  });
}
