/// Widget contract for Pit Lane sync outbox and conflict detail screens.
library;

import 'dart:async';

import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/conflict_view.dart';
import 'package:technician_app/src/features/sync/sync_conflict_page.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';
import 'package:technician_app/src/features/sync/sync_view.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'tech-17',
      email: 'omar.haddad@truereport.test',
      displayName: 'Al Noor Motors',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[],
  );
}

const Map<String, String> _bundle = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncChangesOnPhone':
      '{count, plural, =1{1 change on this phone} other{{count} changes on this phone}}',
  'technicianSyncChange': '{count} change',
  'technicianSyncChanges': '{count} changes',
  'technicianConflictSingle': '{count} conflict',
  'technicianSyncJobSingle': '{count} job',
  'technicianSyncJobsCount': '{count} jobs',
  'technicianConflictCounter': '{index} of {total} total',
  'technicianSyncWaiting': 'Waiting to sync',
  'technicianSyncOldest': 'Oldest {time}',
  'technicianSyncNow': 'Sync now',
  'technicianSyncAllClear': 'Everything is synced',
  'technicianSyncSavedHint':
      'Saved safely. They upload when you\'re back online.',
  'technicianSyncOnline': 'Online',
  'technicianSyncOffline': 'Offline',
  'technicianSyncConflicts': '{count} conflicts · review',
  'technicianSyncReview': 'Review',
  'technicianSyncTypeInspection': 'Inspection answer',
  'technicianSyncTypeEvidence': 'Photos & video',
  'technicianSyncTypeVehicle': 'Vehicle details',
  'technicianSyncTypeCustomer': 'Customer details',
  'technicianSyncTypeConsent': 'Consent',
  'technicianSyncTypeSignature': 'Signature',
  'technicianSyncStateWaiting': 'Waiting',
  'technicianSyncStateSyncing': 'Syncing',
  'technicianSyncStateFailed': 'Failed',
  'technicianSyncStateQueued': 'Queued',
  'technicianSyncFailedOpen': 'Open item',
  'technicianSyncFailedRetry': 'Retry',
  'technicianSyncFailedBody': 'Could not upload yet. Open the item or retry.',
  'technicianSyncApplied': 'Synced {count} changes.',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncConflictHint':
      'This item changed on the workshop\'s side.',
  'technicianConflictTitle': 'Conflict',
  'technicianConflictWorkshop': 'Workshop\'s version',
  'technicianConflictYours': 'Your version',
  'technicianConflictChanged': 'Changed',
  'technicianConflictUseWorkshop': 'Use the workshop\'s version',
  'technicianConflictKeepMine': 'Keep my version',
  'technicianConflictLater': 'Decide later',
  'technicianConflictAlreadyResolved':
      'This conflict has already been resolved.',
  'technicianConflictWorkshopNote':
      'Your entry on this phone will be replaced by the workshop\'s version.',
  'technicianConflictKeepMineNote':
      'Keeping your version will overwrite the workshop\'s version.',
  'technicianConflictCannotReapply':
      'Could not read your saved entry. Use the workshop\'s version or re-open the item.',
  'technicianConflictChangedAgain':
      'The workshop changed again. Choose a version.',
  'technicianConflictKept': 'Kept your version.',
  'technicianConflictReloaded': 'Using workshop\'s version.',
  'result': 'Result',
  'severity': 'Severity',
  'technicianScore': 'Score',
  'technicianMeasurement': 'Measurement',
  'technicianNotes': 'Notes',
  'noIssueObserved': 'No issue observed',
  'defectFound': 'Defect found',
  'major': 'Major',
  'minor': 'Minor',
  'commonBack': 'Back',
  'close': 'Close',
  'commonActionFailed': 'Action failed. Try again.',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

class _FakeSyncService implements SyncService {
  int calls = 0;

  @override
  Future<SyncReport> syncAll() async {
    calls++;
    return const SyncReport(synced: 1, failed: 0, conflicts: 0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeOfflineStore implements OfflineStore {
  _FakeOfflineStore({
    this.resolveError,
    this.operations = const [],
  });

  final Object? resolveError;
  final List<SyncOperation> operations;
  final List<String> resolvedIds = [];
  final List<(String, String)> updatedStates = [];
  final List<(String, String)> markedReceived = [];

  @override
  Future<void> resolveConflict(String id) async {
    resolvedIds.add(id);
    if (resolveError != null) {
      throw resolveError!;
    }
  }

  @override
  Future<void> markCleanAssessmentReceived({
    required String jobId,
    required String itemCode,
    Map<String, dynamic>? assessment,
  }) async {
    markedReceived.add((jobId, itemCode));
  }

  @override
  Future<List<SyncOperation>> pendingOperations({String? jobId}) async {
    if (jobId == null) return operations;
    return operations.where((op) => op.jobId == jobId).toList(growable: false);
  }

  @override
  Future<void> setOperationState(
    String id,
    String state, {
    String? error,
    int? attempts,
  }) async {
    updatedStates.add((id, state));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeTechnicianApi implements TechnicianApi {
  _FakeTechnicianApi({
    this.conflictsBeforeSuccess = 0,
    this.latestChecklistVersion = 9,
  });

  final int conflictsBeforeSuccess;
  final int latestChecklistVersion;
  final List<(String jobId, String itemCode, AssessmentRequest req)> savedCalls =
      [];

  @override
  Future<Assessment> saveAssessment(
    String jobId,
    String itemCode,
    AssessmentRequest request, {
    String? idempotencyKey,
  }) async {
    savedCalls.add((jobId, itemCode, request));
    if (savedCalls.length <= conflictsBeforeSuccess) {
      throw const AppFailure(
        statusCode: 409,
        code: 'SYNC_CONFLICT',
        messageKey: 'error.sync.conflict',
      );
    }
    return Assessment(
      id: 'a-1',
      itemCode: itemCode,
      itemVersionId: 'iv-1',
      resultCode: request.resultCode,
      severityCode: request.severityCode,
      score: request.score,
      suggestedResultCode: null,
      suggestedScore: null,
      bandResultCode: null,
      state: 'SAVED',
      clientRevision: request.clientRevision,
      serverRevision: request.baseVersion + 1,
      notesEn: request.notesEn,
      notesAr: request.notesAr,
      reasonCode: request.reasonCode,
      version: request.baseVersion + 1,
      issueValues: const [],
      measurements: const [],
      evidence: const [],
    );
  }

  @override
  Future<Checklist> cleanChecklist(String jobId) async {
    final base = fixtures.checklist(completed: 12);
    final updatedItems = base.items
        .map(
          (item) => item.itemCode == 'brake_pads_front'
              ? ChecklistItem(
                  itemCode: item.itemCode,
                  itemVersionId: item.itemVersionId,
                  categoryCode: item.categoryCode,
                  sortOrder: item.sortOrder,
                  labelEn: item.labelEn,
                  labelAr: item.labelAr,
                  instructionEn: item.instructionEn,
                  instructionAr: item.instructionAr,
                  standardSpecEn: item.standardSpecEn,
                  standardSpecAr: item.standardSpecAr,
                  measurementUnit: item.measurementUnit,
                  sensorTool: item.sensorTool,
                  safetyCritical: item.safetyCritical,
                  multiPoint: item.multiPoint,
                  multiPointIndexes: item.multiPointIndexes,
                  allowFreeTextNote: item.allowFreeTextNote,
                  noteRequirement: item.noteRequirement,
                  resultOptions: item.resultOptions,
                  scoreBands: item.scoreBands,
                  evidenceRules: item.evidenceRules,
                  issueFields: item.issueFields,
                  measurementBands: item.measurementBands,
                  assessment: Assessment(
                    id: 'a-srv',
                    itemCode: item.itemCode,
                    itemVersionId: item.itemVersionId,
                    resultCode: 'NO_ISSUE',
                    severityCode: null,
                    score: null,
                    suggestedResultCode: null,
                    suggestedScore: null,
                    bandResultCode: null,
                    state: 'SAVED',
                    clientRevision: 0,
                    serverRevision: latestChecklistVersion + 1,
                    notesEn: null,
                    notesAr: null,
                    reasonCode: null,
                    version: latestChecklistVersion,
                    issueValues: const [],
                    measurements: const [],
                    evidence: const [],
                  ),
                )
              : item,
        )
        .toList(growable: false);
    return Checklist(
      job: base.job,
      pinned: base.pinned,
      categories: base.categories,
      items: updatedItems,
      progress: base.progress,
      serverRevision: base.serverRevision + 1,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

SyncOperation _op({
  String id = 'op-1',
  String jobId = 'job-uuid-1234',
  String type = 'assessment_clean',
  String state = 'PENDING',
  String? itemCode = 'brake_pads_front',
  String? lastError,
}) => SyncOperation(
  id: id,
  jobId: jobId,
  type: type,
  payload: <String, dynamic>{
    'itemCode': ?itemCode,
  },
  state: state,
  attempts: state == 'FAILED' ? 2 : 0,
  lastError: lastError,
  createdAt: DateTime(2026, 12, 7, 9, 15),
);

SyncConflictRecord _conflict({
  String id = 'c-1',
  String jobId = 'job-uuid-1234',
  String itemCode = 'brake_pads_front',
}) => SyncConflictRecord(
  id: id,
  jobId: jobId,
  itemCode: itemCode,
  clientRevision: 3,
  serverRevision: 4,
  serverPayloadJson:
      '{"resultCode":"NO_ISSUE","severityCode":"MINOR","score":90,"notesEn":"Workshop ok"}',
  clientPayloadJson:
      '{"resultCode":"DEFECT_FOUND","severityCode":"MAJOR","score":40,"notesEn":"Worn pad"}',
  state: 'OPEN',
  createdAt: DateTime(2026, 12, 7, 9, 20),
);

GoRouter _router({
  String initial = '/sync',
  required List<String> pushed,
}) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/sync',
        builder: (context, state) => const TechnicianSyncPage(),
      ),
      GoRoute(
        path: '/sync/conflicts/:id',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return TechnicianConflictPage(
            conflictId: state.pathParameters['id']!,
          );
        },
      ),
      GoRoute(
        path: '/jobs/:id/items/:itemCode',
        builder: (context, state) {
          pushed.add(state.uri.toString());
          return const Scaffold(body: Text('Item route'));
        },
      ),
    ],
  );
}

ProviderScope _scope({
  required Widget child,
  required List<SyncOperation> operations,
  List<SyncConflictRecord> conflicts = const [],
  bool online = true,
  SyncService? syncService,
  OfflineStore? store,
  TechnicianApi? api,
  bool failOperations = false,
  Completer<List<SyncOperation>>? opsGate,
}) {
  setRemoteEnglish(_bundle);
  return ProviderScope(
    key: UniqueKey(),
    retry: (retryCount, error) => null,
    overrides: [
      authControllerProvider.overrideWith(_SignedIn.new),
      pendingOperationsProvider.overrideWith((ref) {
        if (opsGate != null) return opsGate.future;
        if (failOperations) return Future<List<SyncOperation>>.error(Exception('db'));
        return Future.value(operations);
      }),
      allTechnicianConflictsProvider.overrideWith((ref) async => conflicts),
      connectivityProvider.overrideWith((ref) => Stream.value(online)),
      technicianJobSummaryProvider('job-uuid-1234').overrideWith(
        (ref) async => fixtures.jobSummary(id: 'job-uuid-1234'),
      ),
      technicianChecklistProvider('job-uuid-1234').overrideWith(
        (ref) async => fixtures.checklist(completed: 12),
      ),
      enumsProvider('result').overrideWith((ref) async => const <ReferenceRecord>[]),
      if (syncService != null) syncServiceProvider.overrideWithValue(syncService),
      if (store != null) offlineStoreProvider.overrideWithValue(store),
      if (api != null) technicianApiProvider.overrideWithValue(api),
    ],
    child: child,
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  testWidgets('sync groups by human vehicle, never UUID or Job #', (
    tester,
  ) async {
    await tester.pumpWidget(
      _scope(
        operations: [
          _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
          _op(id: 'op-2', type: 'evidence_clean', state: 'SYNCING'),
          _op(id: 'op-3', type: 'signature', state: 'QUEUED', itemCode: null),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianSyncPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Toyota Land Cruiser 2023'), findsOneWidget);
    expect(find.text('AUD-354626'), findsOneWidget);
    expect(find.text('Inspection answer'), findsOneWidget);
    expect(find.text('Photos & video'), findsOneWidget);
    expect(find.text('Signature'), findsOneWidget);
    expect(find.text('Waiting'), findsWidgets);
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.text('Queued'), findsOneWidget);
    expect(find.text('Front brake pads'), findsWidgets);

    expect(find.textContaining('job-uuid-1234'), findsNothing);
    expect(find.textContaining('Job #'), findsNothing);
    expect(find.textContaining('assessment_clean'), findsNothing);
  });

  testWidgets('failed row shows human reason, Open item, and Retry', (
    tester,
  ) async {
    final pushed = <String>[];
    final store = _FakeOfflineStore();
    final sync = _FakeSyncService();

    await tester.pumpWidget(
      _scope(
        operations: [
          _op(
            id: 'op-fail',
            state: 'FAILED',
            lastError: 'HTTP 503 Service Unavailable',
          ),
        ],
        store: store,
        syncService: sync,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('HTTP 503'), findsNothing);
    expect(
      find.text('Could not upload yet. Open the item or retry.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('sync-retry-op-fail')));
    await tester.pumpAndSettle();
    expect(store.updatedStates, [('op-fail', 'PENDING')]);
    expect(sync.calls, 1);

    await tester.tap(find.byKey(const Key('sync-open-op-fail')));
    await tester.pumpAndSettle();
    expect(pushed.last, '/jobs/job-uuid-1234/items/brake_pads_front');
  });

  testWidgets('Sync now disabled offline and while syncing; all clear & review', (
    tester,
  ) async {
    final pushed = <String>[];

    // Offline disables Sync now and shows offline PitNote.
    await tester.pumpWidget(
      _scope(
        operations: [_op()],
        conflicts: [_conflict()],
        online: false,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sync-offline-banner')), findsOneWidget);
    final syncBtn = tester.widget<PitButton>(
      find.byKey(const Key('sync-now-button')),
    );
    expect(syncBtn.onPressed, isNull);

    await tester.tap(find.byKey(const Key('sync-conflicts-review')));
    await tester.pumpAndSettle();
    expect(pushed, ['/sync/conflicts/c-1']);

    // All clear when 0 operations & 0 conflicts.
    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: const [],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianSyncPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sync-all-clear')), findsOneWidget);
    expect(find.text('Everything is synced'), findsOneWidget);
  });

  testWidgets('sync loading, error, RTL, 200%, 1440 maxWidth 760', (
    tester,
  ) async {
    final gate = Completer<List<SyncOperation>>();
    await tester.pumpWidget(
      _scope(
        operations: const [],
        opsGate: gate,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianSyncPage(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(PitSkeleton), findsWidgets);

    gate.completeError(Exception('boom'));
    await tester.pumpAndSettle();
    expect(find.byType(PitError), findsOneWidget);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _scope(
        operations: [_op()],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('ar'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: inner!,
          ),
          home: const TechnicianSyncPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const Key('sync-hero-card'))).width,
      lessThanOrEqualTo(SyncView.maxWidth),
    );
  });

  testWidgets('conflict compares human fields, resolves to next or pops', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    final pushed = <String>[];

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-1'), _conflict(id: 'c-2')],
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(initial: '/sync/conflicts/c-1', pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Front brake pads'), findsOneWidget);
    expect(find.text('1 of 2 total'), findsOneWidget);
    expect(find.text("Workshop's version"), findsOneWidget);
    expect(find.text('Your version'), findsOneWidget);
    expect(find.text('No issue observed'), findsOneWidget);
    expect(find.text('Defect found'), findsOneWidget);
    expect(find.text('Minor'), findsOneWidget);
    expect(find.text('Major'), findsOneWidget);
    // Never raw JSON or enums.
    expect(find.textContaining('NO_ISSUE'), findsNothing);
    expect(find.textContaining('DEFECT_FOUND'), findsNothing);
    expect(find.textContaining('{'), findsNothing);

    final useBtn = find.byKey(const Key('conflict-use-workshop'));
    await tester.ensureVisible(useBtn);
    await tester.tap(useBtn);
    await tester.pumpAndSettle();

    expect(store.resolvedIds, ['c-1']);
    expect(pushed.last, '/sync/conflicts/c-2');
  });

  testWidgets('conflict busy/error, already resolved, and 1440 two-column', (
    tester,
  ) async {
    final store = _FakeOfflineStore(resolveError: Exception('disk'));

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-1')],
        store: store,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final useBtn = find.byKey(const Key('conflict-use-workshop'));
    await tester.ensureVisible(useBtn);
    await tester.tap(useBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conflict-error-note')), findsOneWidget);

    // Already resolved state.
    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: const [],
        store: store,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conflict-resolved-note')), findsOneWidget);
    expect(find.byKey(const Key('conflict-close')), findsOneWidget);

    // 1440 two-column layout <= 960.
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-1')],
        store: store,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byKey(const Key('conflict-hero-card'))).width,
      lessThanOrEqualTo(ConflictView.maxWidth),
    );
    final workshopTop =
        tester.getTopLeft(find.byKey(const Key('conflict-workshop-card'))).dy;
    final yoursTop =
        tester.getTopLeft(find.byKey(const Key('conflict-yours-card'))).dy;
    expect(workshopTop, yoursTop);
  });

  testWidgets('singular and plural counts for 1, 2, 3 in EN and AR', (
    tester,
  ) async {
    const arBundle = <String, String>{
      'technicianSyncTitle': 'المزامنة',
      'technicianSyncChangesOnPhone':
          '{count, plural, =1{1 تعديل على هذا الهاتف} other{{count} تغييرات على هذا الهاتف}}',
      'technicianSyncChange': '{count} تعديل',
      'technicianSyncChanges': '{count} تغييرات',
      'technicianConflictSingle': '{count} تعارض',
      'technicianSyncConflictsCount': '{count} تعارضات',
      'technicianSyncJobSingle': '{count} فحص',
      'technicianSyncJobsCount': '{count} فحوصات',
      'technicianSyncWaiting': 'بانتظار المزامنة',
      'technicianSyncOldest': 'الأقدم {time}',
      'technicianSyncNow': 'مزامنة الآن',
      'technicianSyncAllClear': 'تمت مزامنة كل شيء',
      'technicianSyncOnline': 'متصل',
      'technicianSyncOffline': 'غير متصل',
      'technicianSyncReview': 'مراجعة',
      'technicianSyncTypeInspection': 'إجابة الفحص',
      'technicianSyncStateWaiting': 'بانتظار',
      'commonBack': 'رجوع',
      'error': 'حدث خطأ',
      'genericError': 'حدث خطأ. حاول مرة أخرى.',
      'retryAction': 'إعادة المحاولة',
    };

    for (final count in [1, 2, 3]) {
      final ops = [
        for (var i = 0; i < count; i++) _op(id: 'op-$i'),
      ];
      final conflicts = [
        for (var i = 0; i < count; i++) _conflict(id: 'c-$i'),
      ];

      // EN
      await tester.pumpWidget(
        _scope(
          operations: ops,
          conflicts: conflicts,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TechnicianSyncPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(count == 1 ? '1 change' : '$count changes'),
        findsOneWidget,
      );
      expect(
        find.text(
          count == 1 ? '1 change on this phone' : '$count changes on this phone',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          count == 1 ? '1 conflict · 1 job' : '$count conflicts · 1 job',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('1 changes'), findsNothing);
      expect(find.textContaining('1 conflicts'), findsNothing);

      // AR
      setRemoteEnglish(arBundle);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(_SignedIn.new),
            pendingOperationsProvider.overrideWith((ref) async => ops),
            allTechnicianConflictsProvider
                .overrideWith((ref) async => conflicts),
            connectivityProvider.overrideWith((ref) => Stream.value(true)),
            technicianJobSummaryProvider('job-uuid-1234').overrideWith(
              (ref) async => fixtures.jobSummary(id: 'job-uuid-1234'),
            ),
            technicianChecklistProvider('job-uuid-1234').overrideWith(
              (ref) async => fixtures.checklist(completed: 12),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('ar'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: const TechnicianSyncPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(count == 1 ? '1 تعديل' : '$count تغييرات'),
        findsOneWidget,
      );
      expect(
        find.text(
          count == 1
              ? '1 تعديل على هذا الهاتف'
              : '$count تغييرات على هذا الهاتف',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          count == 1 ? '1 تعارض · 1 فحص' : '$count تعارضات · 1 فحص',
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('2-job conflict fixture matches scope across sync and conflict', (
    tester,
  ) async {
    setRemoteEnglish(_bundle);
    final c1 = _conflict(id: 'c-1', jobId: 'job-uuid-1234');
    final c2 = _conflict(id: 'c-2', jobId: 'job-uuid-5678');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedIn.new),
          pendingOperationsProvider.overrideWith((ref) async => [_op()]),
          allTechnicianConflictsProvider.overrideWith((ref) async => [c1, c2]),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianJobSummaryProvider('job-uuid-1234').overrideWith(
            (ref) async => fixtures.jobSummary(id: 'job-uuid-1234'),
          ),
          technicianJobSummaryProvider('job-uuid-5678').overrideWith(
            (ref) async => fixtures.jobSummary(id: 'job-uuid-5678'),
          ),
          technicianChecklistProvider('job-uuid-1234').overrideWith(
            (ref) async => fixtures.checklist(completed: 12),
          ),
          technicianChecklistProvider('job-uuid-5678').overrideWith(
            (ref) async => fixtures.checklist(completed: 12),
          ),
          enumsProvider('result')
              .overrideWith((ref) async => const <ReferenceRecord>[]),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: <String>[]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 conflicts · 2 jobs'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sync-conflicts-review')));
    await tester.pumpAndSettle();

    expect(find.text('1 of 2 total'), findsOneWidget);
  });

  testWidgets('conflict sticky bottom bar visible without scrolling at 390 and 1440', (
    tester,
  ) async {
    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _scope(
          operations: const [],
          conflicts: [_conflict(id: 'c-1')],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TechnicianConflictPage(conflictId: 'c-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = find.byKey(const Key('conflict-bottom-bar'));
      final note = find.byKey(const Key('conflict-workshop-note'));
      final useBtn = find.byKey(const Key('conflict-use-workshop'));
      final keepBtn = find.byKey(const Key('conflict-keep-mine'));
      final laterBtn = find.byKey(const Key('conflict-later'));

      expect(bar, findsOneWidget);
      expect(note, findsOneWidget);
      expect(useBtn, findsOneWidget);
      expect(keepBtn, findsOneWidget);
      expect(laterBtn, findsOneWidget);

      // Visible inside viewport without scrolling.
      expect(tester.getBottomRight(laterBtn).dy, lessThanOrEqualTo(size.height));
      expect(tester.getSize(useBtn).height, PitTokens.primaryHeight);
      expect(tester.getSize(keepBtn).height, PitTokens.secondaryHeight);
      expect(tester.getSize(laterBtn).height, PitTokens.secondaryHeight);
    }
  });

  testWidgets('Keep my version saves over serverRevision, resolves conflict, and pops', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    final api = _FakeTechnicianApi();
    final pushed = <String>[];
    final c = _conflict(id: 'c-keep-1');

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [c],
        store: store,
        api: api,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sync-conflicts-review')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls.length, 1);
    expect(api.savedCalls.first.$1, 'job-uuid-1234');
    expect(api.savedCalls.first.$2, 'brake_pads_front');
    expect(api.savedCalls.first.$3.baseVersion, c.serverRevision);
    expect(api.savedCalls.first.$3.resultCode, 'DEFECT_FOUND');
    expect(store.markedReceived, [('job-uuid-1234', 'brake_pads_front')]);
    expect(store.resolvedIds, ['c-keep-1']);
    expect(find.text('Kept your version.'), findsOneWidget);
  });

  testWidgets('Keep my version retries once on 409 using latest checklist version', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    final api = _FakeTechnicianApi(
      conflictsBeforeSuccess: 1,
      latestChecklistVersion: 11,
    );
    final pushed = <String>[];

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-retry-1')],
        store: store,
        api: api,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: pushed),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sync-conflicts-review')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls.length, 2);
    expect(api.savedCalls[0].$3.baseVersion, 4);
    expect(api.savedCalls[1].$3.baseVersion, 11);
    expect(store.resolvedIds, ['c-retry-1']);
  });

  testWidgets('Keep my version shows changed-again error if retry also 409s', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    final api = _FakeTechnicianApi(conflictsBeforeSuccess: 5);

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-409-2')],
        store: store,
        api: api,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-409-2'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls.length, 2);
    expect(store.resolvedIds, isEmpty);
    expect(
      find.text('The workshop changed again. Choose a version.'),
      findsOneWidget,
    );
  });

  testWidgets('Keep my version shows cannot-reapply when local payload is missing', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    final api = _FakeTechnicianApi();
    final emptyConflict = SyncConflictRecord(
      id: 'c-empty',
      jobId: 'job-uuid-1234',
      itemCode: 'brake_pads_front',
      clientRevision: 3,
      serverRevision: 4,
      serverPayloadJson: '{"resultCode":"NO_ISSUE"}',
      clientPayloadJson: '{}',
      state: 'OPEN',
      createdAt: DateTime(2026, 12, 7, 9, 20),
    );

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [emptyConflict],
        store: store,
        api: api,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-empty'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls, isEmpty);
    expect(
      find.text(
        'Could not read your saved entry. Use the workshop\'s version or re-open the item.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Keep my version falls back to queued SyncOperation when clientPayloadJson is empty', (
    tester,
  ) async {
    final op = SyncOperation(
      id: 'assessment-clean-job-uuid-1234-brake_pads_front',
      jobId: 'job-uuid-1234',
      type: 'assessment_clean',
      payload: const <String, dynamic>{
        'itemCode': 'brake_pads_front',
        'mutation': <String, dynamic>{
          'resultCode': 'DEFECT_FOUND',
          'severityCode': 'MAJOR',
          'score': 40,
        },
      },
      state: 'CONFLICT',
      attempts: 1,
      lastError: 'SYNC_CONFLICT',
      createdAt: DateTime(2026, 12, 7, 9, 15),
    );
    final store = _FakeOfflineStore(operations: [op]);
    final api = _FakeTechnicianApi();
    final emptyConflict = SyncConflictRecord(
      id: 'c-fallback',
      jobId: 'job-uuid-1234',
      itemCode: 'brake_pads_front',
      clientRevision: 3,
      serverRevision: 4,
      serverPayloadJson: '{"resultCode":"NO_ISSUE"}',
      clientPayloadJson: '{}',
      state: 'OPEN',
      createdAt: DateTime(2026, 12, 7, 9, 20),
    );

    await tester.pumpWidget(
      _scope(
        operations: [op],
        conflicts: [emptyConflict],
        store: store,
        api: api,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(pushed: <String>[]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sync-conflicts-review')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls.length, 1);
    expect(api.savedCalls.first.$3.resultCode, 'DEFECT_FOUND');
    expect(store.resolvedIds, ['c-fallback']);
  });

  testWidgets('Keep my version is disabled while offline', (tester) async {
    final api = _FakeTechnicianApi();

    await tester.pumpWidget(
      _scope(
        operations: const [],
        conflicts: [_conflict(id: 'c-offline')],
        online: false,
        api: api,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianConflictPage(conflictId: 'c-offline'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(api.savedCalls, isEmpty);
  });
}
