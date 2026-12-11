import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_models.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_page.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_providers.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';

import '../support/shot.dart';
import 'translation_review_test.dart';

Future<void> _pumpSheetFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  testWidgets('translation_review_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_390.png');
  });

  testWidgets('translation_review_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_390_rtl.png');
  });

  testWidgets('translation_review_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_390_200.png');
  });

  testWidgets('translation_review_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_1024.png');
  });

  testWidgets('translation_review_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_1440.png');
  });

  testWidgets('translation_review_loading', (tester) async {
    final completer = Completer<List<PlatformLanguage>>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(
        api: RecordingTranslationReviewApi(),
        extra: <Override>[
          translationReviewLanguagesProvider.overrideWith(
            (ref) => completer.future,
          ),
        ],
      ),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_loading.png');
  });

  testWidgets('translation_review_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(
        api: RecordingTranslationReviewApi(
          items: const <TranslationReviewItem>[],
        ),
      ),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_empty.png');
  });

  testWidgets('translation_review_error', (tester) async {
    final api = RecordingTranslationReviewApi()..queueError = true;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: api),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_error.png');
  });

  testWidgets('translation_review_filtered', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(
      find.byKey(const Key('translation-review-filter-REVIEWED')),
    );
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_filtered.png');
  });

  testWidgets('translation_review_selected', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(
          const Key('translation-review-row-ITEM/item-2/instruction/ar'),
        ),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_selected.png');
  });

  testWidgets('translation_review_panel_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.ensureVisible(
      find.byKey(const Key('translation-review-row-ITEM/item-1/label/ar')),
    );
    await tester.tap(
      find.byKey(const Key('translation-review-row-ITEM/item-1/label/ar')),
    );
    await _pumpSheetFrames(tester);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_panel_sheet.png');
  });

  testWidgets('translation_reject_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(find.byKey(const Key('translation-review-reject')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_reject_sheet.png');
  });

  testWidgets('translation_review_filters_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(
      find.byKey(const Key('translation-review-filters-button')),
    );
    await _pumpSheetFrames(tester);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_filters_sheet.png');
  });

  testWidgets('translation_review_progress', (tester) async {
    final api = RecordingTranslationReviewApi()..jobsVariant = true;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: api),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_progress.png');
  });

  testWidgets('translation_review_failed_banner', (tester) async {
    final api = RecordingTranslationReviewApi()..failedOnlyVariant = true;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: api),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_failed_banner.png');
  });

  testWidgets('translation_review_failed_sheet', (tester) async {
    final api = RecordingTranslationReviewApi()..failedOnlyVariant = true;
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: api),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(find.byKey(const Key('translation-review-failed')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_review_failed_sheet.png');
  });

  testWidgets('translation_bulk_approve_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w7bTestMessages,
      overrides: w7bOverrides(api: RecordingTranslationReviewApi()),
      child: const TranslationReviewPage(initialLanguage: 'ar'),
    );
    await tester.tap(find.byKey(const Key('translation-review-bulk-approve')));
    await _pumpSheetFrames(tester);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/translation_bulk_approve_sheet.png');
  });
}
