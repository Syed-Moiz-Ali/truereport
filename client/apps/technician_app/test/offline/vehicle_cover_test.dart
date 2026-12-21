/// TCH-03/REC-11: a vehicle cover captured offline is kept locally, badges as
/// queued (never as failed) and uploads through the sync on reconnect.
library;

import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/job_photo_gate.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const Map<String, String> _bundle = <String, String>{
  'vehiclePhotoTitle': 'Cover photo',
  'vehiclePhotoBody': 'Take one full photo of the vehicle.',
  'vehiclePhotoFailed': 'Upload failed',
  'vehiclePhotoUploading': 'Uploading…',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'technicianJobPhotoMissing': 'Vehicle photo missing',
  'technicianEvidenceQueued':
      'Saved on this phone. It uploads when you are back online.',
  'technicianEvidenceStateQueued': 'Queued',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidence': 'Evidence',
  'technicianItemAddPhoto': 'Add photo',
  'technicianPhotoGuide': 'Clear, sharp, full object in frame',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'cancel': 'Cancel',
  'rejected': 'Rejected',
};

const String _jobId = 'job-1';

Uint8List _coverBytes() => Uint8List.fromList(<int>[7, 7, 7, 7]);

Future<OfflineStore> _store() async {
  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  addTearDown(store.close);
  return store;
}

class _CoverSyncApi implements TechnicianApi {
  VehiclePhoto? existing;
  AppFailure? initFailure;
  int inits = 0;
  int uploads = 0;
  int completes = 0;

  @override
  Future<VehiclePhoto?> getVehiclePhoto(String jobId) async => existing;

  @override
  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  }) async {
    inits++;
    final failure = initFailure;
    if (failure != null) throw failure;
    return const VehiclePhoto(
      id: 'vp-1',
      status: 'INITIATED',
      mime: 'image/jpeg',
      bytes: 4,
      sha256: 'sha',
      capturedAt: null,
    );
  }

  @override
  Future<VehiclePhoto> uploadVehiclePhotoContent(
    String jobId,
    String photoId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    uploads++;
    return const VehiclePhoto(
      id: 'vp-1',
      status: 'UPLOADED',
      mime: 'image/jpeg',
      bytes: 4,
      sha256: 'sha',
      capturedAt: null,
    );
  }

  @override
  Future<VehiclePhoto> completeVehiclePhoto(
    String jobId,
    String photoId,
  ) async {
    completes++;
    const photo = VehiclePhoto(
      id: 'vp-1',
      status: 'READY',
      mime: 'image/jpeg',
      bytes: 4,
      sha256: 'sha',
      capturedAt: null,
    );
    existing = photo;
    return photo;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _OfflineCoverApi implements TechnicianApi {
  @override
  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  }) async =>
      throw const AppFailure(code: 'NETWORK', messageKey: 'error.network');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

class _StillCaptureService extends EvidenceCaptureService {
  @override
  Future<CapturedEvidence?> captureVehiclePhoto({
    required EvidenceSource source,
  }) async => CapturedEvidence(
    type: 'PHOTO',
    bytes: _coverBytes(),
    mime: 'image/jpeg',
    capturedAt: '2026-12-22T09:00:00Z',
    captureSource: source.wire,
    width: 1280,
    height: 720,
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  group('sync', () {
    test('a queued cover uploads once and leaves the queue', () async {
      final store = await _store();
      await store.queueVehicleCover(
        jobId: _jobId,
        bytes: _coverBytes(),
        mimeType: 'image/jpeg',
        sha256: 'sha',
        capturedAt: '2026-12-22T09:00:00Z',
        captureSource: 'CAMERA',
      );
      expect(await store.vehicleCover(_jobId), isNotNull);
      final api = _CoverSyncApi();

      final report = await SyncService(api, store).syncAll();

      expect(report.synced, 1);
      expect(api.inits, 1);
      expect(api.uploads, 1);
      expect(api.completes, 1);
      expect(await store.pendingOperations(jobId: _jobId), isEmpty);
      expect(
        await store.vehicleCover(_jobId),
        isNull,
        reason: 'a RECEIVED cover is no longer unsent',
      );
    });

    test('a 4xx keeps the cover rejected with its reason', () async {
      final store = await _store();
      await store.queueVehicleCover(
        jobId: _jobId,
        bytes: _coverBytes(),
        mimeType: 'image/jpeg',
        sha256: 'sha',
      );
      final api = _CoverSyncApi()
        ..initFailure = const ApiFailure(
          code: 'EVIDENCE_INVALID',
          messageKey: 'error.evidence.invalid',
          statusCode: 422,
        );

      final report = await SyncService(api, store).syncAll();

      expect(report.rejected, 1);
      expect(report.failed, 0);
      final cover = await store.vehicleCover(_jobId);
      expect(cover, isNotNull);
      expect(cover!.state, 'REJECTED');
      expect(EvidenceRejection.tryParse(cover.rejectReason)?.statusCode, 422);
      final op = (await store.pendingOperations(jobId: _jobId)).single;
      expect(op.state, 'REJECTED');
    });
  });

  group('capture offline', () {
    testWidgets('queues the cover and badges it queued, never failed', (
      tester,
    ) async {
      final store = await _store();
      var done = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            technicianApiProvider.overrideWith((ref) => _OfflineCoverApi()),
            evidenceCaptureServiceProvider.overrideWith(
              (ref) => _StillCaptureService(),
            ),
            offlineStoreProvider.overrideWithValue(store),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: VehiclePhotoGate(
                jobId: _jobId,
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
      await tester.pumpAndSettle();

      expect(done, 1);
      expect(find.text('Queued'), findsOneWidget);
      expect(find.text('Failed'), findsNothing);
      final cover = await store.vehicleCover(_jobId);
      expect(cover, isNotNull);
      expect(cover!.state, 'PENDING');
      expect(await store.pendingOperations(jobId: _jobId), hasLength(1));
    });
  });

  group('banner', () {
    testWidgets('reads queued while the cover waits, missing when empty', (
      tester,
    ) async {
      final store = await _store();
      await store.queueVehicleCover(
        jobId: _jobId,
        bytes: _coverBytes(),
        mimeType: 'image/jpeg',
        sha256: 'sha',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [offlineStoreProvider.overrideWithValue(store)],
          child: MaterialApp(
            theme: buildTorqueTheme(AppTheme.light),
            home: Scaffold(
              body: TorqueVehiclePhotoBanner(jobId: _jobId, onAdd: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('vehicle-photo-banner-queued')),
        findsOneWidget,
      );
      expect(
        find.text('Saved on this phone. It uploads when you are back online.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('vehicle-photo-banner-add')), findsNothing);
    });
  });
}
