import 'dart:async';

import 'package:core/core.dart';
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
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/item_result_section.dart';
import 'package:technician_app/src/features/inspection/item_sheet_frame.dart';
import 'package:technician_app/src/features/inspection/item_sheet_page.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;
import 'support/item_sheet_fixture.dart';

const _bundle = <String, String>{
  'technicianSessionItemOf': 'Item {number} of {total}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianItemMoreOptions': 'More options',
  'technicianItemSkip': 'Skip',
  'reason': 'Reason',
  'commonReasonRequired': 'A reason is required.',
  'technicianItemSaveNext': 'Save & next',
  'technicianItemClose': 'Close',
  'technicianItemUseSuggestion': 'Use',
  'technicianItemSavedInline': 'Saved',
  'technicianItemOfflineSaved': 'Saved on this phone. It will sync.',
  'save': 'Save',
  'note': 'Note',
  'technicianItemHowToCheck': 'HOW TO CHECK',
  'technicianItemPassCriteria': 'PASS CRITERIA',
  'technicianEnterReading': 'Enter reading',
  'technicianChooseResultOrReading': 'Choose a result or enter a reading',
  'technicianNotesHint': 'Minimum {count} characters',
  'assessmentRequired': 'Choose a result first',
  'requiredField': 'This field is required.',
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
  'blocked': 'Blocked',
  'notChecked': 'Not checked',
  'technicianIssueFieldRequired': 'Select a result and required fields.',
  'technicianSessionEvidenceRequired': 'Add required evidence.',
  'technicianMeasurement': 'Measurement',
  'technicianMeasurementRequired': 'Measurement required',
  'technicianScoreHint': '{min}–{max}',
  'technicianScoreOutOfRange': 'Score must be {min}–{max}',
  'technicianScoreOverride': 'Score override',
  'technicianSuggestedResult': 'Suggested',
  'technicianItemNotFoundTitle': 'Item not found',
  'technicianItemNotFound': 'This checklist item could not be found.',
  'technicianItemLoadFailed': 'Could not load item.',
  'technicianEvidenceStateUploading': 'Uploading',
  'technicianEvidenceStateQueued': 'Queued',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateComplete': 'Complete',
  'technicianEvidenceQueued':
      'Saved on this phone. It uploads when you are back online.',
  'rejected': 'Rejected',
  'technicianEvidencePhotoCount': '{count} / {required} photos',
  'technicianEvidenceVideoCount': '{count} / {required} videos',
  'technicianEvidenceDocumentCount': '{count} / {required} documents',
  'technicianEvidenceStateCapturing': 'Capturing',
  'technicianEvidenceUploading': 'Uploading {type}',
  'technicianEvidenceFailed': 'Upload failed',
  'technicianRetryUpload': 'Retry upload',
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianDeleteEvidenceBody': 'Remove this evidence?',
  'technicianEvidence': 'Evidence',
  'technicianPhotoGuide': 'Use the camera at 640 x 480 or larger.',
  'technicianVideoWindow': '5–10.5 seconds, up to 15 MB',
  'technicianDocumentGuide': 'PDF, JPEG, PNG, HEIC, HEIF or WebP, up to 20 MB.',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceRecordVideo': 'Record video',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'technicianEvidenceChooseFile': 'Choose file',
  'technicianMarkDamage': 'Mark damage on this photo?',
  'technicianMarkDamageAction': 'Mark damage',
  'technicianKeepAsIs': 'Keep as is',
  'technicianMarkPhotoTitle': 'Mark the photo',
  'technicianMarkPhotoHint': 'Draw on the photo to show the defect',
  'technicianMarkPhotoAction': 'Mark photo',
  'technicianMarkPhotoDone': 'Marked',
  'technicianMarkPhotoRedo': 'Re-mark',
  'technicianMarkupColorRed': 'Red',
  'technicianMarkupColorAmber': 'Amber',
  'technicianMarkupColorWhite': 'White',
  'technicianMarkupLoading': 'Loading photo...',
  'technicianMarkupCircle': 'Circle',
  'technicianMarkupPen': 'Pen',
  'technicianMarkupSave': 'Save marked photo',
  'technicianMarkupEmpty': 'Draw on the photo first',
  'technicianUndo': 'Undo',
  'technicianClear': 'Clear',
  'technicianVideoPlay': 'Play',
  'technicianVideoPause': 'Pause',
  'technicianAttachedDocument': 'Attached document',
  'retry': 'Retry',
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
  'delete': 'Delete',
  'button.cancel': 'Cancel',
  'button.discard': 'Discard',
  'technicianSaveAndFinish': 'Save & finish',
  'commonYes': 'Yes',
  'commonNo': 'No',
  'resultNoIssue': 'No issue observed',
  'resultAttention': 'Attention recommended',
  'resultDefect': 'Defect found',
  'resultNa': 'Not applicable',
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

class _FakeApi implements TechnicianApi {
  _FakeApi({this.failSaveWithNetwork = false, this.saveCompleter});

  final bool failSaveWithNetwork;
  final Completer<void>? saveCompleter;
  final List<({String itemCode, AssessmentRequest request})> saves = [];
  final List<String> deletes = [];

  @override
  Future<Assessment> saveAssessment(
    String jobId,
    String itemCode,
    AssessmentRequest request, {
    String? idempotencyKey,
  }) async {
    saves.add((itemCode: itemCode, request: request));
    if (saveCompleter != null) {
      await saveCompleter!.future;
    }
    if (failSaveWithNetwork) {
      throw const AppFailure(code: 'NETWORK', messageKey: 'error.network');
    }
    return Assessment(
      id: 'a-1',
      itemCode: itemCode,
      itemVersionId: 'iv-1',
      resultCode: request.resultCode,
      severityCode: request.severityCode,
      score: request.score,
      suggestedResultCode: null,
      suggestedScore: null,
      bandResultCode: null,
      state: 'SAVED',
      clientRevision: request.clientRevision,
      serverRevision: 1,
      notesEn: request.notesEn,
      notesAr: request.notesAr,
      reasonCode: null,
      version: request.baseVersion + 1,
      issueValues: request.issueValues,
      measurements: request.measurements,
      evidence: const [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCapture implements EvidenceCaptureService {
  _FakeCapture();

  final List<EvidenceSource> photoSources = [];
  final List<EvidenceSource> videoSources = [];
  int documentPicks = 0;

  @override
  Future<CapturedEvidence?> capturePhoto({
    EvidenceSource source = EvidenceSource.camera,
  }) async {
    photoSources.add(source);
    return null;
  }

  @override
  Future<CapturedEvidence?> recordVideo({
    bool capturePoster = true,
    Iterable<String> existingSha256 = const [],
    EvidenceSource source = EvidenceSource.camera,
  }) async {
    videoSources.add(source);
    return null;
  }

  @override
  Future<CapturedEvidence?> pickDocument() async {
    documentPicks += 1;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Checklist _buildChecklist({
  String status = 'IN_PROGRESS',
  List<ChecklistItem>? customItems,
  String? jobId,
  List<ChecklistStage> stages = const [],
}) {
  final base = fixtures.checklist(completed: 1);
  final j = base.job;
  final job = JobSummary(
    id: jobId ?? j.id,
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
    completedItems: 1,
    totalItems: (customItems ?? base.items).length,
    version: j.version,
  );
  return Checklist(
    job: job,
    pinned: base.pinned,
    categories: base.categories,
    items: customItems ?? base.items,
    progress: ChecklistProgress(
      completed: 1,
      total: (customItems ?? base.items).length,
    ),
    serverRevision: base.serverRevision,
    stages: stages,
  );
}

ChecklistItem _richItem({
  String code = 'item-1',
  int sortOrder = 1,
  String? categoryCode,
  bool allowFreeTextNote = false,
  bool safetyCritical = true,
  int minNotes = 0,
  int minPhotos = 0,
  String? requiredEvidenceType,
  List<MeasurementBand> measurementBands = const [],
  List<ScoreBand> scoreBands = const [],
  List<IssueField> issueFields = const [],
  List<String> resultOptions = const [
    'NO_ISSUE_OBSERVED',
    'ATTENTION_RECOMMENDED',
    'DEFECT_FOUND',
    'NOT_APPLICABLE',
  ],
  Assessment? assessment,
  String? stageCode,
  List<String> reasonCodes = const [],
}) {
  return ChecklistItem(
    itemCode: code,
    itemVersionId: 'iv-$code',
    categoryCode: categoryCode ?? fixtures.inspectionCategories().first.code,
    sortOrder: sortOrder,
    labelEn: 'Brake pads',
    labelAr: 'تيل الفرامل',
    instructionEn: 'Check pad thickness.',
    instructionAr: 'افحص سمك التيل.',
    standardSpecEn: '>= 4 mm',
    standardSpecAr: '>= 4 مم',
    measurementUnit: measurementBands.isNotEmpty ? 'mm' : null,
    sensorTool: null,
    safetyCritical: safetyCritical,
    multiPoint: false,
    multiPointIndexes: const [],
    allowFreeTextNote: allowFreeTextNote,
    noteRequirement: minNotes > 0 ? 'REQUIRED' : 'OPTIONAL',
    evidenceRules: [
      // Published DEFECT rule (enforced exactly, FIX.3/D-FF-03): seeded-style
      // 2 photos / 1 video unless a caller overrides the photo minimum.
      EvidenceRule(
        resultCode: 'DEFECT_FOUND',
        minPhotos: minPhotos == 0 ? 2 : minPhotos,
        minVideos: 1,
        minNotesChars: minNotes,
        requiredEvidenceType: requiredEvidenceType,
      ),
    ],
    resultOptions: resultOptions,
    issueFields: issueFields,
    measurementBands: measurementBands,
    scoreBands: scoreBands,
    assessment: assessment,
    stageCode: stageCode,
    reasonCodes: reasonCodes,
  );
}

Evidence _evidence(String type, String id, {String itemCode = 'item-1'}) =>
    Evidence(
      id: id,
      jobId: 'job-1',
      itemCode: itemCode,
      type: type,
      status: 'RECEIVED',
      mime: type == 'PHOTO' ? 'image/jpeg' : 'video/mp4',
      bytes: 100,
      sha256: 'sha-$id',
      capturedAt: '2026-12-01T09:00:00Z',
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
      createdAt: '2026-12-01T09:00:00Z',
    );

Widget _mountRoute({
  required Checklist? checklist,
  String initialLocation = '/jobs/job-1/items/item-1',
  bool includeBoardRoute = true,
  _FakeApi? api,
  _FakeCapture? capture,
  List<Evidence> evidence = const [],
  Object? checklistError,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  GoRouter? existingRouter,
  OfflineStore? store,
}) {
  final offlineStore =
      store ??
      OfflineStore(
        OfflineDatabase(NativeDatabase.memory()),
        strictScope: false,
      );
  final fakeApi = api ?? _FakeApi();
  final router =
      existingRouter ??
      GoRouter(
        initialLocation: initialLocation,
        routes: [
          GoRoute(
            path: '/jobs/:id',
            builder: (_, state) =>
                TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
            routes: includeBoardRoute
                ? [
                    GoRoute(
                      path: 'items/:itemCode',
                      pageBuilder: (_, state) => CustomTransitionPage<void>(
                        opaque: false,
                        transitionsBuilder: (_, _, _, child) => child,
                        child: ItemSheetPage(
                          jobId: state.pathParameters['id']!,
                          itemCode: state.pathParameters['itemCode']!,
                        ),
                      ),
                    ),
                  ]
                : const [],
          ),
          if (!includeBoardRoute)
            GoRoute(
              path: '/jobs/:id/items/:itemCode',
              pageBuilder: (_, state) => CustomTransitionPage<void>(
                opaque: false,
                transitionsBuilder: (_, _, _, child) => child,
                child: ItemSheetPage(
                  jobId: state.pathParameters['id']!,
                  itemCode: state.pathParameters['itemCode']!,
                ),
              ),
            ),
        ],
      );

  return ProviderScope(
    overrides: [
      offlineStoreProvider.overrideWithValue(offlineStore),
      technicianApiProvider.overrideWithValue(fakeApi),
      evidenceCaptureServiceProvider.overrideWithValue(
        capture ?? _FakeCapture(),
      ),
      technicianChecklistProvider('job-1').overrideWith((ref) async {
        if (checklistError != null) throw checklistError;
        return checklist!;
      }),
      vehiclePhotoProvider('job-1').overrideWith(
        (ref) async => const VehiclePhoto(
          id: 'vp-1',
          status: 'READY',
          mime: 'image/jpeg',
          bytes: 100,
          sha256: 'abc',
          capturedAt: '2026-12-01T09:00:00Z',
        ),
      ),
      vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
      technicianEvidenceListProvider.overrideWith((ref, arg) async => evidence),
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
  );
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    setRemoteEnglish(_bundle);
  });

  testWidgets('sheet renders over real board and close returns to board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final item1 = _richItem(code: 'item-1', sortOrder: 1);
    final item2 = _richItem(code: 'item-2', sortOrder: 2);
    final checklist = _buildChecklist(customItems: [item1, item2]);

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, initialLocation: '/jobs/job-1'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();

    expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
    expect(find.byType(ItemSheetPage), findsOneWidget);
    expect(find.byType(ItemSheetFrame), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetPage), findsNothing);
    expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
  });

  testWidgets('cold deep link close falls back to /jobs/:id', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final item1 = _richItem(code: 'item-1', sortOrder: 1);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        initialLocation: '/jobs/job-1/items/item-1',
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetPage), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
  });

  testWidgets(
    'More options expands extra codes, never auto-selects, and Use applies suggestion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final item1 = _richItem(
        code: 'item-1',
        measurementBands: const [
          MeasurementBand(
            fieldCode: 'MEASUREMENT',
            unitCode: 'mm',
            direction: 'LOWER_IS_WORSE',
            minValue: 0,
            maxValue: 3,
            resultCode: 'DEFECT_FOUND',
            defaultScore: 30,
            labelEn: 'Low',
            labelAr: 'منخفض',
          ),
        ],
        scoreBands: const [
          ScoreBand(
            resultCode: 'DEFECT_FOUND',
            minScore: 0,
            maxScore: 50,
            defaultScore: 30,
            criteriaEn: 'Defect',
            criteriaAr: 'عيب',
          ),
        ],
      );
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(checklist: checklist, includeBoardRoute: false),
      );
      await tester.pumpAndSettle();

      // More options expands NOT_APPLICABLE.
      expect(find.text('Not applicable'), findsNothing);
      await tester.tap(find.byKey(const Key('item-result-more-options')));
      await tester.pumpAndSettle();
      expect(find.text('Not applicable'), findsOneWidget);

      // Enter measurement -> suggestion note appears, result NOT auto-selected.
      await tester.enterText(
        find.byKey(const Key('item-measurement-single')),
        '2',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('item-sheet-suggestion-note')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('item-score-field')), findsNothing);

      // Tap Use -> selects DEFECT_FOUND and shows score band field.
      await tester.tap(find.byKey(const Key('item-sheet-use-suggestion')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('item-score-field')), findsOneWidget);
    },
  );

  testWidgets(
    'Save & next advances; last item closes; Skip persists NOT_CHECKED',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final api = _FakeApi();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final item1 = _richItem(
        code: 'item-1',
        sortOrder: 1,
        safetyCritical: false,
      );
      final item2 = _richItem(code: 'item-2', sortOrder: 2);
      final checklist = _buildChecklist(customItems: [item1, item2]);

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          initialLocation: '/jobs/job-1',
          api: api,
          evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('job-board-primary')));
      await tester.pumpAndSettle();

      // T-01: Skip on item-1 persists SKIPPED_TEMP through the ordinary save
      // path, then advances to item-2.
      await tester.tap(find.byKey(const Key('item-sheet-skip')));
      await tester.pumpAndSettle();
      expect(api.saves, hasLength(1));
      expect(api.saves.single.request.resultCode, 'NOT_CHECKED');
      expect(find.text('Brake pads'), findsWidgets);

      // Save & next on last item (item-2) saves and closes back to board.
      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
      );
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('item-sheet-primary')));
      await tester.pump();
      await tester.pumpAndSettle();

      final err = find.descendant(
        of: find.byKey(const Key('item-sheet-error-note')),
        matching: find.byType(Text),
      );
      expect(err, findsNothing);
      expect(api.saves, hasLength(greaterThanOrEqualTo(2)));
      expect(api.saves.first.request.resultCode, 'NOT_CHECKED');
      expect(find.byType(ItemSheetPage), findsNothing);
      expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
    },
  );

  testWidgets('offline save queues locally and shows inline offline message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final api = _FakeApi(failSaveWithNetwork: true);
    final item1 = _richItem(code: 'item-1', minPhotos: 1);
    final item2 = _richItem(code: 'item-2', sortOrder: 2);
    final checklist = _buildChecklist(customItems: [item1, item2]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-sheet-saved-note')), findsOneWidget);
    expect(find.text('Saved on this phone. It will sync.'), findsOneWidget);
  });

  testWidgets('read-only shows saved values and Close only', (tester) async {
    final item1 = _richItem(
      code: 'item-1',
      assessment: const Assessment(
        id: 'a-1',
        itemCode: 'item-1',
        itemVersionId: 'iv-item-1',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MAJOR',
        score: 40,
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
        issueValues: [],
        measurements: [],
        evidence: [],
        reportLine: 'Front Left \u2014 Brake Pad \u2014 Worn.',
      ),
    );
    final checklist = _buildChecklist(
      status: 'PENDING_REVIEW',
      customItems: [item1],
    );

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, includeBoardRoute: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Save & next'), findsNothing);
    expect(find.text('Skip'), findsNothing);
    expect(find.byKey(const Key('item-sheet-report-line')), findsOneWidget);
    expect(
      find.text('Front Left \u2014 Brake Pad \u2014 Worn.'),
      findsOneWidget,
    );
    expect(find.text('40'), findsOneWidget);
  });

  testWidgets('error and not-found render inside ItemSheetFrame with Close', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mountRoute(
        checklist: null,
        checklistError: Exception('fail'),
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetFrame), findsOneWidget);
    expect(find.byType(TorqueError), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('RTL and 200% text scale render without overflow', (
    tester,
  ) async {
    final item1 = _richItem(code: 'item-1');
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        locale: const Locale('ar'),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetFrame), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  void expectChipSelected(WidgetTester tester, String code, bool expected) {
    final chip = find.byKey(
      ValueKey<String>('issue-chip-SEVERITY-single-$code'),
    );
    expect(chip, findsOneWidget);
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: chip,
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.selected != null,
            ),
          )
          .first,
    );
    expect(semantics.properties.selected, expected);
    final container = tester.widget<Container>(
      find
          .descendant(
            of: chip,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).border != null,
            ),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(border.top.width, expected ? 2.0 : 1.0);
    expect(
      find.descendant(of: chip, matching: find.byIcon(Icons.check)),
      expected ? findsOneWidget : findsNothing,
    );
  }

  testWidgets(
    'saved Major severity selects chip, shows pill, and saves severityCode',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _FakeApi();
      final checklist = itemSheetChecklist(
        assessment: itemSheetSavedDefectAssessment(
          severityCode: 'MAJOR',
          issueValues: const [],
        ),
      );
      final targetCode = checklist.items
          .firstWhere((i) => i.categoryCode == 'BRAKES')
          .itemCode;

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          initialLocation: '/jobs/job-1/items/$targetCode',
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1', itemCode: targetCode),
            _evidence('PHOTO', 'ev-2', itemCode: targetCode),
            _evidence('VIDEO', 'ev-3', itemCode: targetCode),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TorqueStatusChip, 'Major'), findsOneWidget);
      expectChipSelected(tester, 'MAJOR', true);
      expectChipSelected(tester, 'SAFETY_CRITICAL', false);

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('item-measurement-single')),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('item-measurement-single')),
        '2',
      );
      await tester.tap(find.byKey(const Key('item-sheet-primary')));
      await tester.pumpAndSettle();

      final err = find.descendant(
        of: find.byKey(const Key('item-sheet-error-note')),
        matching: find.byType(Text),
      );
      expect(err, findsNothing);
      expect(api.saves, isNotEmpty);
      expect(api.saves.last.request.severityCode, 'MAJOR');
    },
  );

  testWidgets(
    'saved normalized severity (mod_major) maps to MAJOR chip and pill',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final checklist = itemSheetChecklist(
        assessment: itemSheetSavedDefectAssessment(
          severityCode: 'mod_major',
          issueValues: const [],
        ),
      );
      final targetCode = checklist.items
          .firstWhere((i) => i.categoryCode == 'BRAKES')
          .itemCode;

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          initialLocation: '/jobs/job-1/items/$targetCode',
          includeBoardRoute: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TorqueStatusChip, 'Major'), findsOneWidget);
      expectChipSelected(tester, 'MAJOR', true);
    },
  );

  testWidgets(
    'fresh Defect, 3-option field: no pill, no chip; tap Major -> chip + pill + saves MAJOR',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _FakeApi();
      final checklist = itemSheetChecklist();
      final targetCode = checklist.items
          .firstWhere((i) => i.categoryCode == 'BRAKES')
          .itemCode;

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          initialLocation: '/jobs/job-1/items/$targetCode',
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1', itemCode: targetCode),
            _evidence('PHOTO', 'ev-2', itemCode: targetCode),
            _evidence('VIDEO', 'ev-3', itemCode: targetCode),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
          matching: find.byType(TorqueStatusChip),
        ),
        findsNothing,
      );
      expectChipSelected(tester, 'MAJOR', false);
      expectChipSelected(tester, 'SAFETY_CRITICAL', false);

      final majorChip = find.byKey(
        const ValueKey<String>('issue-chip-SEVERITY-single-MAJOR'),
      );
      await tester.ensureVisible(majorChip);
      await tester.tap(majorChip);
      await tester.pumpAndSettle();

      expectChipSelected(tester, 'MAJOR', true);
      expect(find.widgetWithText(TorqueStatusChip, 'Major'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('item-measurement-single')),
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('item-measurement-single')),
        '2',
      );
      await tester.tap(find.byKey(const Key('item-sheet-primary')));
      await tester.pumpAndSettle();

      final err = find.descendant(
        of: find.byKey(const Key('item-sheet-error-note')),
        matching: find.byType(Text),
      );
      expect(err, findsNothing);
      expect(api.saves, isNotEmpty);
      expect(api.saves.last.request.severityCode, 'MAJOR');
    },
  );

  testWidgets(
    'unmatched saved severity code leaves field empty, shows no pill, and blocks save',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _FakeApi();
      final checklist = itemSheetChecklist(
        assessment: itemSheetSavedDefectAssessment(
          severityCode: 'UNKNOWN_SEV',
          issueValues: const [],
        ),
      );
      final targetCode = checklist.items
          .firstWhere((i) => i.categoryCode == 'BRAKES')
          .itemCode;

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          initialLocation: '/jobs/job-1/items/$targetCode',
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1', itemCode: targetCode),
            _evidence('VIDEO', 'ev-2', itemCode: targetCode),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(TorqueStatusChip, 'UNKNOWN_SEV'),
        findsNothing,
      );
      expect(find.widgetWithText(TorqueStatusChip, 'Major'), findsNothing);
      expectChipSelected(tester, 'MAJOR', false);
      expectChipSelected(tester, 'SAFETY_CRITICAL', false);

      // Primary is disabled while a required severity is missing; the
      // reason surfaces in the validation line above it.
      expect(
        find.byKey(const Key('item-sheet-validation-line')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('item-sheet-primary')));
      await tester.pumpAndSettle();

      expect(api.saves, isEmpty);
    },
  );

  testWidgets(
    'fresh Defect with 1 default severity selects chip and sends severityCode',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _FakeApi();
      const sevField = IssueField(
        fieldCode: 'SEVERITY',
        labelEn: 'Severity',
        labelAr: 'الشدة',
        inputType: 'SELECT',
        optionSetCode: null,
        allowedOptionCodes: [],
        required: false,
        requiredForStatuses: ['DEFECT_FOUND'],
        minValue: null,
        maxValue: null,
        decimalPlaces: null,
        unitSetCode: null,
        dependsOnFieldCode: null,
        dependsOnValueCode: null,
        allowMultiple: false,
        allowFreeText: false,
        sortOrder: 1,
        options: [
          IssueOption(
            code: 'MAJOR',
            labelEn: 'Major',
            labelAr: 'كبير',
            sortOrder: 1,
          ),
        ],
      );
      final item1 = _richItem(code: 'item-1', issueFields: const [sevField]);
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1'),
            _evidence('PHOTO', 'ev-2'),
            _evidence('VIDEO', 'ev-3'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TorqueStatusChip, 'Major'), findsOneWidget);
      expectChipSelected(tester, 'MAJOR', true);
      expect(api.saves, hasLength(1));
      expect(api.saves.first.request.severityCode, 'MAJOR');
    },
  );

  testWidgets(
    'conditional severity filters minor for attention and major for defect',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const sevField = IssueField(
        fieldCode: 'SEVERITY',
        labelEn: 'Severity',
        labelAr: 'الشدة',
        inputType: 'SELECT',
        optionSetCode: null,
        allowedOptionCodes: [],
        required: false,
        requiredForStatuses: [],
        minValue: null,
        maxValue: null,
        decimalPlaces: null,
        unitSetCode: null,
        dependsOnFieldCode: null,
        dependsOnValueCode: null,
        allowMultiple: false,
        allowFreeText: false,
        sortOrder: 1,
        options: [
          IssueOption(
            code: 'MINOR',
            labelEn: 'Minor',
            labelAr: 'طفيف',
            sortOrder: 1,
          ),
          IssueOption(
            code: 'MAJOR',
            labelEn: 'Major',
            labelAr: 'كبير',
            sortOrder: 2,
          ),
        ],
      );
      final item1 = _richItem(code: 'item-1', issueFields: const [sevField]);
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(checklist: checklist, includeBoardRoute: false),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-ATTENTION_RECOMMENDED')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Minor'), findsOneWidget);
      expect(find.text('Major'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Minor'), findsNothing);
    },
  );

  testWidgets('issue field dependencies hide and reveal dependent field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const parent = IssueField(
      fieldCode: 'LEAK_PRESENT',
      labelEn: 'Leak present',
      labelAr: 'تسرب',
      inputType: 'BOOLEAN',
      optionSetCode: null,
      allowedOptionCodes: [],
      required: false,
      requiredForStatuses: [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: null,
      dependsOnValueCode: null,
      allowMultiple: false,
      allowFreeText: false,
      sortOrder: 1,
      options: [],
    );
    const child = IssueField(
      fieldCode: 'LEAK_SOURCE',
      labelEn: 'Leak source',
      labelAr: 'مصدر التسرب',
      inputType: 'TEXT',
      optionSetCode: null,
      allowedOptionCodes: [],
      required: true,
      requiredForStatuses: [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: 'LEAK_PRESENT',
      dependsOnValueCode: 'YES',
      allowMultiple: false,
      allowFreeText: true,
      sortOrder: 2,
      options: [],
    );
    final item1 = _richItem(code: 'item-1', issueFields: const [parent, child]);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, includeBoardRoute: false),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('issue-field-LEAK_SOURCE-single')),
      findsNothing,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('issue-chip-LEAK_PRESENT-single-YES')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('issue-chip-LEAK_PRESENT-single-YES')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('issue-field-LEAK_SOURCE-single')),
      findsOneWidget,
    );
  });

  testWidgets('multi-select chips and required text field validation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const multi = IssueField(
      fieldCode: 'ZONES',
      labelEn: 'Affected zones',
      labelAr: 'المناطق',
      inputType: 'MULTI_SELECT',
      optionSetCode: null,
      allowedOptionCodes: [],
      required: false,
      requiredForStatuses: [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: null,
      dependsOnValueCode: null,
      allowMultiple: true,
      allowFreeText: false,
      sortOrder: 1,
      options: [
        IssueOption(
          code: 'FL',
          labelEn: 'Front left',
          labelAr: 'أمام يسار',
          sortOrder: 1,
        ),
        IssueOption(
          code: 'FR',
          labelEn: 'Front right',
          labelAr: 'أمام يمين',
          sortOrder: 2,
        ),
      ],
    );
    const reqText = IssueField(
      fieldCode: 'DETAIL',
      labelEn: 'Detail',
      labelAr: 'تفصيل',
      inputType: 'TEXT',
      optionSetCode: null,
      allowedOptionCodes: [],
      required: true,
      requiredForStatuses: [],
      minValue: null,
      maxValue: null,
      decimalPlaces: null,
      unitSetCode: null,
      dependsOnFieldCode: null,
      dependsOnValueCode: null,
      allowMultiple: false,
      allowFreeText: true,
      sortOrder: 2,
      options: [],
    );

    final item1 = _richItem(
      code: 'item-1',
      issueFields: const [multi, reqText],
    );
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('issue-chip-ZONES-single-FL')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('issue-chip-ZONES-single-FR')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-ATTENTION_RECOMMENDED')),
    );
    await tester.pumpAndSettle();

    // Required detail missing: primary disabled, reason in the line.
    expect(find.byKey(const Key('item-sheet-validation-line')), findsOneWidget);
    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();
  });

  testWidgets('manual score edit validates against score band range', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(
      code: 'item-1',
      scoreBands: const [
        ScoreBand(
          resultCode: 'DEFECT_FOUND',
          minScore: 10,
          maxScore: 50,
          defaultScore: 30,
          criteriaEn: 'Defect',
          criteriaAr: 'عيب',
        ),
      ],
    );
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, includeBoardRoute: false),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('item-score-field')), '90');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();

    // Shown both inline on the score field and in the validation line.
    expect(find.text('Score must be 10–50'), findsWidgets);
  });

  testWidgets('score override asks for a reason and sends it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(
      code: 'item-1',
      scoreBands: const [
        ScoreBand(
          resultCode: 'DEFECT_FOUND',
          minScore: 10,
          maxScore: 50,
          defaultScore: 30,
          criteriaEn: 'Defect',
          criteriaAr: 'عيب',
        ),
      ],
    );
    final checklist = _buildChecklist(customItems: [item1]);
    final api = _FakeApi();

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [
          _evidence('PHOTO', 'ev-1'),
          _evidence('PHOTO', 'ev-2'),
          _evidence('VIDEO', 'ev-3'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
    );
    await tester.pumpAndSettle();
    // The band default is the resolved suggestion: no override, no reason.
    expect(
      find.byKey(const Key('item-score-override-reason-field')),
      findsNothing,
    );
    api.saves.clear();

    await tester.enterText(find.byKey(const Key('item-score-field')), '45');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('item-score-override-reason-field')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();
    expect(api.saves, isEmpty, reason: 'override without a reason is blocked');
    expect(find.text('A reason is required.'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('item-score-override-reason-field')),
      'Pads still serviceable',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();

    expect(api.saves, hasLength(1));
    expect(api.saves.single.request.score, 45);
    expect(
      api.saves.single.request.scoreOverrideReason,
      'Pads still serviceable',
    );
  });

  testWidgets(
    'evidence copy shows 1 of 3 required, Add photo/video, and missing count',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final item1 = _richItem(code: 'item-1', minPhotos: 2);
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          evidence: [_evidence('PHOTO', 'ev-1')],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 / 2 photos'), findsOneWidget);
      expect(find.text('0 / 1 videos'), findsOneWidget);
      expect(find.text('Add photo'), findsOneWidget);
      expect(find.text('Add video'), findsOneWidget);
      // Shown in the evidence hint and the footer validation line.
      expect(
        find.textContaining('At least 1 more photo is required'),
        findsWidgets,
      );
    },
  );

  testWidgets(
    'notes field follows item config and report line updates when selections change',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final item1 = _richItem(
        code: 'item-1',
        allowFreeTextNote: true,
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
              IssueOption(
                code: 'FRONT_RIGHT',
                labelEn: 'Front Right',
                labelAr: 'أمامي يمين',
                sortOrder: 2,
                labelKey: null,
                label: 'Front Right',
              ),
            ],
            allowedOptionCodes: ['FRONT_LEFT', 'FRONT_RIGHT'],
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
        ],
      );
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          evidence: [
            _evidence('PHOTO', 'ev-1'),
            _evidence('PHOTO', 'ev-2'),
            _evidence('VIDEO', 'ev-3'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Rich item defaults to OPTIONAL notes: the field shows for every
      // result; the report line stays hidden for NO_ISSUE_OBSERVED.
      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-notes-en')), findsOneWidget);
      expect(find.byKey(const Key('item-sheet-report-line')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('item-notes-en')));
      await tester.enterText(
        find.byKey(const Key('item-notes-en')),
        'Checked twice',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('item-notes-counter'))).data,
        '13',
      );

      // Select DEFECT_FOUND + ISSUE_TYPE + LOCATION -> report line appears and updates.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('item-notes-en')), findsOneWidget);

      await tester.ensureVisible(find.text('Worn').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Worn').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Front Left').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Front Left').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('item-sheet-report-line')), findsOneWidget);
      expect(find.text('Front Left \u2014 Worn.'), findsOneWidget);

      await tester.ensureVisible(find.text('Front Right').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Front Right').first);
      await tester.pumpAndSettle();
      expect(find.text('Front Right \u2014 Worn.'), findsOneWidget);
    },
  );

  testWidgets('pre-answered item never auto-saves on mount', (tester) async {
    final api = _FakeApi();
    final item1 = _richItem(
      code: 'item-1',
      assessment: const Assessment(
        id: 'a-1',
        itemCode: 'item-1',
        itemVersionId: 'iv-item-1',
        resultCode: 'NO_ISSUE_OBSERVED',
        severityCode: null,
        score: null,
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
        issueValues: [],
        measurements: [],
        evidence: [],
      ),
    );
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    expect(api.saves, isEmpty);
  });

  testWidgets('armed auto-save saves silently without advancing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final api = _FakeApi();
    final item1 = _richItem(code: 'item-1', sortOrder: 1);
    final item2 = _richItem(code: 'item-2', sortOrder: 2);
    final checklist = _buildChecklist(customItems: [item1, item2]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(api.saves, hasLength(1));
    expect(find.byKey(const Key('item-sheet-saved-note')), findsOneWidget);
    expect(find.byType(ItemSheetPage), findsOneWidget);
  });

  testWidgets('double submit guard prevents concurrent saveAssessment calls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final completer = Completer<void>();
    final api = _FakeApi(saveCompleter: completer);
    final item1 = _richItem(code: 'item-1');
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pump();

    expect(api.saves, hasLength(1));
    completer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'keyboard inset keeps sticky footer above keyboard without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
      });

      final item1 = _richItem(code: 'item-1');
      final checklist = _buildChecklist(customItems: [item1]);

      await tester.pumpWidget(
        _mountRoute(checklist: checklist, includeBoardRoute: false),
      );
      await tester.pumpAndSettle();

      final footerRect = tester.getRect(
        find.byKey(const Key('item-sheet-primary')),
      );
      expect(footerRect.bottom, lessThanOrEqualTo(544));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('not-found item renders TorqueEmpty inside sheet with Close', (
    tester,
  ) async {
    final checklist = _buildChecklist(customItems: [_richItem(code: 'other')]);
    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        initialLocation: '/jobs/job-1/items/missing-code',
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ItemSheetFrame), findsOneWidget);
    expect(find.byType(TorqueEmpty), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('scrim tap closes sheet back to board', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(code: 'item-1');
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, initialLocation: '/jobs/job-1'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();
    expect(find.byType(ItemSheetPage), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(ItemSheetPage), findsNothing);
    expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
  });

  testWidgets('NOT_APPLICABLE selection saves cleanly without issue fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final api = _FakeApi();
    final item1 = _richItem(code: 'item-1');
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1'), _evidence('VIDEO', 'ev-2')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NOT_APPLICABLE')),
    );
    await tester.pumpAndSettle();

    expect(api.saves, hasLength(1));
    expect(api.saves.single.request.resultCode, 'NOT_APPLICABLE');
  });

  testWidgets('safety-critical item hides the skip affordance', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _mountRoute(
        checklist: _buildChecklist(customItems: [_richItem(code: 'item-1')]),
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('item-sheet-skip')), findsNothing);
  });

  testWidgets('unable to inspect requires a reason before saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final api = _FakeApi();
    final item1 = _richItem(
      code: 'item-1',
      safetyCritical: false,
      resultOptions: const ['NO_ISSUE_OBSERVED', 'COULD_NOT_VERIFY'],
    );

    await tester.pumpWidget(
      _mountRoute(
        checklist: _buildChecklist(customItems: [item1]),
        includeBoardRoute: false,
        api: api,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('item-result-more-options')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-COULD_NOT_VERIFY')),
    );
    await tester.pumpAndSettle();

    // The reason section appears and the primary stays disabled empty.
    expect(find.byKey(const Key('item-skip-reason')), findsOneWidget);
    final primary = tester.widget<TorqueButton>(
      find.byKey(const Key('item-sheet-primary')),
    );
    expect(primary.onPressed, isNull);
    expect(api.saves, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('item-skip-reason')),
        matching: find.byType(TextField),
      ),
      'Caliper bolt seized',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();
    expect(api.saves, isNotEmpty);
    expect(api.saves.last.request.resultCode, 'COULD_NOT_VERIFY');
    expect(api.saves.last.request.reasonCode, 'Caliper bolt seized');
  });

  testWidgets('read-only DEFECT_FOUND result pill uses danger tone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(
      code: 'item-1',
      assessment: const Assessment(
        id: 'assess-1',
        itemCode: 'item-1',
        itemVersionId: 'iv-item-1',
        resultCode: 'DEFECT_FOUND',
        severityCode: 'MAJOR',
        score: null,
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
        issueValues: [],
        measurements: [],
        evidence: [],
      ),
    );
    final checklist = _buildChecklist(
      status: 'COMPLETED',
      customItems: [item1],
    );

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, includeBoardRoute: false),
    );
    await tester.pumpAndSettle();

    final pill = tester.widget<TorqueStatusChip>(
      find.ancestor(
        of: find.text('Defect found'),
        matching: find.byType(TorqueStatusChip),
      ),
    );
    expect(pill.tone, TorqueStatusTone.blocked);
    expect(find.text('Defect found'), findsOneWidget);
  });

  testWidgets(
    'document requirement blocks save until DOCUMENT added and hides tile when not required',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = _FakeApi();
      final docItem = _richItem(
        code: 'item-1',
        requiredEvidenceType: 'DOCUMENT',
      );
      final checklist = _buildChecklist(customItems: [docItem]);

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1'),
            _evidence('PHOTO', 'ev-2'),
            _evidence('VIDEO', 'ev-3'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('item-evidence-add-document')), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 / 2 photos'), findsOneWidget);
      expect(find.text('1 / 1 videos'), findsOneWidget);
      expect(find.text('0 / 1 documents'), findsOneWidget);
      expect(
        find.byKey(const Key('item-evidence-add-document')),
        findsOneWidget,
      );
      // Shown in the evidence hint and the footer validation line.
      expect(find.text('At least 1 more document is required'), findsWidgets);
      expect(
        find.byKey(const Key('item-sheet-validation-line')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('item-sheet-primary')));
      await tester.pumpAndSettle();
      expect(api.saves, isEmpty);

      // Mount again with DOCUMENT present -> save succeeds.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          api: api,
          evidence: [
            _evidence('PHOTO', 'ev-1'),
            _evidence('PHOTO', 'ev-2'),
            _evidence('VIDEO', 'ev-3'),
            _evidence('DOCUMENT', 'ev-4'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('1 / 1 documents'), findsOneWidget);
      expect(api.saves, hasLength(1));
    },
  );

  testWidgets(
    'Add photo opens source sheet; Take photo/Gallery/Cancel drive service',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final capture = _FakeCapture();
      final checklist = _buildChecklist(
        customItems: [_richItem(code: 'item-1')],
      );

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          capture: capture,
        ),
      );
      await tester.pumpAndSettle();

      final addPhoto = find.byKey(const Key('item-evidence-add-photo'));
      await tester.ensureVisible(addPhoto);
      await tester.tap(addPhoto);
      await tester.pumpAndSettle();

      // Sheet is open; service has not been called yet.
      expect(find.text('Take photo'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      expect(capture.photoSources, isEmpty);

      await tester.tap(find.byKey(const Key('evidence-capture-camera')));
      await tester.pumpAndSettle();
      expect(capture.photoSources, [EvidenceSource.camera]);

      await tester.tap(addPhoto);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-capture-files')));
      await tester.pumpAndSettle();
      expect(capture.photoSources, [
        EvidenceSource.camera,
        EvidenceSource.file,
      ]);

      await tester.tap(addPhoto);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-capture-cancel')));
      await tester.pumpAndSettle();
      expect(capture.photoSources, hasLength(2));
    },
  );

  testWidgets(
    'Add document opens Choose file sheet and triggers pickDocument',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final capture = _FakeCapture();
      final checklist = _buildChecklist(
        customItems: [
          _richItem(code: 'item-1', requiredEvidenceType: 'DOCUMENT'),
        ],
      );

      await tester.pumpWidget(
        _mountRoute(
          checklist: checklist,
          includeBoardRoute: false,
          capture: capture,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
      );
      await tester.pumpAndSettle();

      final addDoc = find.byKey(const Key('item-evidence-add-document'));
      await tester.ensureVisible(addDoc);
      await tester.tap(addDoc);
      await tester.pumpAndSettle();

      expect(capture.documentPicks, 0);
      await tester.tap(find.byKey(const Key('evidence-capture-document')));
      await tester.pumpAndSettle();
      expect(capture.documentPicks, 1);
    },
  );

  testWidgets('mark prompt appears only when DEFECT_FOUND with a photo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final checklist = _buildChecklist(customItems: [_richItem(code: 'item-1')]);

    // Without DEFECT_FOUND, prompt is hidden even when a photo exists.
    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        evidence: [_evidence('PHOTO', 'ev-1')],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-mark-prompt')), findsNothing);

    // Selecting DEFECT_FOUND reveals the mark prompt.
    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-DEFECT_FOUND')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-mark-prompt')), findsOneWidget);
    expect(find.text('Mark the photo'), findsOneWidget);
    expect(find.text('Draw on the photo to show the defect'), findsOneWidget);
    expect(find.byKey(const Key('item-mark-damage')), findsOneWidget);
  });

  // T4: result rows are 64px and the footer primary is 56px.
  testWidgets('result rows are 64px and primary is 56px', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _mountRoute(
        checklist: _buildChecklist(customItems: [_richItem(code: 'item-1')]),
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    final row = find.byKey(
      const ValueKey<String>('item-result-NO_ISSUE_OBSERVED'),
    );
    expect(tester.getSize(row).height, 64);
    expect(
      tester.getSize(find.byKey(const Key('item-sheet-primary'))).height,
      56,
    );
    expect(tester.takeException(), isNull);
  });

  // T4: REQUIRED note blocks save; validation line names the notes rule.
  testWidgets('required note blocks save with validation line', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final api = _FakeApi();
    final item1 = _richItem(
      code: 'item-1',
      minNotes: 10,
      allowFreeTextNote: true,
    );
    await tester.pumpWidget(
      _mountRoute(
        checklist: _buildChecklist(customItems: [item1]),
        includeBoardRoute: false,
        api: api,
        evidence: [
          _evidence('PHOTO', 'ev-1'),
          _evidence('PHOTO', 'ev-2'),
          _evidence('VIDEO', 'ev-3'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
    );
    await tester.pumpAndSettle();

    // Note required but empty: primary disabled, line names the rule.
    expect(find.byKey(const Key('item-sheet-validation-line')), findsOneWidget);
    expect(find.text('This field is required.'), findsOneWidget);
    expect(api.saves, isEmpty);

    await tester.ensureVisible(find.byKey(const Key('item-notes-en')));
    await tester.enterText(
      find.byKey(const Key('item-notes-en')),
      'a long enough note',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('item-sheet-primary')));
    await tester.pumpAndSettle();
    expect(api.saves, isNotEmpty);
    expect(api.saves.last.request.notesEn, 'a long enough note');
  });

  // T4 QA M2: switching locale mid-session re-seeds the notes field
  // from the other slot without setState-during-build errors.
  testWidgets('notes field follows locale switch without errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(code: 'item-1', allowFreeTextNote: true);
    final checklist = _buildChecklist(customItems: [item1]);
    GoRouter? sharedRouter;
    Widget mount(Locale locale) => _mountRoute(
      checklist: checklist,
      includeBoardRoute: false,
      locale: locale,
      existingRouter: sharedRouter,
    );

    await tester.pumpWidget(mount(const Locale('en')));
    await tester.pumpAndSettle();
    sharedRouter = GoRouter.of(tester.element(find.byType(ItemSheetPage)));
    await tester.ensureVisible(find.byKey(const Key('item-notes-en')));
    await tester.enterText(
      find.byKey(const Key('item-notes-en')),
      'English note',
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(mount(const Locale('ar')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('item-notes-ar')), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(
            find.descendant(
              of: find.byKey(const Key('item-notes-ar')),
              matching: find.byType(TextFormField),
            ),
          )
          .controller
          ?.text,
      isEmpty,
    );

    await tester.pumpWidget(mount(const Locale('en')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<TextFormField>(
            find.descendant(
              of: find.byKey(const Key('item-notes-en')),
              matching: find.byType(TextFormField),
            ),
          )
          .controller
          ?.text,
      'English note',
    );
  });

  // T4b A2/A3: served-copy micro labels + enter-reading ordering copy.
  testWidgets('instruction labels and enter-reading copy show', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final item1 = _richItem(
      code: 'item-1',
      measurementBands: const [
        MeasurementBand(
          fieldCode: 'MEASUREMENT',
          unitCode: 'mm',
          direction: 'LOWER_IS_WORSE',
          minValue: 0,
          maxValue: 3,
          resultCode: 'DEFECT_FOUND',
          defaultScore: 30,
          labelEn: 'Low',
          labelAr: 'Low',
        ),
      ],
    );
    await tester.pumpWidget(
      _mountRoute(
        checklist: _buildChecklist(customItems: [item1]),
        includeBoardRoute: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HOW TO CHECK'), findsOneWidget);
    expect(find.text('PASS CRITERIA'), findsOneWidget);
    // Empty measurement hint + bands ordering copy in the save line.
    expect(find.text('Enter reading'), findsWidgets);
    expect(find.text('Choose a result or enter a reading'), findsOneWidget);
    expect(find.text('Choose a result first'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // --- T-02: autosave text/number, exit protection, crash recovery --------

  const locationField = IssueField(
    fieldCode: 'LOCATION',
    labelEn: 'Location',
    labelAr: 'الموقع',
    inputType: 'TEXT',
    optionSetCode: null,
    allowedOptionCodes: [],
    required: false,
    requiredForStatuses: [],
    minValue: null,
    maxValue: null,
    decimalPlaces: null,
    unitSetCode: null,
    dependsOnFieldCode: null,
    dependsOnValueCode: null,
    allowMultiple: false,
    allowFreeText: true,
    sortOrder: 1,
    options: [],
  );
  const odometerField = IssueField(
    fieldCode: 'ODOMETER',
    labelEn: 'Odometer',
    labelAr: 'العداد',
    inputType: 'NUMBER',
    optionSetCode: null,
    allowedOptionCodes: [],
    required: false,
    requiredForStatuses: [],
    minValue: null,
    maxValue: null,
    decimalPlaces: null,
    unitSetCode: null,
    dependsOnFieldCode: null,
    dependsOnValueCode: null,
    allowMultiple: false,
    allowFreeText: false,
    sortOrder: 2,
    options: [],
  );

  void sizePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('TEXT autosave persists the typed value as a sync op', (
    tester,
  ) async {
    sizePhone(tester);
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );
    final api = _FakeApi(failSaveWithNetwork: true);
    final item1 = _richItem(code: 'item-1', issueFields: [locationField]);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        store: store,
        evidence: [_evidence('PHOTO', 'ev-1')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-ATTENTION_RECOMMENDED')),
    );
    await tester.pumpAndSettle();

    final field = find.byKey(
      const ValueKey<String>('issue-field-LOCATION-single'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Front left wheel well');
    await tester.pumpAndSettle();

    final ops = await store.pendingOperations(jobId: 'job-1');
    expect(ops, hasLength(1), reason: 'the autosave queued one clean op');
    final mutation = (ops.single.payload['mutation'] as Map)
        .cast<String, dynamic>();
    final issueValues = (mutation['issueValues'] as List).cast<Map>();
    expect(
      issueValues.any((value) => value['textValue'] == 'Front left wheel well'),
      isTrue,
      reason: 'the typed TEXT rides the queued mutation',
    );
  });

  testWidgets('invalid NUMBER text is never autosaved', (tester) async {
    sizePhone(tester);
    final api = _FakeApi();
    final item1 = _richItem(code: 'item-1', issueFields: [odometerField]);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-ATTENTION_RECOMMENDED')),
    );
    await tester.pumpAndSettle();
    expect(api.saves, hasLength(1), reason: 'result selection autosaved');

    final field = find.byKey(
      const ValueKey<String>('issue-field-ODOMETER-single'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, '12abc');
    await tester.pumpAndSettle();
    expect(
      api.saves,
      hasLength(1),
      reason: 'a half-typed/unparseable number must not be persisted',
    );

    await tester.enterText(field, '12345');
    await tester.pumpAndSettle();
    expect(api.saves, hasLength(2));
    expect(api.saves.last.request.issueValues.single.numericValue, 12345);
  });

  testWidgets('closing with unsaved changes asks: stay, discard, or save', (
    tester,
  ) async {
    sizePhone(tester);
    final api = _FakeApi();
    final item1 = _richItem(code: 'item-1', issueFields: [locationField]);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(checklist: checklist, includeBoardRoute: false, api: api),
    );
    await tester.pumpAndSettle();

    // No result selected: the edit cannot autosave and stays pending.
    final field = find.byKey(
      const ValueKey<String>('issue-field-LOCATION-single'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Typed but unsaved');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-exit-discard')), findsOneWidget);

    // Stay keeps the sheet and its input.
    await tester.tap(find.byKey(const Key('item-exit-stay')));
    await tester.pumpAndSettle();
    expect(find.byType(ItemSheetPage), findsOneWidget);
    expect(find.byKey(const Key('item-exit-discard')), findsNothing);
    expect(find.text('Typed but unsaved'), findsOneWidget);

    // Hardware back is guarded by the same PopScope.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-exit-discard')), findsOneWidget);

    // Discard leaves without a save.
    await tester.tap(find.byKey(const Key('item-exit-discard')));
    await tester.pumpAndSettle();
    expect(find.byType(ItemSheetPage), findsNothing);
    expect(find.byType(TechnicianJobBoardPage), findsOneWidget);
    expect(api.saves, isEmpty);
  });

  testWidgets('save and finish from the exit dialog saves then closes', (
    tester,
  ) async {
    sizePhone(tester);
    final api = _FakeApi();
    final item1 = _richItem(code: 'item-1', allowFreeTextNote: true);
    final checklist = _buildChecklist(customItems: [item1]);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        evidence: [_evidence('PHOTO', 'ev-1')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-NO_ISSUE_OBSERVED')),
    );
    await tester.pumpAndSettle();
    expect(api.saves, hasLength(1));

    // Notes persist on the save path only, so the sheet stays dirty.
    await tester.ensureVisible(find.byKey(const Key('item-notes-en')));
    await tester.enterText(find.byKey(const Key('item-notes-en')), 'Checked');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('item-exit-save')));
    await tester.pumpAndSettle();

    expect(api.saves, hasLength(2));
    expect(api.saves.last.request.notesEn, 'Checked');
    expect(find.byType(ItemSheetPage), findsNothing);
  });

  testWidgets('crash simulation: typed TEXT is recovered from the store', (
    tester,
  ) async {
    sizePhone(tester);
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );
    final api = _FakeApi(failSaveWithNetwork: true);
    final item1 = _richItem(code: 'item-1', issueFields: [locationField]);
    final checklist = _buildChecklist(customItems: [item1], jobId: 'job-1');
    // What the app cached when the job was opened.
    await store.saveCleanChecklist(checklist);

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        store: store,
        evidence: [_evidence('PHOTO', 'ev-1')],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('item-result-ATTENTION_RECOMMENDED')),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(
      const ValueKey<String>('issue-field-LOCATION-single'),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Recovered after crash');
    await tester.pumpAndSettle();

    final cached = await store.loadCleanChecklist('job-1');
    final cachedItem = cached!.items.firstWhere((i) => i.itemCode == 'item-1');
    expect(
      cachedItem.assessment?.issueValues.any(
        (value) => value.textValue == 'Recovered after crash',
      ),
      isTrue,
      reason: 'autosave wrote the text into the cached checklist row',
    );

    // Crash: tear the tree down without close/save, then reopen from store.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _mountRoute(checklist: cached, includeBoardRoute: false, store: store),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recovered after crash'), findsOneWidget);
  });

  testWidgets('blocked stage records a reason instead of a pass result', (
    tester,
  ) async {
    sizePhone(tester);
    final api = _FakeApi();
    final preItem = _richItem(code: 'item-1', safetyCritical: false);
    final roadItem = _richItem(
      code: 'item-2',
      sortOrder: 2,
      stageCode: 'road',
      reasonCodes: const ['VEHICLE_UNSAFE', 'ROAD_CLOSED'],
    );
    final checklist = _buildChecklist(
      customItems: [preItem, roadItem],
      stages: const [
        ChecklistStage(
          code: 'pre',
          nameEn: 'Pre-drive',
          nameAr: 'قبل القيادة',
          sortOrder: 0,
          itemCodes: ['item-1'],
        ),
        ChecklistStage(
          code: 'road',
          nameEn: 'Road test',
          nameAr: 'اختبار الطريق',
          sortOrder: 1,
          itemCodes: ['item-2'],
          prerequisiteStageCode: 'pre',
        ),
      ],
    );

    await tester.pumpWidget(
      _mountRoute(
        checklist: checklist,
        includeBoardRoute: false,
        api: api,
        initialLocation: '/jobs/job-1/items/item-2',
      ),
    );
    await tester.pumpAndSettle();

    // The stage is not executable: no result options, an explicit block instead.
    expect(find.byKey(const Key('item-stage-blocked')), findsOneWidget);
    expect(find.byType(ItemResultSection), findsNothing);
    expect(find.textContaining('Pre-drive'), findsWidgets);

    // Recording needs a reason: disabled until one is entered or picked.
    TorqueButton record() => tester.widget<TorqueButton>(
      find.byKey(const Key('item-stage-block-record')),
    );
    expect(record().onPressed, isNull);
    await tester.tap(find.byKey(const Key('item-reason-VEHICLE_UNSAFE')));
    await tester.pump();
    expect(record().onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('item-stage-block-record')));
    await tester.pumpAndSettle();

    // The block is stored as the unable state with its reason - never a pass.
    expect(api.saves, hasLength(1));
    expect(api.saves.single.request.resultCode, 'COULD_NOT_VERIFY');
    expect(api.saves.single.request.reasonCode, 'VEHICLE_UNSAFE');
  });
}
