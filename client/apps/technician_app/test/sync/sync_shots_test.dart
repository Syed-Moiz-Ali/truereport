/// Real-font golden screenshots for J8: Pit Lane sync outbox.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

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

const Map<String, String> _enBundle = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncChangesOnPhone':
      '{count, plural, =1{1 change on this phone} other{{count} changes on this phone}}',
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
  'commonBack': 'Back',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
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
  'technicianSyncSavedHint': 'محفوظ بأمان. سيتم الرفع عند عودة الاتصال.',
  'technicianSyncOnline': 'متصل',
  'technicianSyncOffline': 'غير متصل',
  'technicianSyncConflicts': '{count} تعارضات · مراجعة',
  'technicianSyncReview': 'مراجعة',
  'technicianSyncTypeInspection': 'إجابة الفحص',
  'technicianSyncTypeEvidence': 'صور وفيديو',
  'technicianSyncTypeVehicle': 'بيانات المركبة',
  'technicianSyncTypeCustomer': 'بيانات العميل',
  'technicianSyncTypeConsent': 'الموافقة',
  'technicianSyncTypeSignature': 'التوقيع',
  'technicianSyncStateWaiting': 'بانتظار',
  'technicianSyncStateSyncing': 'جارٍ المزامنة',
  'technicianSyncStateFailed': 'فشل',
  'technicianSyncStateQueued': 'في الانتظار',
  'technicianSyncFailedOpen': 'فتح العنصر',
  'technicianSyncFailedRetry': 'إعادة المحاولة',
  'technicianSyncFailedBody': 'تعذّر الرفع بعد. افتح العنصر أو أعد المحاولة.',
  'commonBack': 'رجوع',
};

SyncOperation _op({
  required String id,
  required String type,
  required String state,
  String? itemCode = 'brake_pads_front',
}) => SyncOperation(
  id: id,
  jobId: 'job-1001',
  type: type,
  payload: <String, dynamic>{'itemCode': ?itemCode},
  state: state,
  attempts: state == 'FAILED' ? 2 : 0,
  lastError: null,
  createdAt: DateTime(2026, 12, 7, 9, 15),
);

SyncConflictRecord _conflict(String id) => SyncConflictRecord(
  id: id,
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 3,
  serverRevision: 4,
  serverPayloadJson: '{"resultCode":"NO_ISSUE"}',
  clientPayloadJson: '{"resultCode":"DEFECT_FOUND"}',
  state: 'OPEN',
  createdAt: DateTime(2026, 12, 7, 9, 20),
);

Future<void> _pumpSync(
  WidgetTester tester, {
  required Size size,
  required List<SyncOperation> operations,
  List<SyncConflictRecord> conflicts = const [],
  bool online = true,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(_SignedIn.new),
        pendingOperationsProvider.overrideWith((ref) async => operations),
        allTechnicianConflictsProvider.overrideWith((ref) async => conflicts),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
        technicianJobSummaryProvider('job-1001').overrideWith(
          (ref) async => fixtures.jobSummary(id: 'job-1001'),
        ),
        technicianChecklistProvider('job-1001').overrideWith(
          (ref) async => fixtures.checklist(completed: 12),
        ),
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
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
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
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
        _op(
          id: 'op-2',
          type: 'evidence_clean',
          state: 'FAILED',
          itemCode: 'tyre_tread_front',
        ),
        _op(id: 'op-3', type: 'signature', state: 'QUEUED', itemCode: null),
      ],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390.png'),
    );
  });

  testWidgets('sync_390_conflicts', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
      ],
      conflicts: [_conflict('c-1'), _conflict('c-2')],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_conflicts.png'),
    );
  });

  testWidgets('sync_390_empty', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      operations: const [],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_empty.png'),
    );
  });

  testWidgets('sync_390_offline', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      online: false,
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
        _op(
          id: 'op-2',
          type: 'evidence_clean',
          state: 'PENDING',
          itemCode: 'tyre_tread_front',
        ),
      ],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_offline.png'),
    );
  });

  testWidgets('sync_390_rtl', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
        _op(
          id: 'op-2',
          type: 'evidence_clean',
          state: 'FAILED',
          itemCode: 'tyre_tread_front',
        ),
      ],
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
      textScale: 2.0,
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
      ],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_390_200.png'),
    );
  });

  testWidgets('sync_1440', (tester) async {
    await _pumpSync(
      tester,
      size: const Size(1440, 900),
      operations: [
        _op(id: 'op-1', type: 'assessment_clean', state: 'PENDING'),
        _op(
          id: 'op-2',
          type: 'evidence_clean',
          state: 'FAILED',
          itemCode: 'tyre_tread_front',
        ),
      ],
      conflicts: [_conflict('c-1')],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/sync_1440.png'),
    );
  });
}
