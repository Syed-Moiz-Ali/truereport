/// Widget contract for the Pit Lane completed handover screen.
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/review/completed_view.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianCompletedTitle': 'Inspection complete',
  'technicianCompletedBody': 'Sent for review.',
  'technicianBackToJobs': 'Back to jobs',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'statusPendingReview': 'Pending review',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'technicianCompletedErrorBody':
      'Could not load the handover receipt. Check your connection and retry.',
  'retryAction': 'Retry',
};

const _statuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PENDING_REVIEW',
    labelKey: 'statusPendingReview',
    tone: 'info',
    selectable: true,
    order: 1,
  ),
];

Summary _summary({
  int? score = 92,
  String? grade = 'A',
  int done = 30,
  int total = 30,
}) => Summary(
  jobId: 'job-1001',
  status: 'PENDING_REVIEW',
  itemsAssessed: done,
  itemsTotal: total,
  score: score,
  gradeCode: grade,
  safetyCapApplied: false,
  safetyCapReason: null,
  blockers: const [],
  warnings: const [],
);

Widget _mount({
  required Future<JobSummary> Function() jobLoader,
  required Future<Summary> Function() summaryLoader,
  List<ReferenceRecord> statuses = _statuses,
  List<String>? navigated,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) {
  final router = GoRouter(
    initialLocation: '/jobs/job-1001/completed',
    routes: [
      GoRoute(
        path: '/jobs/:id/completed',
        builder: (context, state) =>
            TechnicianCompletedPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs',
        builder: (context, state) {
          navigated?.add('/jobs');
          return const Scaffold(body: Text('Jobs route'));
        },
      ),
    ],
  );

  return ProviderScope(
    retry: (retryCount, error) => null,
    overrides: [
      technicianJobSummaryProvider('job-1001')
          .overrideWith((ref) => jobLoader()),
      technicianSummaryProvider('job-1001')
          .overrideWith((ref) => summaryLoader()),
      statusesProvider('job').overrideWith((ref) async => statuses),
    ],
    child: MaterialApp.router(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
    ),
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('loading shows PitSkeleton and no success mark', (tester) async {
    final gate = Completer<JobSummary>();
    await tester.pumpWidget(
      _mount(
        jobLoader: () => gate.future,
        summaryLoader: () async => _summary(),
      ),
    );
    await tester.pump();

    expect(find.byType(PitSkeleton), findsWidgets);
    expect(find.byKey(const Key('completed-success-mark')), findsNothing);
  });

  testWidgets('error shows PitError, Retry, Back to jobs, and no success mark', (
    tester,
  ) async {
    var fail = true;
    final navigated = <String>[];

    await tester.pumpWidget(
      _mount(
        jobLoader: () async {
          if (fail) throw Exception('offline');
          return fixtures.jobSummary(status: 'PENDING_REVIEW');
        },
        summaryLoader: () async => _summary(),
        navigated: navigated,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PitError), findsOneWidget);
    expect(find.byKey(const Key('completed-success-mark')), findsNothing);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('completed-success-mark')), findsOneWidget);
    final backBtn = find.byKey(const Key('completed-back-to-jobs'));
    await tester.ensureVisible(backBtn);
    await tester.tap(backBtn);
    await tester.pumpAndSettle();
    expect(navigated, ['/jobs']);
  });

  testWidgets('data renders receipt, server score/grade, and server status', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: 'PENDING_REVIEW'),
        summaryLoader: () async => _summary(score: 92, grade: 'A'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('completed-success-mark')), findsOneWidget);
    expect(find.text('Inspection complete'), findsOneWidget);
    expect(find.text('Sent for review.'), findsOneWidget);
    expect(find.byKey(const Key('completed-status-pill')), findsOneWidget);

    final receipt = find.byKey(const Key('completed-receipt'));
    expect(receipt, findsOneWidget);
    expect(
      find.descendant(of: receipt, matching: find.text('92')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: receipt, matching: find.text('A')),
      findsOneWidget,
    );
  });

  testWidgets('null score/grade and missing status hide pill without inventing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: 'UNKNOWN_STATUS'),
        summaryLoader: () async => _summary(score: null, grade: null),
        statuses: const [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('completed-status-pill')), findsNothing);
    expect(find.textContaining('PENDING_REVIEW'), findsNothing);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Not graded'), findsOneWidget);
  });

  testWidgets('RTL, 200% text scale, and 1440 maxWidth 520 layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: 'PENDING_REVIEW'),
        summaryLoader: () async => _summary(),
        locale: const Locale('ar'),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final receiptWidth =
        tester.getSize(find.byKey(const Key('completed-receipt'))).width;
    expect(receiptWidth, lessThanOrEqualTo(CompletedView.maxWidth));
  });
}
