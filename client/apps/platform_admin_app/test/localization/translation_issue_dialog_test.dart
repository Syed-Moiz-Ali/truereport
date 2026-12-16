import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/features/localization/manual_translation_models.dart';
import 'package:platform_admin_app/src/features/localization/translation_issue_dialog.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import '../support/shot.dart';

/// FIX.4/IMP-03: per-row Generate/Write in the readiness (blocker) dialog —
/// busy and result/error states inline, row actions never primary (the
/// dialog footer keeps the single primary).
const Map<String, String> _messages = <String, String>{
  'button.cancel': 'Cancel',
  'button.save': 'Save',
  'button.close': 'Close',
  'state.error': 'Something went wrong',
  'page.translationReview.blocked.open': 'Open review queue',
  'page.translationReview.blocked.generate': 'Generate',
  'page.translationReview.blocked.write': 'Write',
  'page.translationReview.blocked.writeLabel': 'Translation',
  'page.translationReview.blocked.generatedPending':
      'Generated — pending review',
  'page.translationReview.blocked.written': 'Written and approved',
  'page.translationReview.blocked.providerDown': 'Translation service unavailable. Try again later, or write the translation manually.',
  'page.translationReview.blocked.alreadyApproved':
      'Already approved — nothing to generate.',
};

const TranslationIssue _issue = TranslationIssue(
  entityType: 'ITEM',
  entityId: 'item-1',
  field: 'label',
  lang: 'es',
  reason: 'PENDING_REVIEW',
);

ManualTranslationUnit _unit(String body, {String status = 'PENDING_REVIEW'}) =>
    ManualTranslationUnit(
      entityType: 'ITEM',
      entityId: 'item-1',
      field: 'label',
      sourceText: 'Brake pedal',
      text: body,
      status: status,
      origin: 'MACHINE',
    );

Future<void> _pumpRow(
  WidgetTester tester, {
  TranslationIssueGenerate? onGenerate,
  TranslationIssueWrite? onWrite,
  Size size = const Size(390, 844),
}) async {
  await pumpShot(
    tester,
    size: size,
    messages: _messages,
    child: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: TranslationIssueRow(
          issue: _issue,
          strings: UiStrings.fromMessages(_messages),
          openKey: const Key('translation-issue-open-0'),
          generateKey: const Key('translation-issue-generate-0'),
          writeKey: const Key('translation-issue-write-0'),
          onOpen: () {},
          onGenerate: onGenerate,
          onWrite: onWrite,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('generate shows busy, then the pending-review result', (
    tester,
  ) async {
    final completer = Completer<ManualTranslationUnit>();
    var calls = 0;
    await _pumpRow(
      tester,
      onGenerate: (_) {
        calls++;
        return completer.future;
      },
    );

    await tester.tap(find.byKey(const Key('translation-issue-generate-0')));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Busy generation ignores further taps.
    await tester.tap(find.byKey(const Key('translation-issue-generate-0')));
    await tester.pump();
    expect(calls, 1);

    completer.complete(_unit('[[es]] Pedal de freno'));
    await tester.pumpAndSettle();

    expect(find.text('[[es]] Pedal de freno'), findsOneWidget);
    expect(find.text('Generated — pending review'), findsOneWidget);
    expect(find.byKey(const Key('translation-issue-result')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('generate maps 503 provider-down and 409 already-approved', (
    tester,
  ) async {
    await _pumpRow(
      tester,
      onGenerate: (_) async => throw const ApiFailure(
        code: 'TRANSLATION_PROVIDER_UNAVAILABLE',
        messageKey: 'error.translation.providerUnavailable',
        statusCode: 503,
      ),
    );
    await tester.tap(find.byKey(const Key('translation-issue-generate-0')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Translation service unavailable'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('translation-issue-error')), findsOneWidget);

    await _pumpRow(
      tester,
      onGenerate: (_) async => throw const ApiFailure(
        code: 'TRANSLATION_ALREADY_REVIEWED',
        messageKey: 'error.translation.alreadyReviewed',
        statusCode: 409,
      ),
    );
    await tester.tap(find.byKey(const Key('translation-issue-generate-0')));
    await tester.pumpAndSettle();
    expect(
      find.text('Already approved — nothing to generate.'),
      findsOneWidget,
    );
  });

  testWidgets('write expands inline, saves manual text, shows written', (
    tester,
  ) async {
    String? writtenText;
    await _pumpRow(
      tester,
      onWrite: (issue, text) async {
        writtenText = text;
        return _unit(text, status: 'REVIEWED');
      },
    );

    await tester.tap(find.byKey(const Key('translation-issue-write-0')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('translation-issue-write-field')),
      findsOneWidget,
    );
    // Save stays disabled until text exists.
    final saveBefore = tester.widget<PtButton>(
      find.byKey(const Key('translation-issue-write-save')),
    );
    expect(saveBefore.onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Pedal de freno');
    await tester.pump();
    await tester.tap(find.byKey(const Key('translation-issue-write-save')));
    await tester.pumpAndSettle();

    expect(writtenText, 'Pedal de freno');
    expect(find.text('Written and approved'), findsOneWidget);
    expect(
      find.byKey(const Key('translation-issue-write-field')),
      findsNothing,
    );
    expect(find.byKey(const Key('translation-issue-generate-0')), findsNothing);
  });

  testWidgets('row actions are never primary', (tester) async {
    await _pumpRow(
      tester,
      onGenerate: (_) async => _unit('x'),
      onWrite: (_, text) async => _unit(text),
    );
    final buttons = tester
        .widgetList<PtButton>(find.byType(PtButton))
        .toList(growable: false);
    expect(buttons, isNotEmpty);
    expect(
      buttons.every((b) => b.variant != PtButtonVariant.primary),
      isTrue,
      reason: 'the dialog footer must keep the only primary button',
    );
  });

  testWidgets('golden: generated result at 390', (tester) async {
    await _pumpRow(
      tester,
      onGenerate: (_) async => _unit('[[es]] Pedal de freno'),
      onWrite: (_, text) async => _unit(text),
    );
    await tester.tap(find.byKey(const Key('translation-issue-generate-0')));
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/translation_issue_row_generated_390.png');
  });

  testWidgets('golden: write field open at 390', (tester) async {
    await _pumpRow(
      tester,
      onGenerate: (_) async => _unit('[[es]] Pedal de freno'),
      onWrite: (_, text) async => _unit(text),
    );
    await tester.tap(find.byKey(const Key('translation-issue-write-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pedal de freno');
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/translation_issue_row_writing_390.png');
  });
}
