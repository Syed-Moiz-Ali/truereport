/// Regression: after the report-cover photo uploads, the workspace must open.
///
/// The photo provider short-circuits on the cached job summary
/// (`hasVehiclePhoto == false` -> null without fetching). The gate used to
/// invalidate only the photo providers, so the stale summary kept the gate
/// open forever after a successful upload. The gate now also invalidates
/// `technicianSummaryProvider`, and this test pins that behavior.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _bundle = <String, String>{
  'technicianInspectionHub': 'Inspection hub',
  'technicianChecklistOrder': 'Run sheet',
  'technicianSessionNext': 'Up next',
  'technicianQueueItems': '{done} of {total}',
  'technicianSessionAllAnswered': 'All {total} answered',
  'technicianNoItems': 'No items',
  'technicianDeckSummaryAction': 'Summary',
  'technicianQueueActionFinish': 'Finish',
  'technicianQueueActionContinue': 'Continue',
  'technicianSessionSyncPending': 'Sync pending',
  'technicianSessionOffline': 'Offline',
  'technicianSafetyCritical': 'Safety critical',
  'technicianNotes': 'Notes',
  'technicianRequiredCount': '{count} required',
  'technicianStartHint': 'Start hint',
  'technicianSummaryReadyBody': 'Ready body',
  'technicianNoCategories': 'No categories',
  'notChecked': 'Not checked',
  'technicianMeasurement': 'Measurement',
  'technicianScore': 'Score',
  'technicianChecklistNote': 'Note',
  'vehiclePhotoTitle': 'Cover photo',
  'vehiclePhotoBody': 'Take one full photo of the vehicle.',
  'vehiclePhotoFailed': 'Upload failed',
  'vehiclePhotoUnsupportedType': 'Unsupported type',
  'vehiclePhotoTooSmall': 'Too small',
  'vehiclePhotoTooLarge': 'Too large',
  'vehiclePhotoUploading': 'Uploading…',
  'vehiclePhotoContinueWithout': 'Continue without photo',
  'vehiclePhotoBanner': 'Add a cover photo',
  'vehiclePhotoAdd': 'Add',
  'vehiclePhotoRetake': 'Retake',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'technicianJobPhotoMissing': 'Vehicle photo missing',
  'technicianEvidence': 'Evidence',
  'technicianItemAddPhoto': 'Add photo',
  'technicianPhotoGuide': 'Clear, sharp, full object in frame',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'cancel': 'Cancel',
  'technicianCapturePhoto': 'Take photo',
  'photoSourceGallery': 'Choose from gallery',
  'technicianRetryUpload': 'Retry upload',
  'technicianItemOf': 'Item {number} of {total}',
  'startInspection': 'Start inspection',
  'genericError': 'Something went wrong.',
  'retryAction': 'Retry',
  'technicianSessionItemOf': 'Item {number} of {total}',
};

class _Uploaded {
  bool value = false;
}

class _PhotoFakeApi implements TechnicianApi {
  _PhotoFakeApi(this.uploaded);

  final _Uploaded uploaded;
  int completes = 0;

  @override
  Future<VehiclePhoto?> getVehiclePhoto(String jobId) async => uploaded.value
      ? const VehiclePhoto(
          id: 'vp-1',
          status: 'READY',
          mime: 'image/jpeg',
          bytes: 42,
          sha256: 'sha',
          capturedAt: '2026-01-01T10:00:00Z',
        )
      : null;

  @override
  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  }) async => const VehiclePhoto(
    id: 'vp-1',
    status: 'INITIATED',
    mime: 'image/jpeg',
    bytes: 42,
    sha256: 'sha',
    capturedAt: '2026-01-01T10:00:00Z',
  );

  @override
  Future<VehiclePhoto> uploadVehiclePhotoContent(
    String jobId,
    String photoId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async => const VehiclePhoto(
    id: 'vp-1',
    status: 'UPLOADED',
    mime: 'image/jpeg',
    bytes: 42,
    sha256: 'sha',
    capturedAt: '2026-01-01T10:00:00Z',
  );

  @override
  Future<VehiclePhoto> completeVehiclePhoto(
    String jobId,
    String photoId,
  ) async {
    completes++;
    uploaded.value = true;
    return const VehiclePhoto(
      id: 'vp-1',
      status: 'READY',
      mime: 'image/jpeg',
      bytes: 42,
      sha256: 'sha',
      capturedAt: '2026-01-01T10:00:00Z',
    );
  }

  @override
  Future<void> deleteVehiclePhoto(String jobId) async {}

  @override
  Future<List<int>> vehiclePhotoContent(String jobId) async => _kPng;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class _StillCaptureService extends EvidenceCaptureService {
  _StillCaptureService() : super();

  int calls = 0;
  EvidenceSource? lastSource;

  @override
  Future<CapturedEvidence?> captureVehiclePhoto({
    required EvidenceSource source,
  }) async {
    calls++;
    lastSource = source;
    return CapturedEvidence(
      type: 'PHOTO',
      bytes: Uint8List.fromList(List<int>.filled(64, 7)),
      mime: 'image/jpeg',
      capturedAt: '2026-01-01T10:00:00Z',
      captureSource: source == EvidenceSource.camera ? 'CAMERA' : 'FILE',
      width: 1280,
      height: 720,
    );
  }
}

/// A real 1x1 PNG so the header thumbnail can decode after upload.
const List<int> _kPng = <int>[
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  13,
  73,
  68,
  65,
  84,
  120,
  156,
  98,
  248,
  255,
  255,
  63,
  0,
  5,
  254,
  2,
  254,
  167,
  183,
  81,
  232,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
];

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  testWidgets('cover photo upload leaves the gate for the workspace', (
    tester,
  ) async {
    final uploaded = _Uploaded();
    final api = _PhotoFakeApi(uploaded);
    final checklist = fixtures.checklist();
    Summary summary() => Summary(
      jobId: 'job-1',
      status: 'SCHEDULED',
      itemsAssessed: 0,
      itemsTotal: 30,
      score: null,
      gradeCode: null,
      safetyCapApplied: false,
      safetyCapReason: null,
      blockers: const [],
      warnings: const [],
      hasVehiclePhoto: uploaded.value,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianChecklistProvider('job-1')
              .overrideWith((ref) async => checklist),
          technicianSummaryProvider('job-1')
              .overrideWith((ref) async => summary()),
          technicianApiProvider.overrideWith((ref) => api),
          evidenceCaptureServiceProvider.overrideWith(
            (ref) => _StillCaptureService(),
          ),
          enumsProvider('result').overrideWith((ref) async => const []),
          enumsProvider('evidence-type').overrideWith((ref) async => const []),
          pendingOperationsProvider.overrideWith(
            (ref) async => const <SyncOperation>[],
          ),
          connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianJobBoardPage(jobId: 'job-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Gate first: no photo on the server yet.
    expect(find.byKey(const Key('vehicle-photo-gate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('vehicle-photo-add')));
    await tester.pumpAndSettle();

    // Source-only capture sheet opens; pick Camera.
    expect(find.byKey(const Key('evidence-capture-camera')), findsOneWidget);
    expect(find.byKey(const Key('evidence-capture-files')), findsOneWidget);
    await tester.tap(find.byKey(const Key('evidence-capture-camera')));
    await tester.pumpAndSettle();

    // Upload done: the gate must be gone and the workspace shown.
    expect(find.byKey(const Key('vehicle-photo-gate')), findsNothing);
    expect(api.completes, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'capture sheet cancel skips upload and gallery source uploads',
    (tester) async {
      final uploaded = _Uploaded();
      final api = _PhotoFakeApi(uploaded);
      final capture = _StillCaptureService();
      var done = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            technicianApiProvider.overrideWith((ref) => api),
            evidenceCaptureServiceProvider.overrideWith((ref) => capture),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: VehiclePhotoGate(
                jobId: 'job-1',
                onDone: () => done++,
                onContinueWithoutPhoto: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dismissing capture sheet does not capture or upload.
      await tester.tap(find.byKey(const Key('vehicle-photo-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-capture-cancel')));
      await tester.pumpAndSettle();
      expect(capture.calls, 0);
      expect(api.completes, 0);
      expect(done, 0);

      // Gallery source triggers file capture and upload.
      await tester.tap(find.byKey(const Key('vehicle-photo-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-capture-files')));
      await tester.pumpAndSettle();
      expect(capture.calls, 1);
      expect(capture.lastSource, EvidenceSource.file);
      expect(api.completes, 1);
      expect(done, 1);
    },
  );

  testWidgets('upload progress uses PitProgress and failure supports retry', (
    tester,
  ) async {
    final api = _FailingThenSucceedingApi();
    final capture = _StillCaptureService();
    var done = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          technicianApiProvider.overrideWith((ref) => api),
          evidenceCaptureServiceProvider.overrideWith((ref) => capture),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: VehiclePhotoGate(
              jobId: 'job-1',
              onDone: () => done++,
              onContinueWithoutPhoto: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('vehicle-photo-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('evidence-capture-camera')));
    await tester.pump();

    expect(find.byType(PitProgress), findsOneWidget);
    expect(find.text('Uploading…'), findsOneWidget);

    api.uploadGate.completeError(Exception('offline'));
    await tester.pumpAndSettle();

    expect(find.byType(PitNote), findsOneWidget);
    final retry = find.byKey(const Key('vehicle-photo-retry'));
    expect(retry, findsOneWidget);
    expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(done, 1);
    expect(api.completes, 1);
  });

  testWidgets('banner and thumb follow Pit Lane contracts', (tester) async {
    var addTapped = 0;
    var retakeTapped = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vehiclePhotoContentProvider('job-1').overrideWith((ref) async => _kPng),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                VehiclePhotoBanner(onAdd: () => addTapped++),
                const VehiclePhotoBanner(onAdd: null),
                VehiclePhotoThumb(
                  jobId: 'job-1',
                  onRetake: () => retakeTapped++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PitNote), findsNWidgets(2));
    final addBtn = find.byKey(const Key('vehicle-photo-banner-add'));
    expect(addBtn, findsOneWidget);
    expect(tester.getSize(addBtn).height, greaterThanOrEqualTo(48));
    await tester.tap(addBtn);
    expect(addTapped, 1);

    final thumb = find.byKey(const Key('vehicle-photo-retake'));
    expect(thumb, findsOneWidget);
    expect(tester.getSize(thumb), const Size(44, 44));
    expect(find.bySemanticsLabel('Retake'), findsOneWidget);
    await tester.tap(thumb);
    expect(retakeTapped, 1);
  });
}

class _FailingThenSucceedingApi extends _PhotoFakeApi {
  _FailingThenSucceedingApi() : super(_Uploaded());

  final Completer<void> uploadGate = Completer<void>();
  bool _failedOnce = false;

  @override
  Future<VehiclePhoto> uploadVehiclePhotoContent(
    String jobId,
    String photoId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    onSendProgress?.call(32, 64);
    if (!_failedOnce) {
      _failedOnce = true;
      await uploadGate.future;
    }
    return const VehiclePhoto(
      id: 'vp-1',
      status: 'UPLOADED',
      mime: 'image/jpeg',
      bytes: 42,
      sha256: 'sha',
      capturedAt: '2026-01-01T10:00:00Z',
    );
  }
}
