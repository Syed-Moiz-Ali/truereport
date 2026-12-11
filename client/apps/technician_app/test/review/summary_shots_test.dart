/// Real-font golden screenshots for the Torque summary (T5).
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/review/summary_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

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

/// Rich main-shot checklist: AC complete, brakes partly answered with
/// one safety defect carrying a photo, the rest untouched.
Checklist _richChecklist(int done) {
  return fixtures.checklist(
    completed: done,
    assessments: <String, Assessment>{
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
        resultCode: 'DEFECT_FOUND',
        severityCode: 'SAFETY_CRITICAL',
        evidence: [
          fixtures.evidence(id: 'ev-b1', itemCode: 'brake_pads_front'),
        ],
      ),
      'brake_pads_rear': fixtures.assessment(
        itemCode: 'brake_pads_rear',
        resultCode: 'PASS',
      ),
    },
  );
}

Future<void> _pumpSummary(
  WidgetTester tester, {
  required Size size,
  required Summary summary,
  List<SyncConflictRecord> conflicts = const [],
  String jobStatus = 'IN_PROGRESS',
  bool online = true,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Checklist? checklist,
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
        technicianJobSummaryProvider(
          'job-1001',
        ).overrideWith((ref) async => fixtures.jobSummary(status: jobStatus)),
        technicianChecklistProvider('job-1001').overrideWith(
          (ref) async =>
              checklist ?? fixtures.checklist(completed: summary.itemsAssessed),
        ),
        enumsProvider('result').overrideWith((ref) async => const []),
        statusesProvider('job').overrideWith((ref) async => const []),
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const TechnicianSummaryPage(jobId: 'job-1001'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('summary_390', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      summary: _summary(),
      checklist: _richChecklist(28),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_390.png'),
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

  testWidgets('summary_768', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(768, 1024),
      summary: _summary(done: 30, score: 92, grade: 'A'),
      checklist: _richChecklist(30),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_768.png'),
    );
  });

  testWidgets('summary_1024', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(1024, 900),
      summary: _summary(
        cap: true,
        blockers: [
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
      checklist: _richChecklist(28),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_1024.png'),
    );
  });

  testWidgets('summary_issues', (tester) async {
    await _pumpSummary(
      tester,
      size: const Size(390, 844),
      summary: _summary(done: 30, score: 78, grade: 'C'),
      checklist: fixtures.checklist(
        completed: 30,
        assessments: <String, Assessment>{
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
        },
      ),
    );
    expect(tester.takeException(), isNull);
    // Scroll so the Issues section (below Results) is in frame.
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -520),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_issues.png'),
    );
  });

  testWidgets('summary_blocked', (tester) async {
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
      checklist: _richChecklist(28),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/summary_blocked.png'),
    );
  });
}
