/// Real-font golden screenshots for J7a: Pit Lane summary gate.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/review/signoff_screen.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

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
  int? score = 84,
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
  safetyCapReason: cap ? 'Safety cap applied due to front brake pads.' : null,
  blockers: blockers,
  warnings: warnings,
);

SyncConflictRecord _conflict() => SyncConflictRecord(
  id: 'conflict-1',
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  clientRevision: 3,
  serverRevision: 4,
  serverPayloadJson: null,
  clientPayloadJson: null,
  state: 'OPEN',
  createdAt: DateTime.utc(2026, 3, 12),
);

Future<void> _pumpSummary(
  WidgetTester tester, {
  required Size size,
  required Summary summary,
  List<SyncConflictRecord> conflicts = const [],
  String jobStatus = 'IN_PROGRESS',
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
        technicianSummaryProvider('job-1001')
            .overrideWith((ref) async => summary),
        technicianReviewProvider('job-1001').overrideWith(
          (ref) async => const Review(
            jobId: 'job-1001',
            status: 'IN_PROGRESS',
            blockers: [],
            warnings: [],
            findings: [],
          ),
        ),
        technicianConflictsProvider('job-1001')
            .overrideWith((ref) async => conflicts),
        technicianJobSummaryProvider('job-1001')
            .overrideWith((ref) async => fixtures.jobSummary(status: jobStatus)),
        technicianChecklistProvider('job-1001')
            .overrideWith((ref) async => fixtures.checklist(completed: summary.itemsAssessed)),
        connectivityProvider.overrideWith((ref) => Stream.value(online)),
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
        home: const TechnicianSummaryPage(jobId: 'job-1001'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('summary_390_blockers', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      summary: _summary(
        cap: true,
        blockers: [
          fixtures.blocker(
            code: 'EVIDENCE_MISSING',
            itemCode: 'brake_pads_front',
            messageEn: 'Add photo for front brake pads',
          ),
          fixtures.blocker(
            code: 'ANSWER_MISSING',
            itemCode: 'tyre_tread_front',
            messageEn: 'Assess front-left tyre condition',
          ),
          fixtures.blocker(
            code: 'SIGNATURE_MISSING',
            messageEn: 'Capture customer signature',
          ),
        ],
        warnings: [
          fixtures.blocker(
            code: 'LOW_TREAD',
            itemCode: 'tyre_tread_rear',
            messageEn: 'Rear-left tyre tread is near service limit',
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_blockers.png'),
    );
  });

  testWidgets('summary_390_ready', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      summary: _summary(done: 30, score: 92, grade: 'A'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_ready.png'),
    );
  });

  testWidgets('summary_390_conflicts', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      summary: _summary(done: 29, score: 86, grade: 'B'),
      conflicts: [_conflict()],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_conflicts.png'),
    );
  });

  testWidgets('summary_390_readonly', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      jobStatus: 'SUBMITTED',
      summary: _summary(done: 30, score: 90, grade: 'A', status: 'SUBMITTED'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_readonly.png'),
    );
  });

  testWidgets('summary_390_offline', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      online: false,
      summary: _summary(done: 30, score: null, grade: null),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_offline.png'),
    );
  });

  testWidgets('summary_390_rtl', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      summary: _summary(
        cap: true,
        blockers: [
          fixtures.blocker(
            code: 'EVIDENCE_MISSING',
            itemCode: 'brake_pads_front',
            messageAr: 'أضف صورة لتيل الفرامل الأمامية',
          ),
          fixtures.blocker(
            code: 'SIGNATURE_MISSING',
            messageAr: 'التقاط توقيع العميل',
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_rtl.png'),
    );
  });

  testWidgets('summary_390_200', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      summary: _summary(
        done: 28,
        blockers: [
          fixtures.blocker(
            code: 'EVIDENCE_MISSING',
            itemCode: 'brake_pads_front',
            messageEn: 'Add photo for front brake pads',
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390_200.png'),
    );
  });

  testWidgets('summary_1440', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(1440, 900),
      summary: _summary(
        cap: true,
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
        warnings: [
          fixtures.blocker(
            code: 'LOW_TREAD',
            itemCode: 'tyre_tread_rear',
            messageEn: 'Rear-left tyre tread is near service limit',
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_1440.png'),
    );
  });
}
