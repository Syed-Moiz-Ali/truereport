/// Widget contract for the Torque sync outbox and conflict screens (T6).
library;

import 'dart:async';
import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/sync_conflict_page.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';
import 'package:technician_app/src/features/sync/sync_status_strip.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncChange': '{count} change',
  'technicianSyncChanges': '{count} changes',
  'technicianConflictSingle': '{count} conflict',
  'technicianSyncConflictsCount': '{count} conflicts',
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
  'technicianSyncConflictsLabel': 'Conflicts',
  'technicianSyncRetryAll': 'Retry all',
  'technicianSyncConnectToSync': 'Connect to sync',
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
  'technicianSyncAppliedOne': 'Synced 1 change.',
  'technicianSyncConflictHint': 'This item changed on the workshop\'s side.',
  'technicianConflictTitle': 'Conflict',
  'technicianConflictServer': 'Server',
  'technicianConflictYours': 'Your version',
  'technicianConflictChanged': 'Changed',
  'technicianConflictUseServer': 'Use server version',
  'technicianConflictKeepMine': 'Keep my version',
  'technicianConflictLater': 'Decide later',
  'technicianConflictAlreadyResolved':
      'This conflict has already been resolved.',
  'technicianConflictServerNote':
      'Your entry on this phone will be replaced by the server version.',
  'technicianConflictMineNote': 'Your version will upload again using the latest server revision as its base.',
  'technicianConflictResolvedServer': 'Server version applied on this phone.',
  'technicianConflictResolvedMine':
      'Your version kept. It uploads again on the next sync.',
  'technicianConflictCannotReapply': 'Could not read your saved entry. Use the workshop\'s version or re-open the item.',
  'technicianBackToSync': 'Back to sync',
  'result': 'Result',
  'severity': 'Severity',
  'technicianScore': 'Score',
  'technicianMeasurement': 'Measurement',
  'technicianNotes': 'Notes',
  'noIssueObserved': 'No issue observed',
  'defectFound': 'Defect found',
  'attentionRecommended': 'Attention recommended',
  'notApplicable': 'Not applicable',
  'notChecked': 'Not checked',
  'minor': 'Minor',
  'moderate': 'Moderate',
  'major': 'Major',
  'safetyCritical': 'Safety critical',
  'technicianEvidenceCancel': 'Cancel upload',
  'commonActionFailed': 'Action failed. Try again.',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianSyncTitle': 'المزامنة',
  'technicianSyncChange': '{count} تغيير',
  'technicianSyncChanges': '{count} تغييرات',
  'technicianConflictSingle': '{count} تعارض',
  'technicianSyncConflictsCount': '{count} تعارضات',
  'technicianSyncJobSingle': '{count} مهمة',
  'technicianSyncJobsCount': '{count} مهام',
  'technicianConflictCounter': '{index} من {total} إجمالًا',
  'technicianSyncWaiting': 'بانتظار المزامنة',
  'technicianSyncOldest': 'الأقدم {time}',
  'technicianSyncNow': 'المزامنة الآن',
  'technicianSyncAllClear': 'كل شيء متزامن',
  'technicianSyncSavedHint': 'تم الحفظ بأمان. ستُرفع عند عودة الاتصال.',
  'technicianSyncOnline': 'متصل',
  'technicianSyncOffline': 'غير متصل',
  'technicianSyncConflicts': '{count} تعارضات · مراجعة',
  'technicianSyncConflictsLabel': 'التعارضات',
  'technicianSyncRetryAll': 'إعادة محاولة الكل',
  'technicianSyncConnectToSync': 'اتصل للمزامنة',
  'technicianSyncReview': 'مراجعة',
  'technicianSyncTypeInspection': 'إجابة الفحص',
  'technicianSyncTypeEvidence': 'الصور والفيديو',
  'technicianSyncTypeVehicle': 'تفاصيل المركبة',
  'technicianSyncTypeCustomer': 'تفاصيل العميل',
  'technicianSyncTypeConsent': 'الموافقة',
  'technicianSyncTypeSignature': 'التوقيع',
  'technicianSyncStateWaiting': 'بانتظار',
  'technicianSyncStateSyncing': 'جارٍ المزامنة',
  'technicianSyncStateFailed': 'فشل',
  'technicianSyncStateQueued': 'في الانتظار',
  'technicianSyncFailedOpen': 'فتح العنصر',
  'technicianSyncFailedRetry': 'إعادة المحاولة',
  'technicianSyncFailedBody': 'تعذر الرفع بعد. افتح العنصر أو أعد المحاولة.',
  'technicianSyncApplied': 'تمت مزامنة {count} تغييرات.',
  'technicianSyncAppliedOne': 'تمت مزامنة تغيير واحد.',
  'technicianSyncConflictHint': 'تغيّر هذا العنصر في جانب الورشة.',
  'technicianConflictTitle': 'تعارض',
  'technicianConflictServer': 'الخادم',
  'technicianConflictYours': 'نسختك',
  'technicianConflictChanged': 'تغيّر',
  'technicianConflictUseServer': 'استخدام نسخة الخادم',
  'technicianConflictKeepMine': 'الاحتفاظ بنسختي',
  'technicianConflictLater': 'القرار لاحقًا',
  'technicianConflictAlreadyResolved': 'تم حل هذا التعارض مسبقًا.',
  'technicianConflictServerNote':
      'سيتم استبدال إدخالك على هذا الهاتف بنسخة الخادم.',
  'technicianConflictMineNote':
      'سيتم رفع نسختك مرة أخرى باستخدام أحدث مراجعة من الخادم كأساس.',
  'technicianConflictResolvedServer': 'تم تطبيق نسخة الخادم على هذا الهاتف.',
  'technicianConflictResolvedMine':
      'تم الاحتفاظ بنسختك. ستُرفع مرة أخرى في المزامنة التالية.',
  'technicianConflictCannotReapply':
      'تعذر قراءة إدخالك المحفوظ. استخدم نسخة الخادم أو أعد فتح العنصر.',
  'technicianBackToSync': 'العودة إلى المزامنة',
  'result': 'النتيجة',
  'severity': 'الخطورة',
  'technicianScore': 'الدرجة',
  'technicianMeasurement': 'القياس',
  'technicianNotes': 'الملاحظات',
  'noIssueObserved': 'لا توجد مشكلة ملحوظة',
  'defectFound': 'تم العثور على عيب',
  'attentionRecommended': 'يُنصح بالانتباه',
  'notApplicable': 'لا ينطبق',
  'notChecked': 'لم يُفحص',
  'minor': 'طفيف',
  'moderate': 'معتدل',
  'major': 'رئيسي',
  'safetyCritical': 'حرج للسلامة',
  'technicianEvidenceCancel': 'إلغاء الرفع',
  'commonActionFailed': 'فشل الإجراء. حاول مرة أخرى.',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

class _FakeSyncService implements SyncService {
  int calls = 0;
  Future<SyncReport> Function()? handler;

  @override
  Future<SyncReport> syncAll({bool respectBackoff = false}) async {
    calls++;
    final custom = handler;
    if (custom != null) {
      return custom();
    }
    return const SyncReport(synced: 1, failed: 0, conflicts: 0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeOfflineStore implements OfflineStore {
  _FakeOfflineStore({
    List<SyncOperation> operations = const [],
    List<SyncConflictRecord> conflicts = const [],
    this.useServerError,
    this.keepMineError,
  }) : operations = [...operations],
       conflicts = [...conflicts];

  final List<SyncOperation> operations;
  final List<SyncConflictRecord> conflicts;
  final Object? useServerError;
  final Object? keepMineError;
  final List<String> useServerIds = [];
  final List<String> keepMineIds = [];
  final List<String> deletedEvidenceIds = [];
  final List<(String, String)> updatedStates = [];

  @override
  Future<List<SyncOperation>> pendingOperations({String? jobId}) async {
    if (jobId == null) return operations;
    return operations.where((op) => op.jobId == jobId).toList(growable: false);
  }

  @override
  Future<List<SyncConflictRecord>> openConflicts({String? jobId}) async {
    final open = conflicts.where((c) => c.state == 'OPEN');
    if (jobId == null) return open.toList(growable: false);
    return open.where((c) => c.jobId == jobId).toList(growable: false);
  }

  @override
  Future<void> setOperationState(
    String id,
    String state, {
    String? error,
    int? attempts,
    DateTime? nextAttemptAt,
  }) async {
    updatedStates.add((id, state));
    final index = operations.indexWhere((op) => op.id == id);
    if (index >= 0) {
      operations[index] = operations[index].copyWith(
        state: state,
        attempts: attempts,
        lastError: error,
        nextAttemptAt: nextAttemptAt,
      );
    }
  }

  @override
  Future<void> resolveConflictUseServer(String conflictId) async {
    useServerIds.add(conflictId);
    if (useServerError != null) throw useServerError!;
    conflicts.removeWhere((c) => c.id == conflictId);
  }

  @override
  Future<void> resolveConflictKeepMine(String conflictId) async {
    keepMineIds.add(conflictId);
    if (keepMineError != null) throw keepMineError!;
    conflicts.removeWhere((c) => c.id == conflictId);
  }

  @override
  Future<void> deleteLocalEvidence(String evidenceId) async {
    deletedEvidenceIds.add(evidenceId);
    operations.removeWhere((op) => op.id == 'evidence-$evidenceId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

final JobSummary _jobA = fixtures.jobSummary();
final JobSummary _jobB = fixtures.jobSummary(
  id: 'job-2002',
  reference: 'TR-2026-0999',
  vehicleMake: 'Nissan',
  vehicleModel: 'Patrol',
  vehicleYear: 2021,
  vehiclePlate: 'DXB-90210',
  status: 'IN_PROGRESS',
);

DateTime _fixedTime(int minute) => DateTime.utc(2026, 3, 12, 6, minute);

SyncOperation _op({
  required String id,
  String jobId = 'job-1001',
  String type = 'assessment_clean',
  String state = 'PENDING',
  String itemCode = 'brake_pads_front',
  int minute = 15,
  String? evidenceId,
}) {
  return SyncOperation(
    id: id,
    jobId: jobId,
    type: type,
    payload: <String, dynamic>{
      'jobId': jobId,
      'itemCode': itemCode,
      'evidenceId': ?evidenceId,
    },
    state: state,
    attempts: state == 'FAILED' ? 2 : 0,
    lastError: state == 'FAILED' ? 'NETWORK' : null,
    createdAt: _fixedTime(minute),
  );
}

Map<String, dynamic> _serverPayload() => <String, dynamic>{
  'id': 'assess-srv',
  'itemCode': 'brake_pads_front',
  'resultCode': 'NO_ISSUE_OBSERVED',
  'severityCode': 'MINOR',
  'score': 95,
  'notesEn': 'Workshop replaced the pads',
  'reasonCode': null,
  'version': 3,
  'serverRevision': 3,
  'measurements': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'MEASUREMENT',
      'valueIndex': '',
      'numericValue': 5,
      'unitCode': 'mm',
    },
  ],
  'issueValues': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'WEAR',
      'valueIndex': '',
      'optionValueCode': 'WITHIN_SPEC',
    },
  ],
  'evidence': <dynamic>[],
};

Map<String, dynamic> _clientPayload() => <String, dynamic>{
  'baseVersion': 1,
  'clientRevision': 100,
  'resultCode': 'DEFECT_FOUND',
  'severityCode': 'MAJOR',
  'score': 40,
  'notesEn': 'Worn pads',
  'reasonCode': 'CUSTOMER_REQUEST',
  'issueValues': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'WEAR',
      'valueIndex': '',
      'optionValueCode': 'SEVERE',
    },
  ],
  'measurements': <dynamic>[
    <String, dynamic>{
      'fieldCode': 'MEASUREMENT',
      'valueIndex': '',
      'numericValue': 2,
      'unitCode': 'mm',
    },
  ],
};

SyncConflictRecord _conflict({
  String id = 'conflict-1',
  String jobId = 'job-1001',
  String? clientPayloadJson,
  bool omitClientPayload = false,
}) {
  return SyncConflictRecord(
    id: id,
    jobId: jobId,
    itemCode: 'brake_pads_front',
    clientRevision: 100,
    serverRevision: 3,
    serverPayloadJson: jsonEncode(_serverPayload()),
    clientPayloadJson: omitClientPayload
        ? null
        : (clientPayloadJson ?? jsonEncode(_clientPayload())),
    state: 'OPEN',
    createdAt: _fixedTime(20),
  );
}

IssueField _issueField(String code, String label, List<IssueOption> options) =>
    IssueField(
      fieldCode: code,
      labelEn: label,
      labelAr: label,
      inputType: 'SELECT',
      optionSetCode: null,
      options: options,
      allowedOptionCodes: [for (final option in options) option.code],
      required: false,
      requiredForStatuses: const [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: null,
      dependsOnValueCode: null,
      allowMultiple: false,
      allowFreeText: false,
      sortOrder: 1,
    );

/// Checklist whose brake item carries served SEVERITY + WEAR fields
/// with custom option labels (diff label lookup must use them).
Checklist _checklistWithFields() {
  final base = fixtures.checklist(job: _jobA, completed: 28);
  final fields = <IssueField>[
    _issueField('SEVERITY', 'Severity level', const [
      IssueOption(
        code: 'MINOR',
        labelEn: 'Minor wear',
        labelAr: '',
        sortOrder: 1,
      ),
      IssueOption(
        code: 'MAJOR',
        labelEn: 'Major wear',
        labelAr: '',
        sortOrder: 2,
      ),
    ]),
    _issueField('WEAR', 'Pad wear', const [
      IssueOption(
        code: 'WITHIN_SPEC',
        labelEn: 'Within spec',
        labelAr: '',
        sortOrder: 1,
      ),
      IssueOption(
        code: 'SEVERE',
        labelEn: 'Severe wear',
        labelAr: '',
        sortOrder: 2,
      ),
    ]),
  ];
  ChecklistItem copyWithFields(ChecklistItem item) => ChecklistItem(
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
    issueFields: item.itemCode == 'brake_pads_front'
        ? fields
        : item.issueFields,
    measurementBands: item.measurementBands,
    assessment: item.assessment,
    label: item.label,
    instruction: item.instruction,
    standardSpec: item.standardSpec,
  );
  return Checklist(
    job: base.job,
    pinned: base.pinned,
    categories: base.categories,
    items: [for (final item in base.items) copyWithFields(item)],
    progress: base.progress,
    serverRevision: base.serverRevision,
    reviewComments: base.reviewComments,
  );
}

ProviderScope _scope({
  required Widget child,
  required _FakeOfflineStore store,
  _FakeSyncService? service,
  bool online = true,
}) {
  return ProviderScope(
    overrides: [
      offlineStoreProvider.overrideWith((ref) => store),
      syncServiceProvider.overrideWith((ref) => service ?? _FakeSyncService()),
      pendingOperationsProvider.overrideWith(
        (ref) => store.pendingOperations(),
      ),
      allTechnicianConflictsProvider.overrideWith(
        (ref) => store.openConflicts(),
      ),
      connectivityProvider.overrideWith((ref) => Stream.value(online)),
      technicianJobSummaryProvider('job-1001')
          .overrideWith((ref) async => _jobA),
      technicianJobSummaryProvider('job-2002')
          .overrideWith((ref) async => _jobB),
      technicianChecklistProvider('job-1001')
          .overrideWith((ref) async => _checklistWithFields()),
      technicianChecklistProvider('job-2002').overrideWith(
        (ref) async => fixtures.checklist(job: _jobB, completed: 3),
      ),
      enumsProvider('result').overrideWith((ref) async => const []),
      statusesProvider('job').overrideWith((ref) async => const []),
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

GoRouter _router({required List<String> navigated, String initial = '/sync'}) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/sync',
        builder: (context, state) {
          navigated.add('/sync');
          return const TechnicianSyncPage();
        },
      ),
      GoRoute(
        path: '/sync/conflicts/:id',
        builder: (context, state) =>
            TechnicianConflictPage(conflictId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/items/:itemCode',
        builder: (context, state) {
          navigated.add(state.uri.toString());
          return const Scaffold(body: Text('Item route'));
        },
      ),
      GoRoute(
        path: '/jobs',
        builder: (context, state) {
          navigated.add('/jobs');
          return const Scaffold(body: Text('Jobs route'));
        },
      ),
    ],
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));
  tearDown(() => setRemoteEnglish(_enBundle));

  testWidgets('sync shows human vehicles, never internal ids', (tester) async {
    final store = _FakeOfflineStore(
      operations: [
        _op(id: 'op-a'),
        _op(id: 'op-b', jobId: 'job-2002', minute: 25),
      ],
      conflicts: [_conflict(id: 'conflict-9', jobId: 'job-2002')],
    );
    await tester.pumpWidget(
      _scope(store: store, child: _host(const TechnicianSyncPage())),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Toyota Land Cruiser 2023'), findsWidgets);
    expect(find.textContaining('Nissan Patrol 2021'), findsWidgets);
    expect(find.textContaining('Job #'), findsNothing);
    expect(find.textContaining('job-1001'), findsNothing);
    expect(find.textContaining('job-2002'), findsNothing);
    expect(find.textContaining('Front brake pads'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed row retry requeues; row tap opens the item', (
    tester,
  ) async {
    final navigated = <String>[];
    final service = _FakeSyncService();
    final store = _FakeOfflineStore(
      operations: [_op(id: 'op-failed', state: 'FAILED')],
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        service: service,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(navigated: navigated),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Could not upload yet. Open the item or retry.'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('sync-op-retry-op-failed')),
    );
    await tester.pumpAndSettle();
    expect(store.updatedStates, contains(('op-failed', 'PENDING')));
    expect(service.calls, 1);

    await tester.tap(find.text('Inspection answer'));
    await tester.pumpAndSettle();
    expect(navigated, contains('/jobs/job-1001/items/brake_pads_front'));
  });

  testWidgets('retry all requeues every failed op once', (tester) async {
    final service = _FakeSyncService();
    final store = _FakeOfflineStore(
      operations: [
        _op(id: 'op-f1', state: 'FAILED', minute: 11),
        _op(id: 'op-f2', state: 'FAILED', minute: 12),
        _op(id: 'op-q1', minute: 13),
      ],
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        service: service,
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sync-retry-all')));
    await tester.pumpAndSettle();

    expect(store.updatedStates, contains(('op-f1', 'PENDING')));
    expect(store.updatedStates, contains(('op-f2', 'PENDING')));
    expect(service.calls, 1);
  });

  testWidgets('evidence cancel exists; assessment rows have none', (
    tester,
  ) async {
    final store = _FakeOfflineStore(
      operations: [
        _op(
          id: 'evidence-ev-1',
          type: 'evidence_clean',
          evidenceId: 'ev-1',
          minute: 31,
        ),
        _op(id: 'op-assess', minute: 32),
      ],
    );
    await tester.pumpWidget(
      _scope(store: store, child: _host(const TechnicianSyncPage())),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('sync-op-cancel-evidence-ev-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('sync-op-cancel-op-assess')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('sync-op-cancel-evidence-ev-1')),
    );
    await tester.pumpAndSettle();
    expect(store.deletedEvidenceIds, ['ev-1']);
  });

  testWidgets('offline disables Sync now with Connect to sync banner', (
    tester,
  ) async {
    final service = _FakeSyncService();
    final store = _FakeOfflineStore(operations: [_op(id: 'op-1')]);
    await tester.pumpWidget(
      _scope(
        store: store,
        service: service,
        online: false,
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connect to sync'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sync-now-button')));
    await tester.pump();
    expect(service.calls, 0);
  });

  testWidgets('all-synced panel, then synced subtitle after replay', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    await tester.pumpWidget(
      _scope(store: store, child: _host(const TechnicianSyncPage())),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sync-all-clear')), findsOneWidget);
    expect(find.text('Everything is synced'), findsOneWidget);
    expect(find.textContaining('Synced'), findsNothing);

    final store2 = _FakeOfflineStore(operations: [_op(id: 'op-1')]);
    final service = _FakeSyncService()
      ..handler = () async {
        store2.operations.clear();
        return const SyncReport(synced: 1, failed: 0, conflicts: 0);
      };
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          offlineStoreProvider.overrideWith((ref) => store2),
          syncServiceProvider.overrideWith((ref) => service),
          pendingOperationsProvider.overrideWith(
            (ref) => store2.pendingOperations(),
          ),
          allTechnicianConflictsProvider.overrideWith(
            (ref) => store2.openConflicts(),
          ),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => _jobA),
          technicianChecklistProvider('job-1001').overrideWith(
            (ref) async => fixtures.checklist(job: _jobA, completed: 28),
          ),
          enumsProvider('result').overrideWith((ref) async => const []),
          statusesProvider('job').overrideWith((ref) async => const []),
        ],
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sync-now-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sync-all-clear')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('sync-all-clear')),
        matching: find.text('Synced 1 change.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('sync loading skeleton then error retry', (tester) async {
    final gate = Completer<List<SyncOperation>>();
    var fail = true;
    final store = _FakeOfflineStore(operations: [_op(id: 'op-1')]);
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          offlineStoreProvider.overrideWith((ref) => store),
          pendingOperationsProvider.overrideWith((ref) {
            if (!fail) {
              return store.pendingOperations();
            }
            return gate.future;
          }),
          allTechnicianConflictsProvider.overrideWith(
            (ref) async => const <SyncConflictRecord>[],
          ),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          enumsProvider('result').overrideWith((ref) async => const []),
          statusesProvider('job').overrideWith((ref) async => const []),
        ],
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pump();
    expect(find.byType(TorqueSkeleton), findsWidgets);

    gate.completeError(Exception('db'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(TorqueError), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sync-status-strip')), findsOneWidget);
  });

  testWidgets('pull-to-refresh triggers the same replay as Sync now', (
    tester,
  ) async {
    final service = _FakeSyncService();
    final store = _FakeOfflineStore(operations: [_op(id: 'op-1')]);
    await tester.pumpWidget(
      _scope(
        store: store,
        service: service,
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.calls, 0);

    await tester.dragFrom(const Offset(200, 120), const Offset(0, 420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(service.calls, greaterThanOrEqualTo(1));
  });

  testWidgets('RTL, 200% text scale, and 1440 widths hold', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    setRemoteEnglish(_arBundle);

    final store = _FakeOfflineStore(
      operations: [_op(id: 'op-1')],
      conflicts: [_conflict()],
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        child: _host(
          const TechnicianSyncPage(),
          locale: const Locale('ar'),
          textScale: 2.0,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final stripWidth = tester
        .getSize(find.byKey(const Key('sync-status-strip')))
        .width;
    expect(stripWidth, lessThanOrEqualTo(TechnicianSyncPage.contentMaxWidth));
    final primaryWidth = tester
        .getSize(find.byKey(const Key('sync-now-button')))
        .width;
    expect(primaryWidth, lessThanOrEqualTo(360));
  });

  testWidgets('conflict loading skeleton then error retry', (tester) async {
    final gate = Completer<List<SyncConflictRecord>>();
    var fail = true;
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          offlineStoreProvider.overrideWith((ref) => _FakeOfflineStore()),
          allTechnicianConflictsProvider.overrideWith((ref) {
            if (!fail) {
              return Future.value([_conflict()]);
            }
            return gate.future;
          }),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => _jobA),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) async => _checklistWithFields()),
          enumsProvider('result').overrideWith((ref) async => const []),
          statusesProvider('job').overrideWith((ref) async => const []),
        ],
        child: _host(const TechnicianConflictPage(conflictId: 'conflict-1')),
      ),
    );
    await tester.pump();
    expect(find.byType(TorqueSkeleton), findsWidgets);

    gate.completeError(Exception('db'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(TorqueError), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conflict-diff-card')), findsOneWidget);
  });

  testWidgets('conflicts load failure surfaces error, not zero', (
    tester,
  ) async {
    final store = _FakeOfflineStore(operations: [_op(id: 'op-1')]);
    await tester.pumpWidget(
      ProviderScope(
        retry: (retryCount, error) => null,
        overrides: [
          offlineStoreProvider.overrideWith((ref) => store),
          syncServiceProvider.overrideWith((ref) => _FakeSyncService()),
          pendingOperationsProvider.overrideWith(
            (ref) => store.pendingOperations(),
          ),
          allTechnicianConflictsProvider.overrideWith(
            (ref) async => throw Exception('db'),
          ),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          technicianJobSummaryProvider('job-1001')
              .overrideWith((ref) async => _jobA),
          technicianChecklistProvider('job-1001')
              .overrideWith((ref) async => _checklistWithFields()),
          enumsProvider('result').overrideWith((ref) async => const []),
          statusesProvider('job').overrideWith((ref) async => const []),
        ],
        child: _host(const TechnicianSyncPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TorqueError), findsOneWidget);
    expect(find.byKey(const Key('sync-status-strip')), findsNothing);
  });

  testWidgets('conflict row opens detail with human identity', (tester) async {
    final store = _FakeOfflineStore(conflicts: [_conflict()]);
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(navigated: <String>[]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('sync-conflict-row-conflict-1')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('conflict-diff-card')), findsOneWidget);
    expect(find.textContaining('Toyota Land Cruiser 2023'), findsOneWidget);
    expect(find.textContaining('conflict-1'), findsNothing);
    expect(find.textContaining('job-1001'), findsNothing);
  });

  testWidgets('diff renders labels not keys, changed field highlighted', (
    tester,
  ) async {
    final store = _FakeOfflineStore(conflicts: [_conflict()]);
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SERVER'), findsOneWidget);
    expect(find.text('YOUR VERSION'), findsOneWidget);
    expect(find.text('Result'), findsOneWidget);
    expect(find.text('Severity'), findsOneWidget);
    expect(find.text('Score'), findsOneWidget);
    expect(find.text('No issue observed'), findsOneWidget);
    expect(find.text('Defect found'), findsOneWidget);
    expect(find.text('5 mm'), findsOneWidget);
    expect(find.text('2 mm'), findsOneWidget);
    // Template-field labels + option labels come from the served item.
    expect(find.text('Pad wear'), findsOneWidget);
    expect(find.text('Within spec'), findsOneWidget);
    expect(find.text('Severe wear'), findsOneWidget);
    expect(find.text('Minor wear'), findsOneWidget);
    expect(find.text('Major wear'), findsOneWidget);
    expect(find.text('Reason code'), findsOneWidget);
    expect(find.text('Customer request'), findsOneWidget);

    // No payload keys or raw enums anywhere on screen.
    for (final leaked in [
      'resultCode',
      'severityCode',
      'notesEn',
      'clientRevision',
      'serverRevision',
      'DEFECT_FOUND',
      'NO_ISSUE_OBSERVED',
      'SEVERE',
      'WITHIN_SPEC',
      'CUSTOMER_REQUEST',
    ]) {
      expect(find.textContaining(leaked), findsNothing, reason: leaked);
    }

    final firstField = tester.widget<Container>(
      find.byKey(const ValueKey<String>('conflict-field-0')),
    );
    expect(firstField.color, TorquePalette.warningSoft);
  });

  testWidgets('use server resolves to confirmation, back to sync', (
    tester,
  ) async {
    final navigated = <String>[];
    final store = _FakeOfflineStore(conflicts: [_conflict()]);
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: navigated,
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-use-server')));
    await tester.pumpAndSettle();

    expect(store.useServerIds, ['conflict-1']);
    expect(find.text('Server version applied on this phone.'), findsOneWidget);
    expect(find.byKey(const Key('conflict-diff-card')), findsNothing);

    await tester.tap(find.byKey(const Key('conflict-back-to-sync')));
    await tester.pumpAndSettle();
    expect(navigated, contains('/sync'));
  });

  testWidgets('use server failure shows the error note, stays on diff', (
    tester,
  ) async {
    final store = _FakeOfflineStore(
      conflicts: [_conflict()],
      useServerError: Exception('disk'),
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-use-server')));
    await tester.pumpAndSettle();

    expect(store.useServerIds, ['conflict-1']);
    expect(find.byKey(const Key('conflict-error-note')), findsOneWidget);
    expect(find.byKey(const Key('conflict-diff-card')), findsOneWidget);
  });

  testWidgets('keep mine StateError shows cannot-reapply note', (tester) async {
    final store = _FakeOfflineStore(
      conflicts: [_conflict()],
      keepMineError: StateError('missing payload'),
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(store.keepMineIds, ['conflict-1']);
    expect(
      find.textContaining('Could not read your saved entry'),
      findsOneWidget,
    );
  });

  testWidgets('keep mine resolves via store queue semantics, no API', (
    tester,
  ) async {
    final store = _FakeOfflineStore(conflicts: [_conflict()]);
    await tester.pumpWidget(
      _scope(
        store: store,
        online: false,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Works offline: the resolution is a local re-queue.
    expect(find.byKey(const Key('conflict-keep-mine')), findsOneWidget);
    await tester.tap(find.byKey(const Key('conflict-keep-mine')));
    await tester.pumpAndSettle();

    expect(store.keepMineIds, ['conflict-1']);
    expect(
      find.text('Your version kept. It uploads again on the next sync.'),
      findsOneWidget,
    );
  });

  testWidgets('keep mine hides when no local payload is served', (
    tester,
  ) async {
    final store = _FakeOfflineStore(
      conflicts: [_conflict(omitClientPayload: true)],
    );
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('conflict-keep-mine')), findsNothing);
    expect(find.byKey(const Key('conflict-use-server')), findsOneWidget);
  });

  testWidgets('already-resolved conflict shows the resolved panel', (
    tester,
  ) async {
    final store = _FakeOfflineStore();
    await tester.pumpWidget(
      _scope(
        store: store,
        child: MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: _router(
            navigated: <String>[],
            initial: '/sync/conflicts/conflict-gone',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('This conflict has already been resolved.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('conflict-back-to-sync')), findsOneWidget);
  });

  testWidgets('conflict actions pinned within viewport at 390 and 1440', (
    tester,
  ) async {
    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      final store = _FakeOfflineStore(conflicts: [_conflict()]);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            offlineStoreProvider.overrideWith((ref) => store),
            allTechnicianConflictsProvider.overrideWith(
              (ref) => store.openConflicts(),
            ),
            technicianJobSummaryProvider('job-1001')
                .overrideWith((ref) async => _jobA),
            technicianChecklistProvider('job-1001').overrideWith(
              (ref) async => fixtures.checklist(job: _jobA, completed: 28),
            ),
            enumsProvider('result').overrideWith((ref) async => const []),
            statusesProvider('job').overrideWith((ref) async => const []),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _router(
              navigated: <String>[],
              initial: '/sync/conflicts/conflict-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final useRect = tester.getRect(
        find.byKey(const Key('conflict-use-server')),
      );
      expect(useRect.bottom, lessThanOrEqualTo(size.height));
      final keepRect = tester.getRect(
        find.byKey(const Key('conflict-keep-mine')),
      );
      expect(keepRect.bottom, lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  test('sync count labels pluralize in EN and AR', () {
    final en = UiStrings.fromMessages(_enBundle);
    expect(syncChangeCountLabel(en, 1), '1 change');
    expect(syncChangeCountLabel(en, 3), '3 changes');
    expect(syncConflictCountLabel(en, 1), '1 conflict');
    expect(syncConflictCountLabel(en, 2), '2 conflicts');

    final ar = UiStrings.fromMessages(_arBundle);
    expect(syncChangeCountLabel(ar, 1), '1 تغيير');
    expect(syncChangeCountLabel(ar, 3), '3 تغييرات');
    expect(syncConflictCountLabel(ar, 1), '1 تعارض');
    expect(syncConflictCountLabel(ar, 2), '2 تعارضات');
  });

  testWidgets('status strip renders counts with localized labels', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Scaffold(
          body: SyncStatusStrip(queued: 2, failed: 1, conflicts: 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('QUEUED'), findsOneWidget);
    expect(find.text('FAILED'), findsOneWidget);
    expect(find.text('CONFLICTS'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });
}
