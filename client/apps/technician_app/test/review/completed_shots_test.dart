/// Real-font golden screenshots for J7b: Pit Lane completed handover screen.
library;

import 'dart:async';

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
  'technicianBackToJobs': 'Back to jobs',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianItemsAssessed': '{done} of {total} assessed',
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
  'technicianBackToJobs': 'العودة إلى المهام',
  'technicianSummaryJobReference': 'مرجع المهمة',
  'technicianSummaryVehicle': 'المركبة',
  'technicianSummaryPlate': 'اللوحة',
  'technicianSummaryItems': 'العناصر',
  'technicianSummaryDraftScore': 'الدرجة الأولية',
  'technicianSummaryGrade': 'التقدير',
  'technicianSummaryNotGraded': 'غير مُقيّم',
  'technicianItemsAssessed': 'تم تقييم {done} من {total}',
  'statusPendingReview': 'بانتظار المراجعة',
  'error': 'حدث خطأ ما',
  'genericError': 'حدث خطأ ما. حاول مرة أخرى.',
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

Summary _summary() => const Summary(
  jobId: 'job-1001',
  status: 'PENDING_REVIEW',
  itemsAssessed: 30,
  itemsTotal: 30,
  score: 92,
  gradeCode: 'A',
  safetyCapApplied: false,
  safetyCapReason: null,
  blockers: [],
  warnings: [],
);

Future<void> _pumpCompleted(
  WidgetTester tester, {
  required Size size,
  Future<JobSummary> Function()? jobLoader,
  Future<Summary> Function()? summaryLoader,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  bool settle = true,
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
          (ref) => (jobLoader ??
              () async => fixtures.jobSummary(status: 'PENDING_REVIEW'))(),
        ),
        technicianSummaryProvider('job-1001').overrideWith(
          (ref) => (summaryLoader ?? () async => _summary())(),
        ),
        statusesProvider('job').overrideWith((ref) async => _statuses),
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
        home: const TechnicianCompletedPage(jobId: 'job-1001'),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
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
    await _pumpCompleted(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390_200.png'),
    );
  });

  testWidgets('completed_1440', (tester) async {
    await _pumpCompleted(tester, size: const Size(1440, 900));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_1440.png'),
    );
  });

  testWidgets('completed_390_loading', (tester) async {
    final gate = Completer<JobSummary>();
    await _pumpCompleted(
      tester,
      size: const Size(390, 844),
      jobLoader: () => gate.future,
      settle: false,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390_loading.png'),
    );
  });

  testWidgets('completed_390_error', (tester) async {
    await _pumpCompleted(
      tester,
      size: const Size(390, 844),
      jobLoader: () async => throw Exception('offline'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/completed_390_error.png'),
    );
  });
}
