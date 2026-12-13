/// Real-font golden screenshots for the Torque conflict detail (T6).
library;

import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/sync_conflict_page.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianSyncTitle': 'Sync',
  'technicianSyncConflictHint': 'This item changed on the workshop\'s side.',
  'technicianConflictCounter': '{index} of {total} total',
  'technicianConflictServer': 'Server',
  'technicianConflictYours': 'Your version',
  'technicianConflictChanged': 'Changed',
  'technicianConflictChangedCount': '{count} changed',
  'technicianConflictUseServer': 'Use server version',
  'technicianConflictKeepMine': 'Keep my version',
  'technicianConflictAlreadyResolved':
      'This conflict has already been resolved.',
  'technicianConflictServerNote':
      'Your entry on this phone will be replaced by the server version.',
  'technicianConflictMineNote': 'Your version will upload again using the latest server revision as its base.',
  'technicianConflictResolvedServer': 'Server version applied on this phone.',
  'technicianConflictResolvedMine':
      'Your version kept. It uploads again on the next sync.',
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
  'major': 'Major',
  'moderate': 'Moderate',
  'minor': 'Minor',
  'safetyCritical': 'Safety critical',
  'commonActionFailed': 'Action failed. Try again.',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianSyncTitle': 'المزامنة',
  'technicianSyncConflictHint': 'تغيّر هذا العنصر من جهة الورشة.',
  'technicianConflictCounter': '{index} من {total} إجمالًا',
  'technicianConflictServer': 'الخادم',
  'technicianConflictYours': 'نسختك',
  'technicianConflictChanged': 'تغيّر',
  'technicianConflictChangedCount': '{count} تغيّر',
  'technicianConflictUseServer': 'استخدام نسخة الخادم',
  'technicianConflictKeepMine': 'الاحتفاظ بنسختي',
  'technicianConflictAlreadyResolved': 'تم حل هذا التعارض بالفعل.',
  'technicianConflictServerNote':
      'سيتم استبدال إدخالك على هذا الهاتف بنسخة الخادم.',
  'technicianConflictMineNote':
      'سيتم رفع نسختك مرة أخرى باستخدام أحدث مراجعة من الخادم كأساس.',
  'technicianConflictResolvedServer': 'تم تطبيق نسخة الخادم على هذا الهاتف.',
  'technicianConflictResolvedMine':
      'تم الاحتفاظ بنسختك. ستُرفع مرة أخرى في المزامنة التالية.',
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
  'major': 'رئيسي',
  'moderate': 'معتدل',
  'minor': 'طفيف',
  'safetyCritical': 'حرج للسلامة',
  'commonActionFailed': 'فشل الإجراء. حاول مرة أخرى.',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'retryAction': 'إعادة المحاولة',
};

SyncConflictRecord _conflict() => SyncConflictRecord(
  id: 'conflict-1',
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 100,
  serverRevision: 3,
  serverPayloadJson: jsonEncode(<String, dynamic>{
    'id': 'assess-srv',
    'itemCode': 'brake_pads_front',
    'resultCode': 'NO_ISSUE_OBSERVED',
    'severityCode': null,
    'score': 95,
    'notesEn': 'Workshop replaced the pads',
    'version': 3,
    'serverRevision': 3,
    'issueValues': <dynamic>[],
    'measurements': <dynamic>[
      <String, dynamic>{
        'fieldCode': 'MEASUREMENT',
        'valueIndex': '',
        'numericValue': 5,
        'unitCode': 'mm',
      },
    ],
    'evidence': <dynamic>[],
  }),
  clientPayloadJson: jsonEncode(<String, dynamic>{
    'baseVersion': 1,
    'clientRevision': 100,
    'resultCode': 'DEFECT_FOUND',
    'severityCode': 'MAJOR',
    'score': 40,
    'notesEn': 'Worn pads',
    'issueValues': <dynamic>[],
    'measurements': <dynamic>[
      <String, dynamic>{
        'fieldCode': 'MEASUREMENT',
        'valueIndex': '',
        'numericValue': 2,
        'unitCode': 'mm',
      },
    ],
  }),
  state: 'OPEN',
  createdAt: DateTime.utc(2026, 3, 12, 6, 20),
);

class _FakeStore implements OfflineStore {
  @override
  Future<void> resolveConflictUseServer(String conflictId) async {}

  @override
  Future<void> resolveConflictKeepMine(String conflictId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Future<void> _pumpConflict(
  WidgetTester tester, {
  required Size size,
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
        allTechnicianConflictsProvider.overrideWith(
          (ref) async => [_conflict()],
        ),
        offlineStoreProvider.overrideWith((ref) => _FakeStore()),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        technicianJobSummaryProvider('job-1001').overrideWith(
          (ref) async => fixtures.jobSummary(status: 'IN_PROGRESS'),
        ),
        technicianChecklistProvider('job-1001')
            .overrideWith((ref) async => fixtures.checklist(completed: 12)),
        enumsProvider('result')
            .overrideWith((ref) async => const <ReferenceRecord>[]),
        statusesProvider('job').overrideWith((ref) async => const []),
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
        home: const TechnicianConflictPage(conflictId: 'conflict-1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('conflict_390', (tester) async {
    await _pumpConflict(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_390.png'),
    );
  });

  testWidgets('conflict_diff', (tester) async {
    // Shorter viewport so the drag genuinely scrolls the diff card
    // into frame (at 844 the whole card already fits).
    await _pumpConflict(tester, size: const Size(390, 700));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_diff.png'),
    );
  });

  testWidgets('conflict_resolved', (tester) async {
    await _pumpConflict(tester, size: const Size(390, 844));
    await tester.tap(find.byKey(const Key('conflict-use-server')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_resolved.png'),
    );
  });

  testWidgets('conflict_390_rtl', (tester) async {
    await _pumpConflict(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_390_rtl.png'),
    );
  });

  testWidgets('conflict_390_200', (tester) async {
    await _pumpConflict(tester, size: const Size(390, 844), textScale: 2.0);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_390_200.png'),
    );
  });
}
