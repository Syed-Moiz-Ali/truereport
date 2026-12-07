/// Widget contract for the Pit Lane summary gate (`TechnicianSummaryPage`).
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/review/signoff_screen.dart';
import 'package:technician_app/src/features/review/summary_view.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianJobSummary': 'Summary',
  'technicianQueueItems': '{done} of {total} items',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianBlockersToResolve':
      '{count, plural, =1{1 blocker to resolve} other{{count} blockers to resolve}}',
  'technicianWarningsTitle': 'Warnings',
  'technicianSummaryFix': 'Fix',
  'technicianSummaryFixOneItem': 'Fix item',
  'technicianSummaryFixItems': 'Fix {count} items',
  'technicianSummaryResolveConflict': 'Resolve conflict',
  'technicianSummaryAddSignature': 'Add signature',
  'technicianSummaryComplete': 'Complete inspection',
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
  'commonBack': 'رجوع',
  'offlineBanner': 'غير متصل. سيتم حفظ العمل على هذا الهاتف.',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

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
      technicianSummaryProvider('job-1001').overrideWith((ref) async => summary),
      technicianReviewProvider('job-1001')
          .overrideWith((ref) async => review ?? _review()),
      technicianConflictsProvider('job-1001')
          .overrideWith((ref) async => conflicts),
      technicianJobSummaryProvider('job-1001')
          .overrideWith((ref) async => fixtures.jobSummary(status: jobStatus)),
      technicianChecklistProvider('job-1001').overrideWith(
        (ref) async => checklist ?? fixtures.checklist(completed: 28),
      ),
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
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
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

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));
  tearDown(() => setRemoteEnglish(_enBundle));

  testWidgets('blockers merge, deduplicate, and order item -> sync -> sig', (
    tester,
  ) async {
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
          warnings: [
            fixtures.blocker(
              code: 'LOW_TREAD',
              itemCode: 'tyre_tread_rear',
              messageEn: 'Tyre tread near limit',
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
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4 blockers to resolve'), findsOneWidget);
    expect(find.text('Warnings · 1'), findsOneWidget);
    expect(find.text('Fix 2 items'), findsOneWidget);

    final item1Y = tester.getTopLeft(find.text('Add photo for front brake pads')).dy;
    final syncY = tester.getTopLeft(find.text('Resolve pending sync conflict')).dy;
    final sigY = tester.getTopLeft(find.text('Capture customer signature')).dy;
    expect(item1Y, lessThan(syncY));
    expect(syncY, lessThan(sigY));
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

    // Known fixture item shows human label, unknown items omit subtitle.
    expect(find.text('Front brake pads'), findsOneWidget);
    expect(find.text('tyre_fl'), findsNothing);
    expect(find.text('BRK-01'), findsNothing);

    final rawCodePattern = RegExp(r'^[a-z0-9]+_[a-z0-9_]+$|^[A-Z]{2,5}-\d{1,3}$');
    for (final widget in tester.widgetList<Text>(find.byType(Text))) {
      final data = widget.data ?? '';
      expect(rawCodePattern.hasMatch(data), isFalse, reason: 'Found raw code: $data');
    }
    expect(find.textContaining('SIGNATURE_MISSING'), findsNothing);
    expect(find.textContaining('EVIDENCE_MISSING'), findsNothing);
  });

  testWidgets('plural Fix item vs Fix 2 items in EN and AR', (tester) async {
    Future<void> pumpCount(int count, Locale locale) async {
      setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
      final blockers = [
        for (var i = 0; i < count; i++)
          fixtures.blocker(
            code: 'ANSWER_MISSING',
            itemCode: i == 0 ? 'brake_pads_front' : 'brake_pads_rear',
            messageEn: 'Assess item $i',
            messageAr: 'تقييم العنصر $i',
          ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            technicianSummaryProvider('job-1001')
                .overrideWith((ref) async => _summary(blockers: blockers)),
            technicianReviewProvider('job-1001')
                .overrideWith((ref) async => _review()),
            technicianConflictsProvider('job-1001')
                .overrideWith((ref) async => const []),
            technicianJobSummaryProvider('job-1001')
                .overrideWith((ref) async => fixtures.jobSummary()),
            technicianChecklistProvider('job-1001')
                .overrideWith((ref) async => fixtures.checklist(completed: 28)),
            connectivityProvider.overrideWith((ref) => Stream.value(true)),
          ],
          child: _host(
            const TechnicianSummaryPage(jobId: 'job-1001'),
            locale: locale,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpCount(1, const Locale('en'));
    expect(find.text('Fix item'), findsOneWidget);

    await pumpCount(2, const Locale('en'));
    expect(find.text('Fix 2 items'), findsOneWidget);

    await pumpCount(1, const Locale('ar'));
    expect(find.text('إصلاح عنصر'), findsOneWidget);

    await pumpCount(2, const Locale('ar'));
    expect(find.text('إصلاح 2 عناصر'), findsOneWidget);
  });

  testWidgets('deep-links item blocker and signature', (tester) async {
    final pushed = <String>[];
    final router = _router(pushed: pushed);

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
              code: 'SIGNATURE_MISSING',
              messageEn: 'Capture customer signature',
            ),
          ],
        ),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add photo for front brake pads'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-1001/items/brake_pads_front');

    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Capture customer signature'));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-1001/signature');
  });

  testWidgets('conflict state has one action and opens conflict detail by id', (
    tester,
  ) async {
    final pushed = <String>[];
    final router = _router(pushed: pushed);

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
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-conflicts-banner')), findsOneWidget);
    expect(find.byKey(const Key('summary-conflict-resolve')), findsNothing);
    expect(find.text('Resolve conflict'), findsOneWidget);
    expect(find.text('Sync conflict on item'), findsNothing);

    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();
    expect(pushed, ['/sync/conflicts/conflict-42']);
  });

  testWidgets('conflict without id falls back to /sync', (tester) async {
    final pushed = <String>[];
    final router = _router(pushed: pushed);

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
        conflicts: const [],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();
    expect(pushed, ['/sync']);
  });

  testWidgets('ready with only signature blocker shows Add signature primary', (
    tester,
  ) async {
    final pushed = <String>[];
    final router = _router(pushed: pushed);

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
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add signature'), findsOneWidget);
    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();
    expect(pushed, ['/jobs/job-1001/signature']);
  });

  testWidgets('ready state completes with fresh revision, spinner, and guard', (
    tester,
  ) async {
    final gate = Completer<CompleteResult>();
    final api = _FakeSummaryApi(completeGate: gate);
    final pushed = <String>[];
    final router = _router(pushed: pushed);
    final beforeMount = DateTime.now().millisecondsSinceEpoch;

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30),
        api: api,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-ready-note')), findsOneWidget);
    expect(find.text('All 30 items assessed'), findsOneWidget);
    expect(find.text('Complete inspection'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 20));
    final tapTime = DateTime.now().millisecondsSinceEpoch;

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

  testWidgets('server complete-blocked surfaces PitNote and keeps score', (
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

  testWidgets('generic completion failure surfaces PitNote error', (
    tester,
  ) async {
    final api = _FakeSummaryApi(completeError: Exception('timeout'));

    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, score: 88, grade: 'A'),
        api: api,
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('summary-primary')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-error-note')), findsOneWidget);
    expect(find.text('Action failed. Try again.'), findsOneWidget);
  });

  testWidgets('warnings render quietly without Fix action', (tester) async {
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
    expect(find.byKey(const Key('summary-ready-note')), findsOneWidget);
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
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Fix'), findsNothing);
    expect(find.text('Complete inspection'), findsNothing);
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
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pump();
    expect(find.byType(PitSkeleton), findsWidgets);

    gate.completeError(Exception('boom'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(PitError), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('summary-score-hero')), findsOneWidget);
  });

  testWidgets('RTL, 200% text scale, and 1440 maxWidth 760 layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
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
    final heroWidth =
        tester.getSize(find.byKey(const Key('summary-score-hero'))).width;
    expect(heroWidth, lessThanOrEqualTo(SummaryView.maxWidth));
    final primaryWidth =
        tester.getSize(find.byKey(const Key('summary-primary'))).width;
    expect(primaryWidth, lessThanOrEqualTo(SummaryView.maxWidth));
  });

  testWidgets('receipt renders all six rows for ready inspection', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 30, score: 91, grade: 'A'),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    final receipt = find.byKey(const Key('summary-receipt'));
    expect(receipt, findsOneWidget);
    for (final label in [
      'Job reference',
      'Vehicle',
      'Plate',
      'Items',
      'Draft score',
      'Grade',
    ]) {
      expect(
        find.descendant(of: receipt, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: receipt, matching: find.text('30 of 30 assessed')),
      findsOneWidget,
    );
  });

  testWidgets('null score renders em dash in hero and receipt', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        summary: _summary(done: 0, score: null, grade: null),
        child: _host(const TechnicianSummaryPage(jobId: 'job-1001')),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('summary-score-hero')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('summary-receipt')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('read-only hides conflict banner and disables blocker taps', (
    tester,
  ) async {
    final pushed = <String>[];
    final router = _router(pushed: pushed);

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
        conflicts: [_conflict()],
        jobStatus: 'SUBMITTED',
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('summary-conflicts-banner')), findsNothing);
    await tester.tap(find.text('Add photo for front brake pads'));
    await tester.pumpAndSettle();
    expect(pushed, isEmpty);
  });

  testWidgets('pending checklist omits blocker item subtitle without raw code', (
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
}
