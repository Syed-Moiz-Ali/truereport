/// Real-font golden screenshots for J6a:
/// - Pit Lane EvidenceCaptureSheet (photo, video, document, RTL, 200%, 1440)
/// - ItemEvidenceSection + ItemEvidenceStrip (photo/video, document, failed)
library;

import 'dart:typed_data';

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
import 'package:technician_app/src/features/inspection/evidence_capture_sheet.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/item_sheet_page.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_evidence_section.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/item_sheet_fixture.dart';

const _enBundle = <String, String>{
  'technicianEvidence': 'Evidence',
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianPhotoGuide': 'Use the camera at 640 x 480 or larger.',
  'technicianVideoWindow': '5–10.5 seconds, up to 15 MB',
  'technicianDocumentGuide': 'PDF, JPEG, PNG, HEIC, HEIF or WebP, up to 20 MB.',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceRecordVideo': 'Record video',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'technicianEvidenceChooseFile': 'Choose file',
  'technicianSessionItemOf': 'Item {number} of {total}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianItemMoreOptions': 'More options',
  'technicianItemSkip': 'Skip',
  'technicianItemSaveNext': 'Save & next',
  'technicianItemClose': 'Close',
  'technicianItemScore': 'Score',
  'technicianItemNotesEnglish': 'Notes (English)',
  'technicianItemNotesArabic': 'Notes (Arabic)',
  'technicianMeasurement': 'Measurement',
  'technicianScoreHint': '{min}–{max}',
  'technicianNotes': 'Notes',
  'technicianNotesCount': '{done}/{required}',
  'technicianJobSummary': 'Summary',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'resultNoIssue': 'No issue observed',
  'resultAttention': 'Attention recommended',
  'resultDefect': 'Defect found',
  'resultNa': 'Not applicable',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemEvidenceCount': '{have} of {need} required',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired':
      'At least {count} more document is required',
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
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianRetryUpload': 'Retry upload',
  'technicianEvidenceQueue': 'Upload queue',
  'technicianEvidencePendingCount': '{count} pending',
  'technicianEvidenceFailedCount': '{count} failed',
  'technicianEvidenceFailed': 'Upload failed',
  'cancel': 'Cancel',
};

const _arBundle = <String, String>{
  'technicianEvidence': 'الدليل',
  'technicianPhoto': 'صورة',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
  'technicianPhotoGuide': 'التقط صورة بدقة 640 × 480 أو أعلى.',
  'technicianVideoWindow': '٥ إلى ١٠٫٥ ثوانٍ، بحد أقصى ١٥ ميجابايت',
  'technicianDocumentGuide': 'PDF أو صورة، بحد أقصى 20 ميجابايت.',
  'technicianEvidenceTakePhoto': 'التقاط صورة',
  'technicianEvidenceRecordVideo': 'تسجيل فيديو',
  'technicianEvidenceChooseGallery': 'اختيار من المعرض',
  'technicianEvidenceChooseFile': 'اختيار ملف',
  'technicianItemEvidenceTitle': 'الصور والفيديو',
  'technicianItemEvidenceCount': '{have} من {need} مطلوب',
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianItemAddVideo': 'إضافة فيديو',
  'technicianItemAddDocument': 'إضافة مستند',
  'technicianItemMorePhotosRequired':
      'مطلوب صورة إضافية واحدة على الأقل ({count})',
  'technicianItemMoreVideosRequired': 'مطلوب فيديو إضافي ({count})',
  'technicianItemMoreDocsRequired': 'مطلوب مستند إضافي ({count})',
  'technicianEvidenceStateUploading': 'جارٍ الرفع',
  'technicianEvidenceStateQueued': 'في الانتظار',
  'technicianEvidenceStateFailed': 'فشل',
  'technicianEvidenceStateRequired': 'مطلوب',
  'technicianEvidenceStateComplete': 'مكتمل',
  'technicianEvidenceQueued': 'محفوظ على هذا الهاتف. سيُرفع عندما تعود متصلاً.',
  'rejected': 'مرفوض',
  'technicianEvidencePhotoCount': '{count} / {required} صور',
  'technicianEvidenceVideoCount': '{count} / {required} فيديو',
  'technicianEvidenceDocumentCount': '{count} / {required} مستندات',
  'technicianDeleteEvidence': 'حذف الدليل',
  'technicianRetryUpload': 'إعادة المحاولة',
  'technicianEvidenceFailed': 'فشل الرفع',
  'technicianEvidenceQueue': 'قائمة الرفع',
  'technicianEvidencePendingCount': '{count} بانتظار الرفع',
  'technicianEvidenceFailedCount': '{count} فشل',
  'cancel': 'إلغاء',
};

const _types = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PHOTO',
    labelKey: 'technicianPhoto',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'VIDEO',
    labelKey: 'technicianVideo',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'DOCUMENT',
    labelKey: 'technicianDocument',
    selectable: true,
    order: 3,
  ),
];

Evidence _evidence({
  required String id,
  required String type,
  String mime = 'image/jpeg',
  String? sha,
  int? durationMs,
  String? captionEn,
}) => Evidence(
  id: id,
  jobId: 'job-1',
  itemCode: 'ac_cooling',
  type: type,
  status: 'RECEIVED',
  mime: mime,
  bytes: 2048,
  sha256: sha ?? 'sha-$id',
  capturedAt: '2026-12-01T09:00:00Z',
  captureSource: type == 'DOCUMENT' ? 'FILE' : 'CAMERA',
  deviceId: 'dev-1',
  width: 800,
  height: 600,
  durationMs: durationMs,
  captionEn: captionEn,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-12-01T09:00:00Z',
);

ItemAssessmentController _shotController({
  required int minPhotos,
  required int minVideos,
  String? requiredEvidenceType,
  required List<Evidence> evidence,
}) {
  final item = ChecklistItem(
    itemCode: 'item-1',
    itemVersionId: 'iv-1',
    categoryCode: 'brakes',
    sortOrder: 1,
    labelEn: 'Brake pads',
    labelAr: 'Brake pads',
    instructionEn: null,
    instructionAr: null,
    standardSpecEn: null,
    standardSpecAr: null,
    measurementUnit: null,
    sensorTool: null,
    safetyCritical: false,
    multiPoint: false,
    multiPointIndexes: const [],
    allowFreeTextNote: false,
    noteRequirement: 'NONE',
    resultOptions: const ['ATTENTION_RECOMMENDED'],
    scoreBands: const [],
    evidenceRules: [
      EvidenceRule(
        resultCode: 'ATTENTION_RECOMMENDED',
        minPhotos: minPhotos,
        minVideos: minVideos,
        minNotesChars: 0,
        requiredEvidenceType: requiredEvidenceType,
      ),
    ],
    issueFields: const [],
    measurementBands: const [],
    assessment: null,
  );
  return ItemAssessmentController(item: item, readOnly: false)
    ..selectedResultCode = 'ATTENTION_RECOMMENDED'
    ..setEvidence(evidence);
}

Future<void> _pumpCaptureShot(
  WidgetTester tester, {
  required String evidenceType,
  required String golden,
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: TorquePalette.canvas,
          body: EvidenceCaptureSheet(
            evidenceTypes: _types,
            evidenceType: evidenceType,
            onSubmit: (_) {},
            onClose: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

Future<void> _pumpStripShot(
  WidgetTester tester, {
  required String golden,
  required Widget child,
  Size size = const Size(390, 420),
}) async {
  setRemoteEnglish(_enBundle);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: TorquePalette.card,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

void main() {
  testWidgets('evidence_capture_photo_390', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'PHOTO',
      golden: 'goldens/evidence_capture_photo_390.png',
    );
  });

  testWidgets('evidence_capture_video_390', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'VIDEO',
      golden: 'goldens/evidence_capture_video_390.png',
    );
  });

  testWidgets('evidence_capture_document_390', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'DOCUMENT',
      golden: 'goldens/evidence_capture_document_390.png',
    );
  });

  testWidgets('evidence_capture_390_rtl', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'VIDEO',
      golden: 'goldens/evidence_capture_390_rtl.png',
      locale: const Locale('ar'),
    );
  });

  testWidgets('evidence_capture_390_200', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'PHOTO',
      golden: 'goldens/evidence_capture_390_200.png',
      textScale: 2.0,
    );
  });

  testWidgets('evidence_capture_1440', (tester) async {
    await _pumpCaptureShot(
      tester,
      evidenceType: 'VIDEO',
      golden: 'goldens/evidence_capture_1440.png',
      size: const Size(1440, 900),
    );
  });

  testWidgets('evidence_strip_390', (tester) async {
    await _pumpStripShot(
      tester,
      golden: 'goldens/evidence_strip_390.png',
      child: ItemEvidenceSection(
        controller: _shotController(
          minPhotos: 2,
          minVideos: 1,
          evidence: [_evidence(id: 'ev-1', type: 'PHOTO')],
        ),
        upload: const EvidenceUploadState(),
        uploadingSha: null,
        failedSha: null,
        interactive: true,
        onOpen: (_) {},
        onDelete: (_) {},
        loadBytes: (_) async => Uint8List(0),
        onCapturePhoto: () {},
        onCaptureVideo: () {},
      ),
    );
  });

  testWidgets('evidence_strip_document', (tester) async {
    await _pumpStripShot(
      tester,
      golden: 'goldens/evidence_strip_document.png',
      child: ItemEvidenceSection(
        controller: _shotController(
          minPhotos: 2,
          minVideos: 1,
          requiredEvidenceType: 'DOCUMENT',
          evidence: [
            _evidence(id: 'ev-1', type: 'PHOTO'),
            _evidence(id: 'ev-doc', type: 'DOCUMENT', mime: 'application/pdf'),
          ],
        ),
        upload: const EvidenceUploadState(),
        uploadingSha: null,
        failedSha: null,
        interactive: true,
        onOpen: (_) {},
        onDelete: (_) {},
        loadBytes: (_) async => Uint8List(0),
        onCapturePhoto: () {},
        onCaptureVideo: () {},
        onCaptureDocument: () {},
      ),
    );
  });

  testWidgets('evidence_strip_failed', (tester) async {
    await _pumpStripShot(
      tester,
      golden: 'goldens/evidence_strip_failed.png',
      child: ItemEvidenceSection(
        controller: _shotController(
          minPhotos: 1,
          minVideos: 1,
          evidence: [
            _evidence(id: 'ev-1', type: 'PHOTO', sha: 'sha-fail'),
            _evidence(
              id: 'local-2',
              type: 'VIDEO',
              durationMs: 7000,
              sha: 'sha-queued',
            ),
          ],
        ),
        upload: const EvidenceUploadState(stage: EvidenceUploadStage.failed),
        uploadingSha: null,
        failedSha: 'sha-fail',
        interactive: true,
        onOpen: (_) {},
        onDelete: (_) {},
        loadBytes: (_) async => Uint8List(0),
        onCapturePhoto: () {},
        onCaptureVideo: () {},
        failed: true,
        error: 'Upload failed — check connection and retry.',
        onRetry: () {},
        queued: true,
      ),
    );
  });

  testWidgets('item_sheet_capture_390', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    setRemoteEnglish(_enBundle);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final checklist = itemSheetChecklist();
    final targetCode = checklist.items
        .firstWhere((i) => i.categoryCode == 'BRAKES')
        .itemCode;
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );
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
          technicianChecklistProvider('job-1')
              .overrideWith((ref) async => checklist),
          vehiclePhotoProvider('job-1').overrideWith((ref) async => null),
          vehiclePhotoContentProvider('job-1')
              .overrideWith((ref) async => <int>[]),
          technicianEvidenceListProvider.overrideWith(
            (ref, arg) async => const <Evidence>[],
          ),
          enumsProvider('result').overrideWith(
            (ref) async => const [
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
            ],
          ),
          enumsProvider('evidence-type').overrideWith((ref) async => _types),
          pendingOperationsProvider.overrideWith((ref) async => const []),
          connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: router,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
        ),
      ),
    );
    await tester.pumpAndSettle();
    router.push('/jobs/job-1/items/${Uri.encodeComponent(targetCode)}');
    await tester.pumpAndSettle();

    final addPhoto = find.byKey(const Key('item-evidence-add-photo'));
    await tester.ensureVisible(addPhoto);
    await tester.tap(addPhoto);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/item_sheet_capture_390.png'),
    );
  });

  testWidgets('evidence_capture_sheet', (tester) async {
    setRemoteEnglish(_enBundle);
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: EvidenceCaptureSheet(
            evidenceTypes: _types,
            evidenceType: 'VIDEO',
            errorMessage: 'Video is too short',
            onSubmit: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_capture_sheet.png'),
    );
  });

  testWidgets('evidence_strip_states', (tester) async {
    await _pumpStripShot(
      tester,
      size: const Size(390, 560),
      golden: 'goldens/evidence_strip_states.png',
      child: ItemEvidenceSection(
        controller: _shotController(
          minPhotos: 1,
          minVideos: 1,
          evidence: [
            _evidence(id: 'ev-1', type: 'PHOTO', sha: 'sha-ok'),
            _evidence(
              id: 'local-2',
              type: 'VIDEO',
              durationMs: 7000,
              sha: 'sha-queued',
            ),
            _evidence(id: 'ev-3', type: 'PHOTO', sha: 'sha-fail'),
          ],
        ),
        upload: const EvidenceUploadState(stage: EvidenceUploadStage.failed),
        uploadingSha: null,
        failedSha: 'sha-fail',
        interactive: true,
        onOpen: (_) {},
        onDelete: (_) {},
        loadBytes: (_) async => Uint8List(0),
        onCapturePhoto: () {},
        onCaptureVideo: () {},
        failed: true,
        error: 'Upload failed — check connection and retry.',
        onRetry: () {},
        queued: true,
      ),
    );
  });

  testWidgets('evidence_queue_panel', (tester) async {
    await _pumpStripShot(
      tester,
      size: const Size(390, 560),
      golden: 'goldens/evidence_queue_panel.png',
      child: ItemEvidenceSection(
        controller: _shotController(
          minPhotos: 1,
          minVideos: 1,
          evidence: [
            _evidence(id: 'local-1', type: 'PHOTO', sha: 'sha-queued'),
          ],
        ),
        upload: const EvidenceUploadState(
          stage: EvidenceUploadStage.uploading,
          type: 'PHOTO',
          sent: 45,
          total: 100,
        ),
        uploadingSha: 'sha-queued',
        failedSha: null,
        interactive: true,
        onOpen: (_) {},
        onDelete: (_) {},
        loadBytes: (_) async => Uint8List(0),
        onCapturePhoto: () {},
        onCaptureVideo: () {},
        busy: true,
        progressLabel: 'Uploading Photo',
        onCancel: () {},
      ),
    );
  });
}
