/// Real-font golden screenshots for the Torque sync outbox (T6).
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncChange': '{count} change',
  'technicianSyncChanges': '{count} changes',
  'technicianConflictSingle': '{count} conflict',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncJobSingle': '{count} job',
  'technicianSyncJobsCount': '{count} jobs',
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
  'technicianEvidenceCancel': 'Cancel upload',
  'commonBack': 'Back',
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
  'technicianEvidenceCancel': 'إلغاء الرفع',
  'commonBack': 'رجوع',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

SyncOperation _op({
  required String id,
  String type = 'assessment_clean',
  String state = 'PENDING',
  String itemCode = 'brake_pads_front',
  int minute = 15,
  String? evidenceId,
}) => SyncOperation(
  id: id,
  jobId: 'job-1001',
  type: type,
  payload: <String, dynamic>{
    'jobId': 'job-1001',
    'itemCode': itemCode,
    'evidenceId': ?evidenceId,
  },
  state: state,
  attempts: state == 'FAILED' ? 2 : 0,
  lastError: state == 'FAILED' ? 'NETWORK' : null,
  // Local (not UTC) on purpose: the screen renders toLocal() clock
  // labels, so a UTC fixture reads 06:xx on a UTC runner but 11:xx on
  // a PKT dev machine — timezone-drifted goldens (CI catch, 2026-12).
  createdAt: DateTime(2026, 3, 12, 6, minute),
);

SyncConflictRecord _conflict() => SyncConflictRecord(
  id: 'conflict-1',
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 100,
  serverRevision: 3,
  serverPayloadJson: '{}',
  clientPayloadJson: '{}',
  state: 'OPEN',
  createdAt: DateTime(2026, 3, 12, 6, 20),
);

List<SyncOperation> _richOps() => <SyncOperation>[
  _op(id: 'op-f1', state: 'FAILED', minute: 11),
  _op(
    id: 'evidence-ev-2',
    type: 'evidence_clean',
    state: 'FAILED',
    minute: 12,
    evidenceId: 'ev-2',
  ),
  _op(id: 'op-q1', itemCode: 'brake_pads_rear', minute: 13),
  _op(
    id: 'evidence-ev-9',
    type: 'evidence_clean',
    minute: 14,
    evidenceId: 'ev-9',
  ),
  _op(id: 'op-q3', state: 'SYNCING', itemCode: 'tyre_tread_front', minute: 18),
];

class _FakeSyncService implements SyncService {
  _FakeSyncService(this.ops);

  final List<SyncOperation> ops;

  @override
  Future<SyncReport> syncAll({bool respectBackoff = false}) async {
    ops.clear();
    return const SyncReport(synced: 1, failed: 0, conflicts: 0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _FakeStore implements OfflineStore {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> _pumpSync(
  WidgetTester tester, {
  required Size size,
  List<SyncOperation> operations = const [],
  List<SyncConflictRecord> conflicts = const [],
  bool online = true,
  bool opsError = false,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  _FakeSyncService? service,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  // Shared (not copied) so the fake service's clear is visible.
  final ops = operations;

  await tester.pumpWidget(
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        pendingOperationsProvider.overrideWith((ref) async {
          if (opsError) {
            throw Exception('db');
          }
          return ops;
        }),
        allTechnicianConflictsProvider.overrideWith((ref) async => conflicts),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        technicianJobSummaryProvider('job-1001').overrideWith(
          (ref) async => fixtures.jobSummary(status: 'IN_PROGRESS'),
        ),
        technicianChecklistProvider('job-1001')
            .overrideWith((ref) async => fixtures.checklist(completed: 28)),
        enumsProvider('result').overrideWith((ref) async => const []),
        statusesProvider('job').overrideWith((ref) async => const []),
        if (service != null) syncServiceProvider.overrideWith((ref) => service),
        offlineStoreProvider.overrideWith((ref) => _FakeStore()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const TechnicianSyncPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sync_390', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: _richOps(),
      conflicts: [_conflict()],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390.png'),
    );
  });

  testWidgets('sync_390_rtl', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: _richOps(),
      conflicts: [_conflict()],
      locale: const Locale('ar'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_rtl.png'),
    );
  });

  testWidgets('sync_390_200', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: _richOps(),
      conflicts: [_conflict()],
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_200.png'),
    );
  });

  testWidgets('sync_768', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(768, 1024),
      operations: _richOps(),
      conflicts: [_conflict()],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_768.png'),
    );
  });

  testWidgets('sync_1024', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(1024, 900),
      operations: _richOps(),
      conflicts: [_conflict()],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_1024.png'),
    );
  });

  testWidgets('sync_empty', (tester) async {
    await _pumpSync(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_empty.png'),
    );
  });

  testWidgets('sync_all_synced', (tester) async {
    final ops = <SyncOperation>[_op(id: 'op-1')];
    final service = _FakeSyncService(ops);
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: ops,
      service: service,
    );
    await tester.tap(find.byKey(const Key('sync-now-button')));
    await tester.pumpAndSettle();
    // Let the result snackbar expire so the capture shows the panel.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_all_synced.png'),
    );
  });

  testWidgets('sync_offline', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: _richOps(),
      conflicts: [_conflict()],
      online: false,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_offline.png'),
    );
  });

  testWidgets('sync_error', (tester) async {
    await _pumpSync(tester, size: const Size(390, 844), opsError: true);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_error.png'),
    );
  });
}
