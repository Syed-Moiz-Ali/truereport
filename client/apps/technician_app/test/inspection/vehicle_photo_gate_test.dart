/// Regression: after the report-cover photo uploads, the workspace must open.
///
/// The photo provider short-circuits on the cached job summary
/// (`hasVehiclePhoto == false` -> null without fetching). The gate used to
/// invalidate only the photo providers, so the stale summary kept the gate
/// open forever after a successful upload. The gate now also invalidates
/// `technicianSummaryProvider`, and this test pins that behavior.
library;

import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/technician_workspace_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';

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

  @override
  Future<CapturedEvidence?> captureVehiclePhoto({
    required EvidenceSource source,
  }) async => CapturedEvidence(
    type: 'PHOTO',
    bytes: Uint8List.fromList(List<int>.filled(64, 7)),
    mime: 'image/jpeg',
    capturedAt: '2026-01-01T10:00:00Z',
    captureSource: 'CAMERA',
    width: 1280,
    height: 720,
  );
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
          pendingOperationsProvider.overrideWith(
            (ref) async => const <SyncOperation>[],
          ),
          connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const TechnicianWorkspacePage(jobId: 'job-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Gate first: no photo on the server yet.
    expect(find.byKey(const Key('vehicle-photo-gate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('vehicle-photo-camera')));
    await tester.pumpAndSettle();

    // Upload done: the gate must be gone and the workspace shown.
    expect(find.byKey(const Key('vehicle-photo-gate')), findsNothing);
    expect(api.completes, 1);
    expect(tester.takeException(), isNull);
  });
}
