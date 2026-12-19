/// Real-font golden screenshots of Item Decision Sheet (`/jobs/:id/items/:itemCode`)
/// rendered over the dimmed Job Board.
library;

import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/item_sheet_page.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'support/item_sheet_fixture.dart';

const _enStrings = <String, String>{
  'technicianSessionItemOf': 'Item {number} of {total}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianItemMoreOptions': 'More options',
  'technicianItemSkip': 'Skip',
  'technicianItemSaveNext': 'Save & next',
  'save': 'Save',
  'note': 'Note',
  'technicianNotesHint': 'Minimum {count} characters',
  'assessmentRequired': 'Choose a result first',
  'requiredField': 'This field is required.',
  'technicianItemClose': 'Close',
  'technicianItemUseSuggestion': 'Use',
  'technicianItemSavedInline': 'Saved',
  'technicianItemOfflineSaved': 'Saved on this phone. It will sync.',
  'technicianItemScore': 'Score',
  'technicianItemNotesEnglish': 'Notes (English)',
  'technicianItemNotesArabic': 'Notes (Arabic)',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemRequiredCount': '{count} required',
  'technicianItemEvidenceCount': '{have} of {need} required',
  'technicianEvidencePhotoCount': '{count} / {required} photos',
  'technicianEvidenceVideoCount': '{count} / {required} videos',
  'technicianEvidenceDocumentCount': '{count} / {required} documents',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateComplete': 'Complete',
  'technicianEvidenceStateQueued': 'Queued',
  'technicianEvidenceQueued':
      'Saved on this phone. It uploads when you are back online.',
  'rejected': 'Rejected',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired':
      'At least {count} more document is required',
  'technicianIssueDetails': 'Issue details',
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianNotes': 'Notes',
  'technicianNotesCount': '{done}/{required}',
  'technicianReportLine': 'Report line',
  'technicianReportLineHint': 'This is what the customer report will show.',
  'technicianSegmentIssueType': 'Issue type',
  'technicianSegmentLocation': 'Location',
  'technicianSegmentComponent': 'Component',
  'technicianSegmentCondition': 'Condition',
  'technicianSegmentCause': 'Cause',
  'technicianSegmentAction': 'Action',
  'technicianSegmentUrgency': 'Urgency',
  'technicianSegmentDtcCount': 'DTC count',
  'technicianSegmentDtcCode': 'DTC code',
  'technicianResult': 'Result',
  'notChecked': 'Not checked',
  'technicianIssueFieldRequired': 'Select a result and required fields.',
  'technicianSessionEvidenceRequired': 'Add required evidence.',
  'technicianMeasurement': 'Measurement',
  'technicianMeasurementRequired': 'Measurement required',
  'technicianScoreHint': '{min}–{max}',
  'technicianScoreOutOfRange': 'Score must be {min}–{max}',
  'technicianSuggestedResult': 'Suggested',
  'technicianItemNotFoundTitle': 'Item not found',
  'technicianItemNotFound': 'This checklist item could not be found.',
  'technicianItemLoadFailed': 'Could not load item.',
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianJobSections': 'Sections',
  'technicianJobOpenNextItem': 'Open next · {item}',
  'technicianJobJumpNext': 'Jump to next',
  'technicianJobReviewSignOff': 'Review & sign off',
  'technicianJobViewSummary': 'View summary',
  'technicianJobSummary': 'Summary',
  'technicianJobEmptySection': 'No items in this section.',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'error': 'Error',
  'retryAction': 'Retry',
  'cancel': 'Cancel',
  'resultNoIssue': 'No issue observed',
  'resultAttention': 'Attention recommended',
  'resultDefect': 'Defect found',
  'resultNa': 'Not applicable',
};

const _arStrings = <String, String>{
  'technicianSessionItemOf': 'العنصر {number} من {total}',
  'technicianSafetyCritical': 'حرج للسلامة',
  'technicianItemMoreOptions': 'خيارات إضافية',
  'technicianItemSkip': 'تخطي',
  'technicianItemSaveNext': 'حفظ والتالي',
  'technicianItemClose': 'إغلاق',
  'technicianItemUseSuggestion': 'استخدام',
  'technicianItemSavedInline': 'تم الحفظ',
  'technicianItemOfflineSaved': 'تم الحفظ على هذا الهاتف. ستتم المزامنة.',
  'technicianItemScore': 'الدرجة',
  'technicianItemNotesEnglish': 'ملاحظات (الإنجليزية)',
  'technicianItemNotesArabic': 'ملاحظات (العربية)',
  'technicianItemEvidenceTitle': 'الصور والفيديو',
  'technicianItemRequiredCount': '{count} مطلوب',
  'technicianItemEvidenceCount': '{have} من {need} مطلوب',
  'technicianEvidencePhotoCount': '{count} / {required} صور',
  'technicianEvidenceVideoCount': '{count} / {required} فيديو',
  'technicianEvidenceDocumentCount': '{count} / {required} مستندات',
  'technicianEvidenceStateRequired': 'مطلوب',
  'technicianEvidenceStateComplete': 'مكتمل',
  'technicianEvidenceStateQueued': 'في الانتظار',
  'technicianEvidenceQueued': 'محفوظ على هذا الهاتف. سيُرفع عندما تعود متصلاً.',
  'rejected': 'مرفوض',
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianItemAddVideo': 'إضافة فيديو',
  'technicianItemAddDocument': 'إضافة مستند',
  'technicianItemMorePhotosRequired':
      'مطلوب صورة إضافية واحدة على الأقل ({count})',
  'technicianItemMoreVideosRequired': 'مطلوب فيديو إضافي ({count})',
  'technicianItemMoreDocsRequired': 'مطلوب مستند إضافي ({count})',
  'technicianIssueDetails': 'تفاصيل الملاحظة',
  'technicianPhoto': 'صورة',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
  'technicianNotes': 'ملاحظات',
  'technicianNotesCount': '{done}/{required}',
  'technicianReportLine': 'سطر التقرير',
  'technicianReportLineHint': 'هذا ما سيظهر في تقرير العميل.',
  'technicianSegmentIssueType': 'نوع العطل',
  'technicianSegmentLocation': 'الموقع',
  'technicianSegmentComponent': 'الجزء',
  'technicianSegmentCondition': 'الحالة',
  'technicianSegmentCause': 'السبب',
  'technicianSegmentAction': 'الإجراء',
  'technicianSegmentUrgency': 'الأولوية',
  'technicianSegmentDtcCount': 'عدد رموز الأعطال',
  'technicianSegmentDtcCode': 'رمز العطل',
  'technicianResult': 'النتيجة',
  'notChecked': 'غير مفحوص',
  'technicianIssueFieldRequired': 'اختر النتيجة والحقول المطلوبة.',
  'technicianSessionEvidenceRequired': 'أضف الأدلة المطلوبة.',
  'technicianMeasurement': 'القياس',
  'technicianMeasurementRequired': 'القياس مطلوب',
  'technicianScoreHint': '{min}–{max}',
  'technicianScoreOutOfRange': 'يجب أن تكون الدرجة بين {min} و{max}',
  'technicianSuggestedResult': 'مقترح',
  'technicianItemNotFoundTitle': 'العنصر غير موجود',
  'technicianItemNotFound': 'تعذر العثور على عنصر الفحص.',
  'technicianItemLoadFailed': 'تعذر تحميل العنصر.',
  'technicianDeleteEvidence': 'حذف الدليل',
  'technicianJobSections': 'الأقسام',
  'technicianJobOpenNextItem': 'التالي · {item}',
  'technicianJobJumpNext': 'الانتقال إلى التالي',
  'technicianJobReviewSignOff': 'المراجعة والاعتماد',
  'technicianJobViewSummary': 'عرض الملخص',
  'technicianJobSummary': 'الملخص',
  'technicianJobEmptySection': 'لا توجد عناصر في هذا القسم.',
  'technicianJobLoading': 'جارٍ تحميل الفحص...',
  'technicianBayItemsOf': '{done} من {total}',
  'technicianBayNext': 'التالي',
  'error': 'خطأ',
  'retryAction': 'إعادة المحاولة',
  'cancel': 'إلغاء',
  'resultNoIssue': 'لا توجد مشكلة',
  'resultAttention': 'يوصى بالانتباه',
  'resultDefect': 'تم العثور على عيب',
  'resultNa': 'غير منطبق',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(
    code: 'NO_ISSUE_OBSERVED',
    labelKey: 'resultNoIssue',
    tone: 'success',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'ATTENTION_RECOMMENDED',
    labelKey: 'resultAttention',
    tone: 'warning',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'DEFECT_FOUND',
    labelKey: 'resultDefect',
    tone: 'danger',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(
    code: 'NOT_APPLICABLE',
    labelKey: 'resultNa',
    tone: 'neutral',
    selectable: true,
    order: 4,
  ),
];

Checklist _checklist({
  String status = 'IN_PROGRESS',
  Assessment? assessment,
  int minPhotos = 0,
}) => itemSheetChecklist(
  status: status,
  assessment: assessment,
  minPhotos: minPhotos,
);

Evidence _photoEvidence(String id) => Evidence(
  id: id,
  jobId: 'job-1',
  itemCode: 'BRAKE_PADS',
  type: 'PHOTO',
  status: 'RECEIVED',
  mime: 'image/jpeg',
  bytes: 1200,
  sha256: 'sha-$id',
  capturedAt: '2026-12-01T09:10:00Z',
  captureSource: 'CAMERA',
  deviceId: 'dev-1',
  width: 800,
  height: 600,
  durationMs: null,
  captionEn: null,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-12-01T09:10:00Z',
);

class _ShotFakeApi implements TechnicianApi {
  @override
  Future<List<int>> evidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
  ) async => const <int>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpShot(
  WidgetTester tester, {
  required Size size,
  required String golden,
  required Checklist? checklist,
  List<Evidence> evidence = const [],
  Object? checklistError,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Future<void> Function(WidgetTester)? afterOpen,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arStrings : _enStrings);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  final targetCode =
      checklist?.items
          .where((i) => i.labelEn == 'Brake lines and hoses')
          .firstOrNull
          ?.itemCode ??
      'BRAKES_PADS';
  final router = GoRouter(
    initialLocation: '/jobs/job-1',
    routes: [
      GoRoute(
        path: '/jobs/:id',
        builder: (_, state) =>
            TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'items/:itemCode',
            pageBuilder: (_, state) => CustomTransitionPage<void>(
              opaque: false,
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              transitionsBuilder: (_, _, _, child) => child,
              child: ItemSheetPage(
                jobId: state.pathParameters['id']!,
                itemCode: state.pathParameters['itemCode']!,
              ),
            ),
          ),
        ],
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianApiProvider.overrideWithValue(_ShotFakeApi()),
        technicianChecklistProvider('job-1').overrideWith((ref) async {
          if (checklistError != null) throw checklistError;
          return checklist!;
        }),
        vehiclePhotoProvider('job-1').overrideWith(
          (ref) async => const VehiclePhoto(
            id: 'vp-1',
            status: 'READY',
            mime: 'image/jpeg',
            bytes: 1200,
            sha256: 'abc',
            capturedAt: '2026-12-01T09:00:00Z',
          ),
        ),
        vehiclePhotoContentProvider('job-1')
            .overrideWith((ref) async => <int>[]),
        technicianEvidenceListProvider.overrideWith(
          (ref, arg) async => evidence,
        ),
        enumsProvider('result').overrideWith((ref) async => _results),
        enumsProvider('evidence-type').overrideWith((ref) async => const []),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: locale,
        routerConfig: router,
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
      ),
    ),
  );

  await tester.pumpAndSettle();
  router.push('/jobs/job-1/items/${Uri.encodeComponent(targetCode)}');
  await tester.pumpAndSettle();

  if (afterOpen != null) {
    await afterOpen(tester);
    await tester.pumpAndSettle();
  }

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('item_sheet_390', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390.png',
      checklist: _checklist(),
    );
  });

  testWidgets('item_sheet_390_rtl', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_rtl.png',
      checklist: _checklist(),
      locale: const Locale('ar'),
    );
  });

  testWidgets('item_sheet_390_200', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_200.png',
      checklist: _checklist(),
      textScale: 2.0,
    );
  });

  testWidgets('item_sheet_768', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(768, 1024),
      golden: 'goldens/item_sheet_768.png',
      checklist: _checklist(),
    );
  });

  testWidgets('item_sheet_1024', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(1024, 768),
      golden: 'goldens/item_sheet_1024.png',
      checklist: _checklist(),
    );
  });

  testWidgets('item_issue', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_issue.png',
      checklist: itemSheetChecklist(
        minPhotos: 2,
        assessment: itemSheetSavedDefectAssessment(),
      ),
      evidence: [_photoEvidence('ev-1'), _photoEvidence('ev-2')],
      afterOpen: (tester) async {
        await tester.ensureVisible(find.text('Major').first);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('item_measurement', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_measurement.png',
      checklist: itemSheetChecklist(minPhotos: 2),
      evidence: [_photoEvidence('ev-1')],
      afterOpen: (tester) async {
        await tester.tap(
          find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('item-measurement-single')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('item-measurement-single')),
          '2',
        );
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('item_evidence_required', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_evidence_required.png',
      checklist: itemSheetChecklist(
        minPhotos: 2,
        assessment: itemSheetSavedDefectAssessment(),
      ),
      afterOpen: (tester) async {
        await tester.ensureVisible(
          find.byKey(const Key('item-evidence-add-photo')),
        );
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('item_read_only', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_read_only.png',
      checklist: _checklist(
        status: 'PENDING_REVIEW',
        assessment: const Assessment(
          id: 'a-1',
          itemCode: 'AC_COOLING',
          itemVersionId: 'iv-1',
          resultCode: 'DEFECT_FOUND',
          severityCode: 'MAJOR',
          score: 30,
          suggestedResultCode: null,
          suggestedScore: null,
          bandResultCode: null,
          state: 'SAVED',
          clientRevision: 1,
          serverRevision: 1,
          notesEn: 'Cracked outer hose jacket.',
          notesAr: null,
          reasonCode: null,
          version: 1,
          issueValues: [
            IssueValue(
              fieldCode: 'SEVERITY',
              valueIndex: null,
              optionValueCode: 'MAJOR',
              numericValue: null,
              unitCode: null,
              textValue: null,
            ),
          ],
          measurements: [],
          evidence: [],
        ),
      ),
      evidence: [_photoEvidence('ev-1')],
    );
  });

  testWidgets('item_error', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_error.png',
      checklist: null,
      checklistError: Exception('network'),
    );
  });
}
