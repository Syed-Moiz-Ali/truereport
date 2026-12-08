/// Real-font golden screenshots for J8: Pit Lane conflict detail.
library;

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
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianConflictTitle': 'Conflict',
  'technicianConflictCounter': '{index} of {total} total',
  'technicianSyncConflictHint':
      'This item changed on the workshop\'s side.',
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
  'result': 'Result',
  'severity': 'Severity',
  'technicianScore': 'Score',
  'technicianMeasurement': 'Measurement',
  'technicianNotes': 'Notes',
  'noIssueObserved': 'No issue observed',
  'defectFound': 'Defect found',
  'major': 'Major',
  'minor': 'Minor',
  'close': 'Close',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianConflictTitle': 'تعارض',
  'technicianConflictCounter': '{index} من {total} إجمالًا',
  'technicianSyncConflictHint': 'تغيّر هذا العنصر من جهة الورشة.',
  'technicianConflictWorkshop': 'نسخة الورشة',
  'technicianConflictYours': 'نسختك',
  'technicianConflictChanged': 'تغيّر',
  'technicianConflictUseWorkshop': 'استخدام نسخة الورشة',
  'technicianConflictKeepMine': 'الاحتفاظ بنسختي',
  'technicianConflictLater': 'البت لاحقًا',
  'technicianConflictAlreadyResolved': 'تم حل هذا التعارض بالفعل.',
  'technicianConflictWorkshopNote':
      'سيتم استبدال إدخالك على هذا الهاتف بنسخة الورشة.',
  'technicianConflictKeepMineNote':
      'الاحتفاظ بنسختك سيستبدل نسخة الورشة.',
  'result': 'النتيجة',
  'severity': 'الشدة',
  'technicianScore': 'الدرجة',
  'technicianMeasurement': 'القياس',
  'technicianNotes': 'الملاحظات',
  'noIssueObserved': 'لم تُلاحظ مشكلة',
  'defectFound': 'تم العثور على عيب',
  'major': 'كبير',
  'minor': 'طفيف',
  'close': 'إغلاق',
};

SyncConflictRecord _conflict(String id) => SyncConflictRecord(
  id: id,
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 3,
  serverRevision: 4,
  serverPayloadJson:
      '{"resultCode":"NO_ISSUE","severityCode":"MINOR","score":90,"notesEn":"Within spec"}',
  clientPayloadJson:
      '{"resultCode":"DEFECT_FOUND","severityCode":"MAJOR","score":40,"notesEn":"Pad thickness 2mm"}',
  state: 'OPEN',
  createdAt: DateTime(2026, 12, 7, 9, 20),
);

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
          (ref) async => [_conflict('c-1'), _conflict('c-2')],
        ),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
        technicianJobSummaryProvider('job-1001').overrideWith(
          (ref) async => fixtures.jobSummary(id: 'job-1001'),
        ),
        technicianChecklistProvider('job-1001').overrideWith(
          (ref) async => fixtures.checklist(completed: 12),
        ),
        enumsProvider('result')
            .overrideWith((ref) async => const <ReferenceRecord>[]),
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
        home: const TechnicianConflictPage(conflictId: 'c-1'),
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
    await _pumpConflict(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_390_200.png'),
    );
  });

  testWidgets('conflict_1440', (tester) async {
    await _pumpConflict(tester, size: const Size(1440, 900));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/conflict_1440.png'),
    );
  });
}
