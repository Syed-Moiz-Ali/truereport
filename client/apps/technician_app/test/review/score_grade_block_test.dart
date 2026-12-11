/// T5/D4: one shared ScoreGradeBlock — the same served fixture must
/// render identical score+grade on the summary and the completed
/// screens, and a null grade renders "Not graded" with no number.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/review/score_grade_block.dart';
import 'package:technician_app/src/features/review/summary_page.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianSummarySafetyCap': 'Safety cap applied',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianQueueItems': '{done} of {total} items',
  'technicianSignOff': 'Sign off',
  'technicianOpenBoard': 'Open board',
  'technicianResults': 'Results',
  'technicianIssues': 'Issues',
  'technicianSectionComplete': 'Complete',
  'technicianSectionIncomplete': 'Incomplete',
  'technicianIssuePhotoCountOne': '1 photo',
  'technicianIssuePhotoCountMany': '{count} photos',
  'technicianSummaryEmpty': 'No results yet',
  'technicianEvidence': 'Evidence',
  'dashboardViewAll': 'View all',
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianWarningsTitle': 'Warnings',
  'minor': 'Minor',
  'moderate': 'Moderate',
  'major': 'Major',
  'safetyCritical': 'Safety critical',
  'defectFound': 'Defect found',
  'attentionRecommended': 'Attention recommended',
  'noIssueObserved': 'No issue observed',
  'technicianSummaryConflictNote': 'Sync conflict on {count} item',
  'technicianCompleteBlocked': 'Resolve the remaining blockers first.',
  'commonActionFailed': 'Action failed. Try again.',
  'offlineBanner': 'Offline. Work will be saved on this phone.',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
  'technicianJobComplete': 'Job complete',
  'technicianBackToBay': 'Back to bay',
  'technicianJobViewSummary': 'View summary',
  'technicianStatusUnavailable': 'Status unavailable',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSignature': 'Signature',
  'technicianSignatureCaptured': 'Signature captured',
  'technicianCompletedErrorBody': 'Could not load.',
  'statusPendingReview': 'Pending review',
};

Widget _app(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('en'),
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Scaffold(body: child),
  );
}

Future<void> _pumpBlock(
  WidgetTester tester, {
  required int? score,
  required String? gradeCode,
}) async {
  await tester.pumpWidget(
    _app(
      ScoreGradeBlock(
        score: score,
        gradeCode: gradeCode,
        label: 'Grade',
        notGradedLabel: 'Not graded',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Summary _fixtureSummary() => const Summary(
  jobId: 'job-1001',
  status: 'IN_PROGRESS',
  itemsAssessed: 30,
  itemsTotal: 30,
  score: 84,
  gradeCode: 'B',
  safetyCapApplied: false,
  safetyCapReason: null,
  blockers: [],
  warnings: [],
);

Set<String> _blockTexts(WidgetTester tester, Key key) {
  return tester
      .widgetList<Text>(
        find.descendant(of: find.byKey(key), matching: find.byType(Text)),
      )
      .map((w) => w.data ?? '')
      .toSet();
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('served score and grade render verbatim, tabular', (
    tester,
  ) async {
    await _pumpBlock(tester, score: 84, gradeCode: 'B');

    expect(find.text('84'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Not graded'), findsNothing);

    final scoreStyle = tester.widget<Text>(find.text('84')).style;
    expect(
      scoreStyle!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('null score and grade render Not graded chip, no number', (
    tester,
  ) async {
    await _pumpBlock(tester, score: null, gradeCode: null);

    expect(find.byKey(const Key('score-grade-not-graded')), findsOneWidget);
    expect(find.text('Not graded'), findsOneWidget);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('score without grade shows number plus Not graded chip', (
    tester,
  ) async {
    await _pumpBlock(tester, score: 72, gradeCode: '  ');

    expect(find.text('72'), findsOneWidget);
    expect(find.text('Not graded'), findsOneWidget);
  });

  testWidgets('grade without score shows grade, no Not graded', (tester) async {
    await _pumpBlock(tester, score: null, gradeCode: 'A');

    expect(find.text('A'), findsOneWidget);
    expect(find.text('Not graded'), findsNothing);
  });

  // D4 equivalence: same served fixture, identical rendered
  // score+grade on summary and completed (legacy defect: summary
  // hero prefixed "Grade B", completed receipt showed bare "B").
  testWidgets('D4: identical score+grade on summary and completed', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianSummaryProvider('job-1001')
              .overrideWith((ref) async => _fixtureSummary()),
          technicianReviewProvider('job-1001').overrideWith(
            (ref) async => const Review(
              jobId: 'job-1001',
              status: 'IN_PROGRESS',
              blockers: [],
              warnings: [],
              findings: [],
            ),
          ),
          technicianConflictsProvider('job-1001')
              .overrideWith((ref) async => const []),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => fixtures.jobSummary()),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) async => fixtures.checklist(completed: 30)),
          enumsProvider('result')
              .overrideWith((ref) async => const <ReferenceRecord>[]),
          statusesProvider('job').overrideWith((ref) async => const []),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: _app(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();
    final summaryTexts = _blockTexts(tester, const Key('summary-score-hero'));

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          technicianSummaryProvider('job-1001')
              .overrideWith((ref) async => _fixtureSummary()),
          technicianJobSummaryProvider('job-1001').overrideWith(
            (ref) async => fixtures.jobSummary(status: 'PENDING_REVIEW'),
          ),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) async => fixtures.checklist(completed: 30)),
          statusesProvider('job').overrideWith(
            (ref) async => const [
              ReferenceRecord(
                code: 'PENDING_REVIEW',
                labelKey: 'statusPendingReview',
                tone: 'info',
                selectable: true,
                order: 1,
              ),
            ],
          ),
        ],
        child: _app(const TechnicianCompletedPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();
    final completedTexts = _blockTexts(
      tester,
      const Key('completed-score-block'),
    );

    expect(summaryTexts, containsAll(<String>['84', 'B', 'Grade']));
    expect(completedTexts, summaryTexts);
  });
}
