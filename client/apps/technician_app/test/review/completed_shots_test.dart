/// Real-font golden screenshots for the Torque completed screen (T5).
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianCompletedTitle': 'Inspection complete',
  'technicianCompletedBody': 'Sent for review.',
  'technicianJobComplete': 'Job complete',
  'technicianBackToJobs': 'Back to jobs',
  'technicianBackToBay': 'Back to bay',
  'technicianJobViewSummary': 'View summary',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianStatusUnavailable': 'Status unavailable',
  'technicianIssues': 'Issues',
  'technicianSignature': 'Signature',
  'technicianSignatureCaptured': 'Signature captured',
  'statusPendingReview': 'Pending review',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'technicianCompletedErrorBody':
      'Could not load the handover receipt. Check your connection and retry.',
  'retryAction': 'Retry',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianCompletedTitle': 'اكتمل الفحص',
  'technicianCompletedBody': 'أُرسل للمراجعة.',
  'technicianJobComplete': 'اكتمل العمل',
  'technicianBackToJobs': 'العودة إلى المهام',
  'technicianBackToBay': 'العودة إلى الورشة',
  'technicianJobViewSummary': 'عرض الملخص',
  'technicianSummaryJobReference': 'مرجع المهمة',
  'technicianSummaryVehicle': 'المركبة',
  'technicianSummaryPlate': 'اللوحة',
  'technicianSummaryItems': 'العناصر',
  'technicianSummaryDraftScore': 'الدرجة الأولية',
  'technicianSummaryGrade': 'التقدير',
  'technicianSummaryNotGraded': 'غير مُقيّم',
  'technicianItemsAssessed': 'تم تقييم {done} من {total}',
  'technicianStatusUnavailable': 'الحالة غير متاحة',
  'technicianIssues': 'المشكلات',
  'technicianSignature': 'التوقيع',
  'technicianSignatureCaptured': 'تم التقاط التوقيع',
  'statusPendingReview': 'بانتظار المراجعة',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
  'technicianCompletedErrorBody':
      'تعذر تحميل إيصال التسليم. تحقق من الاتصال وأعد المحاولة.',
  'retryAction': 'إعادة المحاولة',
};

const _statuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PENDING_REVIEW',
    labelKey: 'statusPendingReview',
    tone: 'info',
    selectable: true,
    order: 1,
  ),
];

Summary _summary({
  int? score = 92,
  String? grade = 'A',
  String status = 'PENDING_REVIEW',
}) => Summary(
  jobId: 'job-1001',
  status: status,
  itemsAssessed: 30,
  itemsTotal: 30,
  score: score,
  gradeCode: grade,
  safetyCapApplied: false,
  safetyCapReason: null,
  blockers: const [],
  warnings: const [],
);

Future<void> _pumpCompleted(
  WidgetTester tester, {
  required Size size,
  Future<JobSummary> Function()? jobLoader,
  Future<Summary> Function()? summaryLoader,
  List<ReferenceRecord> statuses = _statuses,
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
      retry: (retryCount, error) => null,
      overrides: [
        technicianJobSummaryProvider('job-1001').overrideWith(
          (ref) =>
              (jobLoader ??
              () async => fixtures.jobSummary(status: 'PENDING_REVIEW'))(),
        ),
        technicianSummaryProvider('job-1001')
            .overrideWith((ref) => (summaryLoader ?? () async => _summary())()),
        technicianChecklistProvider('job-1001')
            .overrideWith((ref) async => fixtures.checklist(completed: 30)),
        statusesProvider('job').overrideWith((ref) async => statuses),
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
        home: const TechnicianCompletedPage(jobId: 'job-1001'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('completed_390', (tester) async {
    await _pumpCompleted(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390.png'),
    );
  });

  testWidgets('completed_390_rtl', (tester) async {
    await _pumpCompleted(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390_rtl.png'),
    );
  });

  testWidgets('completed_390_200', (tester) async {
    await _pumpCompleted(tester, size: const Size(390, 844), textScale: 2.0);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390_200.png'),
    );
  });

  testWidgets('completed_ungraded', (tester) async {
    await _pumpCompleted(
      tester,
      size: const Size(390, 844),
      jobLoader: () async => fixtures.jobSummary(status: ''),
      summaryLoader: () async => _summary(score: null, grade: null, status: ''),
      statuses: const [],
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_ungraded.png'),
    );
  });
}
