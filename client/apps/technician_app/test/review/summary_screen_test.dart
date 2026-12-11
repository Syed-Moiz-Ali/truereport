/// Widget contract for the Torque summary gate (`TechnicianSummaryPage`, T5).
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
import 'package:technician_app/src/features/review/summary_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/clock.dart';
import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianJobSummary': 'Summary',
  'technicianQueueItems': '{done} of {total} items',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianBlockersToResolve': '{count, plural, =1{1 blocker to resolve} other{{count} blockers to resolve}}',
  'technicianWarningsTitle': 'Warnings',
  'technicianSummaryFix': 'Fix',
  'technicianSummaryFixOneItem': 'Fix item',
  'technicianSummaryFixItems': 'Fix {count} items',
  'technicianSummaryResolveConflict': 'Resolve conflict',
  'technicianSummaryAddSignature': 'Add signature',
  'technicianSummaryComplete': 'Complete job',
  'technicianSummaryReady': 'All {total} items assessed',
  'technicianSummarySafetyCap': 'Safety cap applied',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryConflictNote': 'Sync conflict on {count} item',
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
  'minor': 'Minor',
  'moderate': 'Moderate',
  'major': 'Major',
  'safetyCritical': 'Safety critical',
  'defectFound': 'Defect found',
  'attentionRecommended': 'Attention recommended',
  'noIssueObserved': 'No issue observed',
  'technicianCompleteBlocked': 'Resolve the remaining blockers first.',
  'commonActionFailed': 'Action failed. Try again.',
  'commonBack': 'Back',
  'offlineBanner': 'Offline. Work will be saved on this phone.',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianJobSummary': 'الملخص',
  'technicianQueueItems': '{done} من {total} عنصرًا',
  'technicianItemsAssessed': 'تم تقييم {done} من {total}',
  'technicianBlockersToResolve':
      '{count, plural, =1{عائق واحد للحل} other{{count} عوائق للحل}}',
  'technicianWarningsTitle': 'التنبيهات',
  'technicianSummaryFix': 'إصلاح',
  'technicianSummaryFixOneItem': 'إصلاح عنصر',
  'technicianSummaryFixItems': 'إصلاح {count} عناصر',
  'technicianSummaryResolveConflict': 'حل التعارض',
  'technicianSummaryAddSignature': 'إضافة التوقيع',
  'technicianSummaryComplete': 'إكمال الفحص',
  'technicianSummaryReady': 'تم تقييم {total} عنصرًا',
  'technicianSummarySafetyCap': 'تم تطبيق حد السلامة',
  'technicianSummaryNotGraded': 'غير مُقيّم',
  'technicianSummaryDraftScore': 'الدرجة الأولية',
  'technicianSummaryGrade': 'التقدير',
  'technicianSummaryJobReference': 'مرجع المهمة',
  'technicianSummaryVehicle': 'المركبة',
  'technicianSummaryPlate': 'اللوحة',
  'technicianSummaryItems': 'العناصر',
  'technicianSummaryConflictNote': 'تعارض مزامنة في {count} عنصر',
  'technicianSignOff': 'التوقيع والإنهاء',
  'technicianOpenBoard': 'فتح لوحة المهام',
  'technicianResults': 'النتائج',
  'technicianIssues': 'المشكلات',
  'technicianSectionComplete': 'مكتمل',
  'technicianSectionIncomplete': 'غير مكتمل',
  'technicianIssuePhotoCountOne': 'صورة واحدة',
  'technicianIssuePhotoCountMany': '{count} صور',
  'technicianSummaryEmpty': 'لا توجد نتائج بعد',
  'technicianEvidence': 'الأدلة',
  'dashboardViewAll': 'عرض الكل',
  'technicianPhoto': 'صورة',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
  'minor': 'طفيف',
  'moderate': 'معتدل',
  'major': 'رئيسي',
  'safetyCritical': 'حرج للسلامة',
  'defectFound': 'تم العثور على عيب',
  'attentionRecommended': 'يُنصح بالانتباه',
  'noIssueObserved': 'لا توجد مشكلة ملحوظة',
  'commonBack': 'رجوع',
  'offlineBanner': 'غير متصل. سيتم حفظ العمل على هذا الهاتف.',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

const List<ReferenceRecord> _resultRecords = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
    labelKey: 'noIssueObserved',
    tone: 'neutral',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'NO_ISSUE_OBSERVED',
    labelKey: 'noIssueObserved',
    tone: 'neutral',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'FAIL',
    labelKey: 'defectFound',
    tone: 'neutral',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(
    code: 'DEFECT_FOUND',
    labelKey: 'defectFound',
    tone: 'neutral',
    selectable: true,
    order: 4,
  ),
  ReferenceRecord(
    code: 'ADVISORY',
    labelKey: 'attentionRecommended',
    tone: 'neutral',
    selectable: true,
    order: 5,
  ),
  ReferenceRecord(
    code: 'ATTENTION_RECOMMENDED',
    labelKey: 'attentionRecommended',
    tone: 'neutral',
    selectable: true,
    order: 6,
  ),
];

Summary _summary({
  List<Blocker> blockers = const [],
  List<Blocker> warnings = const [],
  int? score = 85,
  String? grade = 'B',
  bool cap = false,
  int done = 28,
  int total = 30,
  String status = 'IN_PROGRESS',
}) => Summary(
  jobId: 'job-1001',
  status: status,
  itemsAssessed: done,
  itemsTotal: total,
  score: score,
  gradeCode: grade,
  safetyCapApplied: cap,
  safetyCapReason: cap ? 'Safety cap applied due to brake wear.' : null,
  blockers: blockers,
  warnings: warnings,
);

Review _review({
  List<Blocker> blockers = const [],
  List<Blocker> warnings = const [],
}) => Review(
  jobId: 'job-1001',
  status: 'IN_PROGRESS',
  blockers: blockers,
  warnings: warnings,
  findings: const [],
);

SyncConflictRecord _conflict({String id = 'conflict-1'}) => SyncConflictRecord(
  id: id,
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 3,
  serverRevision: 4,
  serverPayloadJson: '{"result":"NO_ISSUE"}',
  clientPayloadJson: '{"result":"DEFECT_FOUND"}',
  state: 'OPEN',
  createdAt: DateTime.utc(2026, 3, 12),
);

class _FakeSummaryApi implements TechnicianApi {
  _FakeSummaryApi({
    Summary? freshSummary,
    CompleteResult? completeResult,
    this.completeGate,
    this.completeError,
  }) : _freshSummary = freshSummary ?? _summary(done: 30),
       _completeResult =
           completeResult ??
           const CompleteResult(
             jobId: 'job-1001',
             status: 'COMPLETED',
             completedAt: '2026-03-12T10:00:00Z',
             score: 85,
             gradeCode: 'B',
             safetyCapApplied: false,
             blockers: [],
           );

  final Summary _freshSummary;
  final CompleteResult _completeResult;
  final Completer<CompleteResult>? completeGate;
  final Object? completeError;

  int completeCalls = 0;
  CompleteRequest? lastRequest;
  String? lastIdempotencyKey;

  @override
  Future<Summary> summary(String jobId) async => _freshSummary;

  @override
  Future<CompleteResult> completeJob(
    String jobId,
    CompleteRequest request, {
    String? idempotencyKey,
  }) async {
    completeCalls++;
    lastRequest = request;
    lastIdempotencyKey = idempotencyKey;
    if (completeGate != null) {
      return completeGate!.future;
    }
    if (completeError != null) {
      throw completeError!;
    }
    return _completeResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

ProviderScope _scope({
  required Widget child,
  required Summary summary,
  Review? review,
  List<SyncConflictRecord> conflicts = const [],
  String jobStatus = 'IN_PROGRESS',
  bool online = true,
  TechnicianApi? api,
  Checklist? checklist,
}) {
  return ProviderScope(
    overrides: [
      technicianSummaryProvider('job-1001')
          .overrideWith((ref) async => summary),
      technicianReviewProvider('job-1001')
          .overrideWith((ref) async => review ?? _review()),
      technicianConflictsProvider('job-1001')
          .overrideWith((ref) async => conflicts),
      technicianJobSummaryProvider('job-1001')
          .overrideWith((ref) async => fixtures.jobSummary(status: jobStatus)),
      technicianChecklistProvider('job-1001').overrideWith(
        (ref) async => checklist ?? fixtures.checklist(completed: 28),
      ),
      enumsProvider('result').overrideWith((ref) async => _resultRecords),
      statusesProvider('job').overrideWith((ref) async => const []),
      connectivityProvider.overrideWith((ref) => Stream.value(online)),
      if (api != null) technicianApiProvider.overrideWith((ref) => api),
    ],
    child: child,
  );
}

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: locale,
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: child,
  );
}

GoRouter _router({required List<String> pushed}) {
  return GoRouter(
    initialLocation: '/jobs/job-1001/summary',
    routes: [
      GoRoute(
        path: '/jobs/:id/summary',
        builder: (context, state) =>
            TechnicianSummaryPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/items/:itemCode',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Item route'));
        },
      ),
      GoRoute(
        path: '/jobs/:id/signature',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Signature route'));
        },
      ),
      GoRoute(
        path: '/jobs/:id/completed',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Completed route'));
        },
      ),
      GoRoute(
        path: '/jobs',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Jobs route'));
        },
      ),
      GoRoute(
        path: '/sync',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Sync route'));
        },
      ),
      GoRoute(
        path: '/sync/conflicts/:conflictId',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Conflict detail route'));
        },
      ),
    ],
  );
}

Checklist _checklistWithAssessments(Map<String, Assessment> assessments) =>
    fixtures.checklist(completed: 28, assessments: assessments);

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));
  tearDown(() => setRemoteEnglish(_enBundle));

  testWidgets('blocker reason disables sign-off and deep-links first item', (
    tester,
  ) async {
    final pushed = <String>[];
    final api = _FakeSummaryApi();
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          blockers: [
            fixtures.blocker(
              code: 'SIGNATURE_MISSING',
              messageEn: 'Capture customer signature',
            ),
            fixtures.blocker(
              code: 'EVIDENCE_MISSING',
              itemCode: 'brake_pads_front',
              messageEn: 'Add photo for front brake pads',
            ),
          ],
        ),
        review: _review(
          blockers: [
            fixtures.blocker(
              code: 'SIGNATURE_MISSING',
              messageEn: 'Duplicate signature copy',
            ),
            fixtures.blocker(
              code: 'SYNC_CONFLICT',
              messageEn: 'Resolve pending sync conflict',
            ),
            fixtures.blocker(
              code: 'EVIDENCE_MISSING',
              itemCode: 'tyre_tread_front',
              messageEn: 'Assess front tyre tread',
            ),
          ],
        ),
        api: api,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Merged + deduped blockers: the first inspect blocker is the
    // served reason; Sign off stays disabled while it stands.
    expect(find.text('Sign off'), findsOneWidget);
    expect(find.text('Add photo for front brake pads'), findsOneWidget);
    expect(find.text('Fix'), findsNothing);
    expect(find.textContaining('Fix item'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('summary-primary')));
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();
    expect(api.completeCalls, 0);
    expect(pushed, isEmpty);

    await tester.tap(find.byKey(const Key('summary-blocker-reason')));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-1001/items/brake_pads_front');
  });

  testWidgets('no raw item codes rendered even for unknown itemCode', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          blockers: [
            fixtures.blocker(
              code: 'EVIDENCE_MISSING',
              itemCode: 'brake_pads_front',
              messageEn: 'Add photo for front brake pads',
            ),
            fixtures.blocker(
              code: 'ANSWER_MISSING',
              itemCode: 'tyre_fl',
              messageEn: 'Assess front-left tyre',
            ),
          ],
          warnings: [
            fixtures.blocker(
              code: 'LOW_TREAD',
              itemCode: 'BRK-01',
              messageEn: 'Brake pad wear warning',
            ),
          ],
        ),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Brake pad wear warning'), findsOneWidget);
    expect(find.text('tyre_fl'), findsNothing);
    expect(find.text('BRK-01'), findsNothing);
    expect(find.textContaining('SIGNATURE_MISSING'), findsNothing);
    expect(find.textContaining('EVIDENCE_MISSING'), findsNothing);

    final rawCodePattern = RegExp(
      r'^[a-z0-9]+_[a-z0-9_]+$|^[A-Z]{2,5}-\d{1,3}$',
    );
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      final data = widget.data ?? '';
      expect(
        rawCodePattern.hasMatch(data),
        isFalse,
        reason: 'Found raw code: $data',
      );
    }
  });

  testWidgets(
    'signature-only blocker shows its reason and routes to signature',
    (tester) async {
      final pushed = <String>[];
      await tester.pumpWidget(
        _scope(
          summary: _summary(
            done: 30,
            blockers: [
              fixtures.blocker(
                code: 'SIGNATURE_MISSING',
                messageEn: 'Capture customer signature',
              ),
            ],
          ),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _router(pushed: pushed),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sign off'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('summary-blocker-reason')),
      );
      await tester.tap(find.byKey(const Key('summary-blocker-reason')));
      await tester.pumpAndSettle();
      expect(pushed.last, '/jobs/job-1001/signature');
    },
  );

  testWidgets('conflict reason opens conflict detail by id', (tester) async {
    final pushed = <String>[];
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          done: 29,
          blockers: [
            fixtures.blocker(
              code: 'SYNC_CONFLICT',
              messageEn: 'Sync conflict on item',
            ),
          ],
        ),
        conflicts: [_conflict(id: 'conflict-42')],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign off'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('summary-blocker-reason')));
    await tester.tap(find.byKey(const Key('summary-blocker-reason')));
    await tester.pumpAndSettle();
    expect(pushed, ['/sync/conflicts/conflict-42']);
  });

  testWidgets('sync blocker without conflict records falls back to /sync', (
    tester,
  ) async {
    final pushed = <String>[];
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          done: 29,
          blockers: [
            fixtures.blocker(
              code: 'SYNC_CONFLICT',
              messageEn: 'Resolve pending sync conflict',
            ),
          ],
        ),
        conflicts: const [],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('summary-blocker-reason')));
    await tester.tap(find.byKey(const Key('summary-blocker-reason')));
    await tester.pumpAndSettle();
    expect(pushed, ['/sync']);
  });

  testWidgets('ready state signs off with fresh revision, guard, completes', (
    tester,
  ) async {
    final gate = Completer<CompleteResult>();
    final api = _FakeSummaryApi(completeGate: gate);
    final pushed = <String>[];
    final beforeMount = wallEpochMs();

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30),
        api: api,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('30 of 30 assessed'), findsOneWidget);
    expect(find.text('Sign off'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 20));
    final tapTime = wallEpochMs();

    await tester.ensureVisible(find.byKey(const Key('summary-primary')));
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pump();

    expect(api.completeCalls, 1);
    expect(api.lastIdempotencyKey, isNotNull);
    expect(api.lastRequest!.clientRevision, greaterThanOrEqualTo(tapTime));
    expect(api.lastRequest!.clientRevision, greaterThan(beforeMount));

    gate.complete(
      const CompleteResult(
        jobId: 'job-1001',
        status: 'COMPLETED',
        completedAt: '2026-03-12T10:00:00Z',
        score: 85,
        gradeCode: 'B',
        safetyCapApplied: false,
        blockers: [],
      ),
    );
    await tester.pumpAndSettle();
    expect(pushed, ['/jobs/job-1001/completed']);
  });

  testWidgets('server complete-blocked surfaces error note and keeps score', (
    tester,
  ) async {
    final api = _FakeSummaryApi(
      freshSummary: _summary(
        done: 30,
        blockers: [
          fixtures.blocker(
            code: 'EVIDENCE_MISSING',
            itemCode: 'brake_pads_front',
            messageEn: 'Add photo for front brake pads',
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, score: 85, grade: 'B'),
        api: api,
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('summary-primary')));
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-error-note')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('summary-score-hero')),
        matching: find.text('85'),
      ),
      findsOneWidget,
    );
    expect(find.text('Add photo for front brake pads'), findsOneWidget);
  });

  testWidgets('generic completion failure surfaces error note', (tester) async {
    final api = _FakeSummaryApi(completeError: Exception('timeout'));

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, score: 88, grade: 'A'),
        api: api,
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('summary-primary')));
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-error-note')), findsOneWidget);
    expect(find.text('Action failed. Try again.'), findsOneWidget);
  });

  testWidgets('warnings render quietly without a fix action', (tester) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          done: 30,
          warnings: [
            fixtures.blocker(
              code: 'LOW_TREAD',
              itemCode: 'tyre_tread_rear',
              messageEn: 'Rear tyre tread near service limit',
            ),
          ],
        ),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Warnings · 1'), findsOneWidget);
    expect(find.text('Rear tyre tread near service limit'), findsOneWidget);
    expect(find.text('Rear tyre tread depth'), findsOneWidget);
    expect(find.text('Fix'), findsNothing);
    expect(find.text('Sign off'), findsOneWidget);
  });

  testWidgets('server score, safety cap, null grade, offline, and read-only', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          score: 72,
          grade: null,
          cap: true,
          blockers: [
            fixtures.blocker(
              code: 'SIGNATURE_MISSING',
              messageEn: 'Capture customer signature',
            ),
          ],
        ),
        jobStatus: 'SUBMITTED',
        online: false,
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('summary-score-hero')),
        matching: find.text('72'),
      ),
      findsOneWidget,
    );
    expect(find.text('Not graded'), findsWidgets);
    expect(find.byKey(const Key('summary-safety-cap')), findsOneWidget);
    expect(find.byKey(const Key('summary-offline-banner')), findsOneWidget);
    expect(find.text('Sign off'), findsOneWidget);
    expect(find.text('Complete job'), findsNothing);
  });

  testWidgets('loading skeleton and error retry', (tester) async {
    final gate = Completer<Summary>();
    var fail = true;

    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          technicianSummaryProvider('job-1001').overrideWith((ref) {
            if (!fail) {
              return Future.value(_summary(done: 30));
            }
            return gate.future;
          }),
          technicianReviewProvider('job-1001')
              .overrideWith((ref) async => _review()),
          technicianConflictsProvider('job-1001')
              .overrideWith((ref) async => const []),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => fixtures.jobSummary()),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) async => fixtures.checklist(completed: 30)),
          enumsProvider('result').overrideWith((ref) async => _resultRecords),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pump();
    expect(find.byType(TorqueSkeleton), findsWidgets);

    gate.completeError(Exception('boom'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(TorqueError), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-score-hero')), findsOneWidget);
  });

  testWidgets('RTL, 200% text scale, and 1024 maxWidth 1120 layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    setRemoteEnglish(_arBundle);

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, cap: true),
        child: _host(
          const TechnicianSummaryPage(jobId: 'job-1001'),
          locale: const Locale('ar'),
          textScale: 2.0,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final heroWidth = tester
        .getSize(find.byKey(const Key('summary-score-hero')))
        .width;
    expect(heroWidth, lessThanOrEqualTo(1120));
    final primaryWidth = tester
        .getSize(find.byKey(const Key('summary-primary')))
        .width;
    expect(primaryWidth, lessThanOrEqualTo(360));
  });

  testWidgets('sections show served counts and chips, expand to items', (
    tester,
  ) async {
    final pushed = <String>[];
    final assessments = <String, Assessment>{
      for (final code in [
        'ac_cooling',
        'ac_blower_speeds',
        'ac_cabin_filter',
        'ac_compressor_belt',
        'ac_vent_temperature',
      ])
        code: fixtures.assessment(itemCode: code, resultCode: 'PASS'),
      'brake_pads_front': fixtures.assessment(
        itemCode: 'brake_pads_front',
        resultCode: 'PASS',
      ),
      'brake_pads_rear': fixtures.assessment(
        itemCode: 'brake_pads_rear',
        resultCode: 'PASS',
      ),
    };
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 7),
        checklist: _checklistWithAssessments(assessments),
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Results'), findsOneWidget);
    expect(find.text('5/5'), findsOneWidget);
    expect(find.text('2/5'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('Incomplete'), findsWidgets);

    // Collapsed: item rows are not rendered yet.
    expect(find.text('Front brake pads'), findsNothing);

    await tester.ensureVisible(find.text('Brakes'));
    await tester.tap(find.text('Brakes'));
    await tester.pumpAndSettle();
    expect(find.text('Front brake pads'), findsOneWidget);
    expect(find.text('No issue observed'), findsWidgets);

    await tester.tap(find.text('Front brake pads'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-1001/items/brake_pads_front');
  });

  testWidgets('issues order safety, severity, photo counts, tap routes', (
    tester,
  ) async {
    final pushed = <String>[];
    final assessments = <String, Assessment>{
      'ac_cooling': fixtures.assessment(
        itemCode: 'ac_cooling',
        resultCode: 'ATTENTION_RECOMMENDED',
        severityCode: 'MODERATE',
      ),
      'tyre_tread_front': fixtures.assessment(
        itemCode: 'tyre_tread_front',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MINOR',
        evidence: [
          fixtures.evidence(id: 'ev-t1', itemCode: 'tyre_tread_front'),
          fixtures.evidence(id: 'ev-t2', itemCode: 'tyre_tread_front'),
        ],
      ),
      'brake_pads_front': fixtures.assessment(
        itemCode: 'brake_pads_front',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'SAFETY_CRITICAL',
        evidence: [
          fixtures.evidence(id: 'ev-b1', itemCode: 'brake_pads_front'),
        ],
      ),
    };
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30),
        checklist: _checklistWithAssessments(assessments),
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Issues'), findsOneWidget);
    expect(find.text('Safety critical'), findsOneWidget);
    expect(find.text('Minor'), findsOneWidget);
    expect(find.text('Moderate'), findsOneWidget);
    expect(find.text('1 photo'), findsOneWidget);
    expect(find.text('2 photos'), findsOneWidget);

    final brakeY = tester.getTopLeft(find.text('Front brake pads')).dy;
    final tyreY = tester.getTopLeft(find.text('Front tyre tread depth')).dy;
    final acY = tester.getTopLeft(find.text('AC cooling performance')).dy;
    expect(brakeY, lessThan(tyreY));
    expect(tyreY, lessThan(acY));

    await tester.ensureVisible(find.text('Front brake pads'));
    await tester.tap(find.text('Front brake pads'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-1001/items/brake_pads_front');
  });

  testWidgets('evidence section hidden at zero, lists when present', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-evidence-section')), findsNothing);
    expect(find.text('View all'), findsNothing);

    final assessments = <String, Assessment>{
      'brake_pads_front': fixtures.assessment(
        itemCode: 'brake_pads_front',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MAJOR',
        evidence: [
          fixtures.evidence(id: 'ev-b1', itemCode: 'brake_pads_front'),
          fixtures.evidence(id: 'ev-b2', itemCode: 'brake_pads_front'),
        ],
      ),
    };
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          technicianSummaryProvider('job-1001')
              .overrideWith((ref) async => _summary(done: 30)),
          technicianReviewProvider('job-1001')
              .overrideWith((ref) async => _review()),
          technicianConflictsProvider('job-1001')
              .overrideWith((ref) async => const []),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => fixtures.jobSummary()),
          technicianChecklistProvider(
            'job-1001',
          ).overrideWith((ref) async => _checklistWithAssessments(assessments)),
          enumsProvider('result').overrideWith((ref) async => _resultRecords),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-evidence-section')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('summary-evidence-view-all')),
    );
    await tester.tap(find.byKey(const Key('summary-evidence-view-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-evidence-list')), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('summary-evidence-row-ev-b1')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('summary-evidence-row-ev-b1')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('evidence-viewer-close')), findsOneWidget);
  });

  testWidgets('null score renders Not graded chip and no number in hero', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 0, score: null, grade: null),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    final hero = find.byKey(const Key('summary-score-hero'));
    expect(find.descendant(of: hero, matching: find.text('—')), findsNothing);
    expect(
      find.descendant(of: hero, matching: find.text('Not graded')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('score-grade-not-graded')), findsOneWidget);
  });

  testWidgets('read-only reason and issue rows are inert', (tester) async {
    final pushed = <String>[];
    final assessments = <String, Assessment>{
      'brake_pads_front': fixtures.assessment(
        itemCode: 'brake_pads_front',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MAJOR',
      ),
    };
    await tester.pumpWidget(
      _scope(
        summary: _summary(
          blockers: [
            fixtures.blocker(
              code: 'EVIDENCE_MISSING',
              itemCode: 'brake_pads_front',
              messageEn: 'Add photo for front brake pads',
            ),
          ],
        ),
        checklist: _checklistWithAssessments(assessments),
        jobStatus: 'SUBMITTED',
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('summary-blocker-reason')));
    await tester.tap(find.byKey(const Key('summary-blocker-reason')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Front brake pads'));
    await tester.tap(find.text('Front brake pads'));
    await tester.pumpAndSettle();
    expect(pushed, isEmpty);
  });

  testWidgets('pending checklist omits item labels without raw code', (
    tester,
  ) async {
    final pendingChecklist = Completer<Checklist>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianSummaryProvider('job-1001').overrideWith(
            (ref) async => _summary(
              blockers: [
                fixtures.blocker(
                  code: 'EVIDENCE_MISSING',
                  itemCode: 'brake_pads_front',
                  messageEn: 'Add photo for front brake pads',
                ),
              ],
            ),
          ),
          technicianReviewProvider('job-1001')
              .overrideWith((ref) async => _review()),
          technicianConflictsProvider('job-1001')
              .overrideWith((ref) async => const []),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => fixtures.jobSummary()),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) => pendingChecklist.future),
          enumsProvider('result').overrideWith((ref) async => _resultRecords),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add photo for front brake pads'), findsOneWidget);
    expect(find.text('brake_pads_front'), findsNothing);
    expect(find.text('Front brake pads'), findsNothing);
  });

  // QA pin: read-only with no served blocker still explains the
  // disabled primary with the served status label (inert).
  testWidgets('read-only without blockers shows served status reason', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, status: 'PENDING_REVIEW'),
        jobStatus: 'SUBMITTED',
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pending Review'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('summary-blocker-reason')));
    await tester.tap(find.byKey(const Key('summary-blocker-reason')));
    await tester.pumpAndSettle();
    expect(find.text('Sign off'), findsOneWidget);
  });

  testWidgets('empty checklist shows the no-results empty state', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 0, total: 0, score: null, grade: null),
        checklist: fixtures.checklist(itemCount: 0),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No results yet'), findsOneWidget);
    expect(find.text('Results'), findsNothing);
  });
}
