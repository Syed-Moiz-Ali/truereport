/// Real-font golden screenshots of Job Board (`/jobs/:id`) across sizes and states.
library;

import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const _enStrings = <String, String>{
  'technicianJobSections': 'Sections',
  'technicianJobOpenNext': 'Open next item',
  'technicianJobOpenNextItem': 'Open next · {item}',
  'technicianJobJumpNext': 'Jump to next',
  'technicianJobReviewSignOff': 'Review & sign off',
  'technicianJobViewSummary': 'View summary',
  'technicianJobSummary': 'Summary',
  'technicianJobAllAnswered': 'All items answered — ready for sign-off',
  'technicianJobReadOnly': 'Read-only — sent for review',
  'technicianJobChangesRequested': 'Changes requested',
  'technicianJobView': 'View',
  'technicianJobPendingSync': 'Changes saved on device — pending sync',
  'technicianJobPhotoMissing': 'No vehicle photo yet — add a cover photo',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'technicianJobInvitationTitle': 'New job assignment',
  'technicianJobAccept': 'Accept job',
  'technicianJobDecline': 'Decline',
  'technicianJobDeclineConfirm': 'Confirm decline',
  'technicianJobDeclineJob': 'Decline job',
  'technicianJobDeclineReasonRequired': 'Enter a reason to decline',
  'technicianJobEmptySection': 'No items in this section.',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'technicianSignInOffline': "You're offline. Connect to sign in.",
  'genericError': 'Something went wrong.',
  'retry': 'Retry',
  'cancel': 'Cancel',
  'vehiclePhotoTitle': 'Take vehicle cover photo',
  'vehiclePhotoBody': 'Add a clear front-quarter photo before starting.',
  'technicianCapturePhoto': 'Take photo',
  'photoSourceGallery': 'Choose from gallery',
  'vehiclePhotoRetake': 'Retake photo',
  'jobDetailAssignment': 'Assignment',
  'assignmentInvitation': 'Review the job details and accept to start.',
  'assignmentDeclineReason': 'Reason for declining',
};

const _arStrings = <String, String>{
  'technicianJobSections': 'الأقسام',
  'technicianJobOpenNext': 'فتح العنصر التالي',
  'technicianJobOpenNextItem': 'التالي · {item}',
  'technicianJobJumpNext': 'الانتقال إلى التالي',
  'technicianJobReviewSignOff': 'المراجعة والاعتماد',
  'technicianJobViewSummary': 'عرض الملخص',
  'technicianJobSummary': 'الملخص',
  'technicianJobAllAnswered': 'تمت الإجابة على كل العناصر — جاهز للاعتماد',
  'technicianJobReadOnly': 'للقراءة فقط — تم الإرسال للمراجعة',
  'technicianJobChangesRequested': 'مطلوب تعديلات',
  'technicianJobView': 'عرض',
  'technicianJobPendingSync': 'التعديلات محفوظة على الجهاز — بانتظار المزامنة',
  'technicianJobPhotoMissing': 'لا توجد صورة للمركبة بعد — أضف صورة غلاف',
  'technicianJobAddPhoto': 'إضافة صورة',
  'technicianJobContinueWithoutPhoto': 'المتابعة بدون صورة',
  'technicianJobInvitationTitle': 'إسناد مهمة جديدة',
  'technicianJobAccept': 'قبول المهمة',
  'technicianJobDecline': 'رفض',
  'technicianJobDeclineConfirm': 'تأكيد الرفض',
  'technicianJobDeclineJob': 'رفض المهمة',
  'technicianJobDeclineReasonRequired': 'أدخل سبب الرفض',
  'technicianJobEmptySection': 'لا توجد عناصر في هذا القسم.',
  'technicianJobLoading': 'جارٍ تحميل الفحص...',
  'technicianBayItemsOf': '{done} من {total}',
  'technicianBayNext': 'التالي',
  'technicianSignInOffline': 'أنت غير متصل. اتصل بالإنترنت لتسجيل الدخول.',
  'genericError': 'حدث خطأ ما.',
  'retry': 'إعادة المحاولة',
  'cancel': 'إلغاء',
  'vehiclePhotoTitle': 'التقاط صورة غلاف المركبة',
  'vehiclePhotoBody': 'أضف صورة أمامية واضحة قبل البدء.',
  'technicianCapturePhoto': 'التقاط صورة',
  'photoSourceGallery': 'الاختيار من المعرض',
  'vehiclePhotoRetake': 'إعادة التقاط الصورة',
  'jobDetailAssignment': 'الإسناد',
  'assignmentInvitation': 'راجع تفاصيل المهمة واقبل للبدء.',
  'assignmentDeclineReason': 'سبب الرفض',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(code: 'PASS', labelKey: 'resultPass', selectable: true, order: 1),
  ReferenceRecord(code: 'WARN', labelKey: 'resultWarn', selectable: true, order: 2),
  ReferenceRecord(code: 'FAIL', labelKey: 'resultFail', selectable: true, order: 3),
  ReferenceRecord(code: 'NA', labelKey: 'resultNa', selectable: true, order: 4),
];

const _photoReady = VehiclePhoto(
  id: 'vp-1',
  status: 'READY',
  mime: 'image/jpeg',
  bytes: 1200,
  sha256: 'abc',
  capturedAt: '2026-12-01T09:00:00Z',
);

Checklist _checklist({
  String status = 'IN_PROGRESS',
  String assignmentStatus = 'ACCEPTED',
  int answered = 12,
  List<Map<String, dynamic>> reviewComments = const [],
}) {
  final base = fixtures.checklist(completed: answered);
  final j = base.job;
  final job = JobSummary(
    id: j.id,
    reference: j.reference,
    status: status,
    reviewStatus: j.reviewStatus,
    templateVersionId: j.templateVersionId,
    templateName: j.templateName,
    templateVersionNo: j.templateVersionNo,
    assignedTechnicianId: j.assignedTechnicianId,
    customerName: j.customerName,
    customerPhone: j.customerPhone,
    customerEmail: j.customerEmail,
    vehicleVin: j.vehicleVin,
    vehicleMake: j.vehicleMake,
    vehicleModel: j.vehicleModel,
    vehicleYear: j.vehicleYear,
    vehiclePlate: j.vehiclePlate,
    odometerValue: j.odometerValue,
    odometerUnit: j.odometerUnit,
    transmission: j.transmission,
    fuelType: j.fuelType,
    vehicleType: j.vehicleType,
    preferredLanguage: j.preferredLanguage,
    scheduledAt: j.scheduledAt,
    startedAt: j.startedAt,
    assessmentState: j.assessmentState,
    completedItems: answered,
    totalItems: j.totalItems,
    version: j.version,
    assignmentStatus: assignmentStatus,
  );
  final items = <ChecklistItem>[];
  for (var i = 0; i < base.items.length; i++) {
    final item = base.items[i];
    final isDone = i < answered;
    items.add(
      ChecklistItem(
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
        evidenceRules: item.evidenceRules,
        resultOptions: item.resultOptions,
        issueFields: item.issueFields,
        measurementBands: item.measurementBands,
        scoreBands: item.scoreBands,
        assessment: isDone
            ? Assessment(
                id: 'a-$i',
                itemCode: item.itemCode,
                itemVersionId: item.itemVersionId,
                resultCode: i == 7 ? 'WARN' : (i == 9 ? 'FAIL' : 'PASS'),
                severityCode: null,
                score: 100,
                suggestedResultCode: null,
                suggestedScore: null,
                bandResultCode: null,
                state: 'SAVED',
                clientRevision: 1,
                serverRevision: 1,
                notesEn: null,
                notesAr: null,
                reasonCode: null,
                version: 1,
                issueValues: const [],
                measurements: const [],
                evidence: const [],
              )
            : null,
      ),
    );
  }
  return Checklist(
    job: job,
    pinned: base.pinned,
    categories: base.categories,
    items: items,
    progress: ChecklistProgress(completed: answered, total: items.length),
    serverRevision: base.serverRevision,
    reviewComments: reviewComments,
  );
}

Future<void> _pumpShot(
  WidgetTester tester, {
  required Size size,
  required String golden,
  required Checklist checklist,
  VehiclePhoto? photo = _photoReady,
  bool online = true,
  List<SyncOperation> pendingOps = const [],
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Future<void> Function(WidgetTester)? afterPump,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arStrings : _enStrings);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianChecklistProvider('job-1').overrideWith(
          (ref) async => checklist,
        ),
        vehiclePhotoProvider('job-1').overrideWith((ref) async => photo),
        vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
        enumsProvider('result').overrideWith((ref) async => _results),
        pendingOperationsProvider.overrideWith((ref) async => pendingOps),
        connectivityProvider.overrideWith((ref) => Stream<bool>.value(online)),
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
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const TechnicianJobBoardPage(jobId: 'job-1'),
      ),
    ),
  );

  await tester.pumpAndSettle();
  if (afterPump != null) {
    await afterPump(tester);
    await tester.pumpAndSettle();
  }

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('job_board_390', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390.png',
      checklist: _checklist(answered: 12),
    );
  });

  testWidgets('job_board_390_all_done', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_all_done.png',
      checklist: _checklist(answered: 30),
    );
  });

  testWidgets('job_board_390_readonly', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_readonly.png',
      checklist: _checklist(status: 'PENDING_REVIEW', answered: 30),
    );
  });

  testWidgets('job_board_390_photo_gate', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_photo_gate.png',
      checklist: _checklist(answered: 0),
      photo: null,
    );
  });

  testWidgets('job_board_390_invited', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_invited.png',
      checklist: _checklist(assignmentStatus: 'INVITED', answered: 0),
    );
  });

  testWidgets('job_board_390_invited_decline', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_invited_decline.png',
      checklist: _checklist(assignmentStatus: 'INVITED', answered: 0),
      afterPump: (tester) async {
        await tester.tap(find.byKey(const Key('assignment-decline')));
      },
    );
  });

  testWidgets('job_board_390_comments', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_comments.png',
      checklist: _checklist(
        answered: 12,
        reviewComments: const [
          {
            'authorName': 'Lead Inspector',
            'createdAt': '10:15',
            'body': 'Re-check front brake pad thickness.',
          },
        ],
      ),
    );
  });

  testWidgets('job_board_390_offline', (tester) async {
    final op = SyncOperation(
      id: 'op-1',
      jobId: 'job-1',
      type: 'ASSESSMENT',
      payload: const {},
      state: 'PENDING',
      attempts: 0,
      lastError: null,
      createdAt: DateTime.utc(2026, 12, 1, 10),
    );
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_offline.png',
      checklist: _checklist(answered: 12),
      online: false,
      pendingOps: [op],
    );
  });

  testWidgets('job_board_390_rtl', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_rtl.png',
      checklist: _checklist(answered: 12),
      locale: const Locale('ar'),
    );
  });

  testWidgets('job_board_390_200', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/job_board_390_200.png',
      checklist: _checklist(answered: 12),
      textScale: 2.0,
    );
  });

  testWidgets('job_board_768', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(768, 1024),
      golden: 'goldens/job_board_768.png',
      checklist: _checklist(answered: 12),
    );
  });

  testWidgets('job_board_1024', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(1024, 768),
      golden: 'goldens/job_board_1024.png',
      checklist: _checklist(answered: 12),
    );
  });

  testWidgets('job_board_1440', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(1440, 900),
      golden: 'goldens/job_board_1440.png',
      checklist: _checklist(answered: 12),
    );
  });
}
