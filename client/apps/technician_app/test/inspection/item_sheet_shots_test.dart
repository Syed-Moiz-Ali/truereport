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
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired': 'At least {count} more document is required',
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
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianItemAddVideo': 'إضافة فيديو',
  'technicianItemAddDocument': 'إضافة مستند',
  'technicianItemMorePhotosRequired': 'مطلوب صورة إضافية واحدة على الأقل ({count})',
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

  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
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
        vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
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
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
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

  testWidgets('item_sheet_390_defect', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_defect.png',
      checklist: itemSheetChecklist(
        minPhotos: 2,
        assessment: itemSheetSavedDefectAssessment(),
      ),
      evidence: [_photoEvidence('ev-1')],
    );
  });

  testWidgets('item_sheet_390_more', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_more.png',
      checklist: _checklist(),
      afterOpen: (tester) async {
        await tester.tap(find.byKey(const Key('item-result-more-options')));
      },
    );
  });

  testWidgets('item_sheet_390_evidence', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_evidence.png',
      checklist: _checklist(minPhotos: 2),
      evidence: [_photoEvidence('ev-1')],
    );
  });

  testWidgets('item_sheet_390_evidence_scrolled', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_evidence_scrolled.png',
      checklist: itemSheetChecklist(
        minPhotos: 2,
        assessment: itemSheetSavedDefectAssessment(),
      ),
      evidence: [_photoEvidence('ev-1')],
      afterOpen: (tester) async {
        final scrollable = find.byType(SingleChildScrollView).last;
        await tester.drag(scrollable, const Offset(0, -480));
      },
    );
  });

  testWidgets('item_sheet_390_no_severity', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_no_severity.png',
      checklist: itemSheetChecklist(minPhotos: 2),
      evidence: [_photoEvidence('ev-1')],
      afterOpen: (tester) async {
        await tester.tap(
          find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
        );
        await tester.pumpAndSettle();
        final scrollable = find.byType(SingleChildScrollView).last;
        await tester.drag(scrollable, const Offset(0, -280));
      },
    );
  });

  testWidgets('item_sheet_390_readonly', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_readonly.png',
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

  testWidgets('item_sheet_1440', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(1440, 900),
      golden: 'goldens/item_sheet_1440.png',
      checklist: _checklist(),
    );
  });

  testWidgets('item_sheet_390_error', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_390_error.png',
      checklist: null,
      checklistError: Exception('network'),
    );
  });

  Checklist reportLineChecklist() {
    final base = _checklist();
    final updated = base.items
        .map(
          (item) => item.labelEn == 'Brake lines and hoses'
              ? ChecklistItem(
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
                  allowFreeTextNote: false,
                  noteRequirement: item.noteRequirement,
                  resultOptions: item.resultOptions,
                  scoreBands: item.scoreBands,
                  evidenceRules: item.evidenceRules,
                  issueFields: const [
                    IssueField(
                      fieldCode: 'ISSUE_TYPE',
                      labelEn: 'Issue Type',
                      labelAr: 'نوع العطل',
                      inputType: 'SELECT',
                      optionSetCode: 'ISSUE_TYPE',
                      options: [
                        IssueOption(
                          code: 'WORN',
                          labelEn: 'Worn',
                          labelAr: 'متآكل',
                          sortOrder: 1,
                          labelKey: null,
                          label: 'Worn',
                        ),
                      ],
                      allowedOptionCodes: ['WORN'],
                      required: false,
                      requiredForStatuses: ['ATTENTION_RECOMMENDED', 'DEFECT_FOUND'],
                      minValue: null,
                      maxValue: null,
                      decimalPlaces: 0,
                      unitSetCode: null,
                      dependsOnFieldCode: null,
                      dependsOnValueCode: null,
                      allowMultiple: false,
                      allowFreeText: false,
                      sortOrder: 1,
                    ),
                    IssueField(
                      fieldCode: 'LOCATION',
                      labelEn: 'Location',
                      labelAr: 'الموقع',
                      inputType: 'SELECT',
                      optionSetCode: 'LOCATION',
                      options: [
                        IssueOption(
                          code: 'FRONT_LEFT',
                          labelEn: 'Front Left',
                          labelAr: 'أمامي يسار',
                          sortOrder: 1,
                          labelKey: null,
                          label: 'Front Left',
                        ),
                      ],
                      allowedOptionCodes: ['FRONT_LEFT'],
                      required: false,
                      requiredForStatuses: ['ATTENTION_RECOMMENDED', 'DEFECT_FOUND'],
                      minValue: null,
                      maxValue: null,
                      decimalPlaces: 0,
                      unitSetCode: null,
                      dependsOnFieldCode: null,
                      dependsOnValueCode: null,
                      allowMultiple: false,
                      allowFreeText: false,
                      sortOrder: 2,
                    ),
                    IssueField(
                      fieldCode: 'ACTION',
                      labelEn: 'Recommended Action',
                      labelAr: 'الإجراء الموصى به',
                      inputType: 'SELECT',
                      optionSetCode: 'ACTION',
                      options: [
                        IssueOption(
                          code: 'REPLACE',
                          labelEn: 'Replace',
                          labelAr: 'استبدال',
                          sortOrder: 1,
                          labelKey: null,
                          label: 'Replace',
                        ),
                      ],
                      allowedOptionCodes: ['REPLACE'],
                      required: false,
                      requiredForStatuses: [],
                      minValue: null,
                      maxValue: null,
                      decimalPlaces: 0,
                      unitSetCode: null,
                      dependsOnFieldCode: null,
                      dependsOnValueCode: null,
                      allowMultiple: false,
                      allowFreeText: false,
                      sortOrder: 6,
                    ),
                  ],
                  measurementBands: item.measurementBands,
                  assessment: Assessment(
                    id: 'a-rl',
                    itemCode: item.itemCode,
                    itemVersionId: item.itemVersionId,
                    resultCode: 'DEFECT_FOUND',
                    severityCode: 'MAJOR',
                    score: 45,
                    suggestedResultCode: null,
                    suggestedScore: null,
                    bandResultCode: null,
                    state: 'SAVED',
                    clientRevision: 1,
                    serverRevision: 1,
                    notesEn: null,
                    notesAr: null,
                    reasonCode: null,
                    version: 0,
                    issueValues: const [
                      IssueValue(
                        fieldCode: 'LOCATION',
                        valueIndex: null,
                        optionValueCode: 'FRONT_LEFT',
                        numericValue: null,
                        unitCode: null,
                        textValue: null,
                      ),
                      IssueValue(
                        fieldCode: 'ISSUE_TYPE',
                        valueIndex: null,
                        optionValueCode: 'WORN',
                        numericValue: null,
                        unitCode: null,
                        textValue: null,
                      ),
                      IssueValue(
                        fieldCode: 'ACTION',
                        valueIndex: null,
                        optionValueCode: 'REPLACE',
                        numericValue: null,
                        unitCode: null,
                        textValue: null,
                      ),
                    ],
                    measurements: const [],
                    evidence: const [],
                  ),
                )
              : item,
        )
        .toList(growable: false);
    return Checklist(
      job: base.job,
      pinned: base.pinned,
      categories: base.categories,
      items: updated,
      progress: base.progress,
      serverRevision: base.serverRevision,
    );
  }

  Future<void> scrollToReportLine(WidgetTester tester) async {
    final scrollable = find.byType(SingleChildScrollView).last;
    await tester.drag(scrollable, const Offset(0, -520));
    await tester.pumpAndSettle();
    final target = find.byKey(const Key('item-sheet-report-line'));
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('item_sheet_report_line_390', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_report_line_390.png',
      checklist: reportLineChecklist(),
      evidence: [_photoEvidence('ev-1')],
      afterOpen: scrollToReportLine,
    );
  });

  testWidgets('item_sheet_report_line_1440', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(1440, 900),
      golden: 'goldens/item_sheet_report_line_1440.png',
      checklist: reportLineChecklist(),
      evidence: [_photoEvidence('ev-1')],
      afterOpen: scrollToReportLine,
    );
  });

  testWidgets('item_sheet_report_line_390_rtl', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_report_line_390_rtl.png',
      checklist: reportLineChecklist(),
      evidence: [_photoEvidence('ev-1')],
      locale: const Locale('ar'),
      afterOpen: scrollToReportLine,
    );
  });

  testWidgets('item_sheet_report_line_390_200', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 844),
      golden: 'goldens/item_sheet_report_line_390_200.png',
      checklist: reportLineChecklist(),
      evidence: [_photoEvidence('ev-1')],
      textScale: 2.0,
      afterOpen: scrollToReportLine,
    );
  });
}
