/// T-09 real-font goldens for the unified evidence vocabulary:
/// - evidence_states_matrix_390 (+ rtl, 200%): every shared tile state
/// - evidence_requirements_390: requirement chips + mixed upload states
/// - vehicle_photo_gate_rejected_390 (+ rtl): permanent rejection reason
library;

import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_evidence_section.dart';
import 'package:technician_app/src/features/inspection/item_evidence_tile.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const _enBundle = <String, String>{
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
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
  'technicianEvidenceFailed': 'Upload failed',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired':
      'At least {count} more document is required',
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianRetryUpload': 'Retry upload',
  'technicianEvidenceQueue': 'Upload queue',
  'technicianEvidencePendingCount': '{count} pending',
  'technicianEvidenceFailedCount': '{count} failed',
  'vehiclePhotoTitle': 'Report cover photo',
  'vehiclePhotoBody':
      'Take a front three-quarter photo of the whole car in good light.',
  'vehiclePhotoFailed': 'Vehicle photo upload failed. Retry.',
  'vehiclePhotoUploading': 'Uploading vehicle photo...',
  'vehiclePhotoRetake': 'Retake',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'cancel': 'Cancel',
};

const _arBundle = <String, String>{
  'technicianPhoto': 'صورة',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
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
  'technicianEvidenceFailed': 'فشل الرفع',
  'technicianItemEvidenceTitle': 'الصور والفيديو',
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianItemAddVideo': 'إضافة فيديو',
  'technicianItemAddDocument': 'إضافة مستند',
  'technicianItemMorePhotosRequired':
      'مطلوب صورة إضافية واحدة على الأقل ({count})',
  'technicianItemMoreVideosRequired': 'مطلوب فيديو إضافي ({count})',
  'technicianItemMoreDocsRequired': 'مطلوب مستند إضافي ({count})',
  'technicianDeleteEvidence': 'حذف الدليل',
  'technicianRetryUpload': 'إعادة المحاولة',
  'technicianEvidenceQueue': 'قائمة الرفع',
  'technicianEvidencePendingCount': '{count} بانتظار الرفع',
  'technicianEvidenceFailedCount': '{count} فشل',
  'vehiclePhotoTitle': 'صورة غلاف التقرير',
  'vehiclePhotoBody': 'التقط صورة للواجهة الأمامية للسيارة في إضاءة جيدة.',
  'vehiclePhotoFailed': 'فشل رفع صورة المركبة. أعد المحاولة.',
  'vehiclePhotoUploading': 'جارٍ رفع صورة المركبة...',
  'vehiclePhotoRetake': 'إعادة التقاط',
  'technicianJobAddPhoto': 'إضافة صورة',
  'technicianJobContinueWithoutPhoto': 'المتابعة بدون صورة',
  'cancel': 'إلغاء',
};

Evidence _evidence({
  required String id,
  required String type,
  String mime = 'image/jpeg',
  String? sha,
  int? durationMs,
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
  captionEn: null,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-12-01T09:00:00Z',
);

ItemAssessmentController _sectionController() {
  const item = ChecklistItem(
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
    multiPointIndexes: [],
    allowFreeTextNote: false,
    noteRequirement: 'NONE',
    resultOptions: ['ATTENTION_RECOMMENDED'],
    scoreBands: [],
    evidenceRules: [
      EvidenceRule(
        resultCode: 'ATTENTION_RECOMMENDED',
        minPhotos: 2,
        minVideos: 1,
        minNotesChars: 0,
        requiredEvidenceType: 'DOCUMENT',
      ),
    ],
    issueFields: [],
    measurementBands: [],
    assessment: null,
  );
  return ItemAssessmentController(item: item, readOnly: false)
    ..selectedResultCode = 'ATTENTION_RECOMMENDED'
    ..setEvidence([
      _evidence(id: 'ev-1', type: 'PHOTO', sha: 'sha-ok'),
      _evidence(id: 'local-2', type: 'VIDEO', sha: 'sha-queued'),
      _evidence(
        id: 'ev-3',
        type: 'DOCUMENT',
        mime: 'application/pdf',
        sha: 'sha-rejected',
      ),
    ]);
}

Future<void> _pumpShot(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(390, 620),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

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
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      ),
      home: Scaffold(
        backgroundColor: TorquePalette.card,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _matrix() {
  return Wrap(
    spacing: 24,
    runSpacing: 24,
    children: [
      const EvidenceRequiredTile(type: 'PHOTO'),
      EvidenceTile(
        item: _evidence(id: 'local-1', type: 'PHOTO'),
        state: EvidenceState.captured,
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'ev-2', type: 'VIDEO', durationMs: 7000),
        state: EvidenceState.uploading,
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'ev-3', type: 'PHOTO'),
        state: EvidenceState.uploaded,
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'ev-4', type: 'PHOTO'),
        state: EvidenceState.failed,
        reason: 'Connection lost',
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        onRetryFailed: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'ev-5', type: 'DOCUMENT', mime: 'application/pdf'),
        state: EvidenceState.rejected,
        reason: 'PDF is larger than 20 MB',
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'ev-6', type: 'DOCUMENT', mime: 'application/pdf'),
        state: EvidenceState.uploaded,
        interactive: true,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
      EvidenceTile(
        item: _evidence(id: 'local-7', type: 'VIDEO', durationMs: 9000),
        state: EvidenceState.captured,
        interactive: false,
        onOpen: () {},
        onDelete: () {},
        loadBytes: (_) async => null,
      ),
    ],
  );
}

class _RejectingApi implements TechnicianApi {
  @override
  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  }) async {
    throw const AppFailure(
      code: 'EVIDENCE_INVALID',
      messageKey: 'error.evidence.invalid',
      statusCode: 422,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _StillCaptureService extends EvidenceCaptureService {
  @override
  Future<CapturedEvidence?> captureVehiclePhoto({
    required EvidenceSource source,
  }) async => CapturedEvidence(
    type: 'PHOTO',
    bytes: Uint8List(64),
    mime: 'image/jpeg',
    capturedAt: '2026-12-01T09:00:00Z',
    captureSource: source == EvidenceSource.camera ? 'CAMERA' : 'FILE',
    width: 1280,
    height: 720,
  );
}

Widget _section() {
  return ItemEvidenceSection(
    controller: _sectionController(),
    upload: const EvidenceUploadState(
      stage: EvidenceUploadStage.failed,
      error: AppFailure(
        code: 'EVIDENCE_INVALID',
        messageKey: 'error.evidence.invalid',
        statusCode: 422,
      ),
    ),
    uploadingSha: null,
    failedSha: 'sha-rejected',
    interactive: true,
    onOpen: (_) {},
    onDelete: (_) {},
    loadBytes: (_) async => null,
    onCapturePhoto: () {},
    onCaptureVideo: () {},
    onCaptureDocument: () {},
    failed: true,
    error: 'Upload failed',
    onRetry: () {},
    queued: true,
  );
}

void main() {
  testWidgets('evidence_states_matrix_390', (tester) async {
    await _pumpShot(tester, child: _matrix());
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_states_matrix_390.png'),
    );
  });

  testWidgets('evidence_states_matrix_390_rtl', (tester) async {
    await _pumpShot(tester, child: _matrix(), locale: const Locale('ar'));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_states_matrix_390_rtl.png'),
    );
  });

  testWidgets('evidence_states_matrix_390_200', (tester) async {
    await _pumpShot(
      tester,
      child: _matrix(),
      size: const Size(390, 900),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_states_matrix_390_200.png'),
    );
  });

  testWidgets('evidence_requirements_390', (tester) async {
    await _pumpShot(tester, size: const Size(390, 720), child: _section());
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_requirements_390.png'),
    );
  });

  testWidgets('evidence_requirements_390_rtl', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 720),
      locale: const Locale('ar'),
      child: _section(),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_requirements_390_rtl.png'),
    );
  });

  testWidgets('evidence_requirements_390_200', (tester) async {
    await _pumpShot(
      tester,
      size: const Size(390, 900),
      textScale: 2.0,
      child: _section(),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/evidence_requirements_390_200.png'),
    );
  });

  testWidgets('vehicle_photo_gate_rejected_390', (tester) async {
    await _pumpGate(tester, const Locale('en'));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_rejected_390.png'),
    );
  });

  testWidgets('vehicle_photo_gate_rejected_390_rtl', (tester) async {
    await _pumpGate(tester, const Locale('ar'));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_rejected_390_rtl.png'),
    );
  });
}

Future<void> _pumpGate(WidgetTester tester, Locale locale) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        technicianApiProvider.overrideWith((ref) => _RejectingApi()),
        evidenceCaptureServiceProvider.overrideWith(
          (ref) => _StillCaptureService(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          backgroundColor: TorquePalette.canvas,
          body: SafeArea(
            child: VehiclePhotoGate(
              jobId: 'job-1',
              onDone: () {},
              onContinueWithoutPhoto: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const Key('vehicle-photo-add')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('evidence-capture-camera')));
  await tester.pumpAndSettle();
}
