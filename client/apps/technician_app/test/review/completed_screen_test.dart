/// Widget contract for the Torque completed handover screen (T5).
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
import 'package:technician_app/src/features/review/completed_recap.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianCompletedTitle': 'Inspection complete',
  'technicianCompletedBody': 'Sent for review.',
  'technicianJobComplete': 'Job complete',
  'technicianBackToJobs': 'Back to jobs',
  'technicianBackToBay': 'Back to bay',
  'technicianJobViewSummary': 'View summary',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianStatusUnavailable': 'Status unavailable',
  'technicianIssues': 'Issues',
  'technicianSignature': 'Signature',
  'technicianSignatureCaptured': 'Signature captured',
  'statusPendingReview': 'Pending review',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'technicianCompletedErrorBody':
      'Could not load the handover receipt. Check your connection and retry.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianCompletedTitle': 'اكتمل الفحص',
  'technicianCompletedBody': 'أُرسل للمراجعة.',
  'technicianJobComplete': 'اكتمل العمل',
  'technicianBackToJobs': 'العودة إلى المهام',
  'technicianBackToBay': 'العودة إلى الورشة',
  'technicianJobViewSummary': 'عرض الملخص',
  'technicianSummaryJobReference': 'مرجع المهمة',
  'technicianSummaryVehicle': 'المركبة',
  'technicianSummaryPlate': 'اللوحة',
  'technicianSummaryItems': 'العناصر',
  'technicianSummaryDraftScore': 'الدرجة الأولية',
  'technicianSummaryGrade': 'التقدير',
  'technicianSummaryNotGraded': 'غير مُقيّم',
  'technicianItemsAssessed': 'تم تقييم {done} من {total}',
  'technicianStatusUnavailable': 'الحالة غير متاحة',
  'technicianIssues': 'المشكلات',
  'technicianSignature': 'التوقيع',
  'technicianSignatureCaptured': 'تم التقاط التوقيع',
  'statusPendingReview': 'بانتظار المراجعة',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'technicianCompletedErrorBody':
      'تعذر تحميل إيصال التسليم. تحقق من الاتصال وأعد المحاولة.',
  'retryAction': 'إعادة المحاولة',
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
  String status = 'PENDING_REVIEW',
  List<Blocker> blockers = const [],
}) => Summary(
  jobId: 'job-1001',
  status: status,
  itemsAssessed: done,
  itemsTotal: total,
  score: score,
  gradeCode: grade,
  safetyCapApplied: false,
  safetyCapReason: null,
  blockers: blockers,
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
      GoRoute(
        path: '/jobs/:id/summary',
        builder: (context, state) {
          navigated?.add(state.uri.toString());
          return const Scaffold(body: Text('Summary route'));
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
      technicianChecklistProvider('job-1001')
          .overrideWith((ref) async => fixtures.checklist(completed: 30)),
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
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));
  tearDown(() => setRemoteEnglish(_enBundle));

  testWidgets('loading shows TorqueSkeleton and no success mark', (
    tester,
  ) async {
    final gate = Completer<JobSummary>();
    await tester.pumpWidget(
      _mount(
        jobLoader: () => gate.future,
        summaryLoader: () async => _summary(),
      ),
    );
    await tester.pump();

    expect(find.byType(TorqueSkeleton), findsWidgets);
    expect(find.byKey(const Key('completed-success-mark')), findsNothing);
  });

  testWidgets('error shows TorqueError, Retry, Back to bay, no success mark', (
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

    expect(find.byType(TorqueError), findsOneWidget);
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

  testWidgets('data renders served score/grade, status, signature line', (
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
    expect(find.text('Job complete'), findsOneWidget);
    expect(find.text('TR-2026-0412'), findsOneWidget);
    expect(find.byKey(const Key('completed-status-pill')), findsOneWidget);
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('30 of 30 assessed'), findsOneWidget);
    expect(find.text('Signature captured'), findsOneWidget);

    final block = find.byKey(const Key('completed-score-block'));
    expect(
      find.descendant(of: block, matching: find.text('92')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: block, matching: find.text('A')),
      findsOneWidget,
    );

    final receipt = find.byKey(const Key('completed-receipt'));
    expect(receipt, findsOneWidget);
    expect(
      find.descendant(of: receipt, matching: find.text('Issues')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: receipt, matching: find.text('0')),
      findsOneWidget,
    );
  });

  // T5/D5 proof: an empty served status renders the neutral
  // "Status unavailable" chip — never an invented PENDING_REVIEW.
  testWidgets('empty status shows Status unavailable, invents nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: ''),
        summaryLoader: () async =>
            _summary(score: null, grade: null, status: ''),
        statuses: const [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('completed-status-pill')), findsOneWidget);
    expect(find.text('Status unavailable'), findsOneWidget);
    expect(find.textContaining('PENDING_REVIEW'), findsNothing);
    expect(find.text('Pending review'), findsNothing);

    final block = find.byKey(const Key('completed-score-block'));
    expect(find.descendant(of: block, matching: find.text('—')), findsNothing);
    expect(
      find.descendant(of: block, matching: find.text('Not graded')),
      findsOneWidget,
    );
  });

  testWidgets('signature blocker hides the captured-signature line', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: 'PENDING_REVIEW'),
        summaryLoader: () async =>
            _summary(blockers: [fixtures.blocker(code: 'SIGNATURE_MISSING')]),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Signature captured'), findsNothing);
  });

  testWidgets('View summary secondary navigates to the summary', (
    tester,
  ) async {
    final navigated = <String>[];
    await tester.pumpWidget(
      _mount(
        jobLoader: () async => fixtures.jobSummary(status: 'PENDING_REVIEW'),
        summaryLoader: () async => _summary(),
        navigated: navigated,
      ),
    );
    await tester.pumpAndSettle();

    final viewBtn = find.byKey(const Key('completed-view-summary'));
    await tester.ensureVisible(viewBtn);
    await tester.tap(viewBtn);
    await tester.pumpAndSettle();
    expect(navigated, contains('/jobs/job-1001/summary'));
  });

  testWidgets('RTL, 200% text scale, and 1024 maxWidth 640 layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    setRemoteEnglish(_arBundle);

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
    final receiptWidth = tester
        .getSize(find.byKey(const Key('completed-receipt')))
        .width;
    expect(receiptWidth, lessThanOrEqualTo(CompletedRecap.maxWidth));
  });
}
