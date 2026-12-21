/// Widget contract for the evidence thumbnail strip: one tile per capture,
/// type and state badges, open on tile tap, delete on the trailing ×.
library;

import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/item_assessment_controller.dart';
import 'package:technician_app/src/features/inspection/item_evidence_section.dart';
import 'package:technician_app/src/features/inspection/item_evidence_strip.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';

const Map<String, String> _bundle = <String, String>{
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
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemEvidenceCount': '{have} of {need} required',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired':
      'At least {count} more document is required',
  'technicianRetryUpload': 'Retry upload',
  'technicianEvidenceQueue': 'Upload queue',
  'technicianEvidencePendingCount': '{count} pending',
  'technicianEvidenceFailedCount': '{count} failed',
  'vehiclePhotoRetake': 'Retake',
  'technicianMarkPhotoAction': 'Mark photo',
  'technicianEvidenceFailed': 'Upload failed',
  'cancel': 'Cancel',
};

Evidence _evidence({
  required String type,
  String id = 'ev-1',
  String? sha,
  int? durationMs,
  String? mime,
  EvidenceRejection? rejection,
}) => Evidence(
  id: id,
  jobId: 'job-1001',
  itemCode: 'brake_pads_front',
  type: type,
  status: 'RECEIVED',
  mime: mime ?? (type == 'PHOTO' ? 'image/jpeg' : 'video/mp4'),
  bytes: 42,
  sha256: sha ?? 'sha-$id',
  capturedAt: '2026-03-12T09:31:00',
  captureSource: 'CAMERA',
  deviceId: 'test-device',
  width: 100,
  height: 100,
  durationMs: durationMs,
  captionEn: null,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-03-12T09:31:00',
  rejection: rejection,
);

Future<void> _pumpStrip(
  WidgetTester tester, {
  required List<Evidence> items,
  EvidenceUploadState upload = const EvidenceUploadState(),
  String? uploadingSha,
  String? failedSha,
  bool interactive = true,
  ValueChanged<Evidence>? onOpen,
  ValueChanged<Evidence>? onDelete,
  ValueChanged<Evidence>? onRetryFailed,
  ValueChanged<Evidence>? onRetake,
  ValueChanged<Evidence>? onAnnotate,
  Future<Uint8List?> Function(Evidence item)? loadBytes,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 390,
            child: ItemEvidenceStrip(
              items: items,
              upload: upload,
              uploadingSha: uploadingSha,
              failedSha: failedSha,
              interactive: interactive,
              onOpen: onOpen ?? (_) {},
              onDelete: onDelete ?? (_) {},
              loadBytes: loadBytes ?? (_) async => null,
              onRetryFailed: onRetryFailed,
              onRetake: onRetake,
              onAnnotate: onAnnotate,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  group('EvidenceStrip', () {
    testWidgets('renders one tile per capture with its type', (tester) async {
      await _pumpStrip(
        tester,
        items: [
          _evidence(type: 'PHOTO'),
          _evidence(type: 'VIDEO', id: 'ev-2'),
          _evidence(type: 'DOCUMENT', id: 'ev-3'),
        ],
      );

      expect(find.bySemanticsLabel('Photo'), findsOneWidget);
      expect(find.bySemanticsLabel('Video'), findsOneWidget);
      expect(find.bySemanticsLabel('Document'), findsOneWidget);
      expect(find.byIcon(Icons.photo_outlined), findsOneWidget);
      expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
      // The document tile repeats its glyph as the large placeholder.
      expect(find.byIcon(Icons.description_outlined), findsOneWidget);
    });

    testWidgets('served rows carry no state badge', (tester) async {
      await _pumpStrip(tester, items: [_evidence(type: 'PHOTO')]);

      expect(find.text('Uploading'), findsNothing);
      expect(find.text('Queued'), findsNothing);
      expect(find.text('Failed'), findsNothing);
    });

    testWidgets('offline-queued rows badge as queued', (tester) async {
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'VIDEO', id: 'local-abc', durationMs: 15000)],
      );

      expect(find.text('Queued'), findsOneWidget);
      expect(find.text('0:15'), findsOneWidget);
    });

    testWidgets('in-flight rows badge as uploading', (tester) async {
      await _pumpStrip(
        tester,
        items: [
          _evidence(type: 'PHOTO', id: 'ev-1', sha: 'sha-a'),
          _evidence(type: 'PHOTO', id: 'ev-2', sha: 'sha-b'),
        ],
        upload: const EvidenceUploadState(
          stage: EvidenceUploadStage.uploading,
          type: 'PHOTO',
        ),
        uploadingSha: 'sha-b',
      );

      expect(find.text('Uploading'), findsOneWidget);
      expect(find.bySemanticsLabel('Photo, Uploading'), findsOneWidget);
      expect(find.bySemanticsLabel('Photo'), findsOneWidget);
    });

    testWidgets('failed rows badge as failed', (tester) async {
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'PHOTO', id: 'ev-1', sha: 'sha-a')],
        upload: const EvidenceUploadState(stage: EvidenceUploadStage.failed),
        failedSha: 'sha-a',
      );

      expect(find.text('Failed'), findsOneWidget);
    });

    testWidgets(
      'retryable failure retries; a rejection shows the reason only',
      (tester) async {
        Evidence? retried;
        await _pumpStrip(
          tester,
          items: [_evidence(type: 'PHOTO', id: 'ev-1', sha: 'sha-a')],
          upload: const EvidenceUploadState(
            stage: EvidenceUploadStage.failed,
            error: AppFailure(code: 'SENDTIMEOUT', messageKey: 'error.timeout'),
          ),
          failedSha: 'sha-a',
          onRetryFailed: (item) => retried = item,
        );

        expect(find.text('Failed'), findsOneWidget);
        expect(find.byIcon(Icons.refresh), findsOneWidget);
        await tester.tap(find.text('Failed'));
        await tester.pump();
        expect(retried?.id, 'ev-1');

        // 422: the same bytes can never pass, so the reason is surfaced and
        // the retry chip is not offered (replace or delete instead).
        await _pumpStrip(
          tester,
          items: [_evidence(type: 'PHOTO', id: 'ev-2', sha: 'sha-b')],
          upload: const EvidenceUploadState(
            stage: EvidenceUploadStage.failed,
            error: AppFailure(
              code: 'EVIDENCE_INVALID',
              messageKey: 'error.evidence.invalid',
              statusCode: 422,
            ),
          ),
          failedSha: 'sha-b',
          onRetryFailed: (_) {},
        );

        expect(find.text('Rejected'), findsOneWidget);
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp(r'Photo, Rejected, Upload failed')),
          findsOneWidget,
        );
      },
    );

    testWidgets('a persisted rejection shows rejected + reason after restart', (
      tester,
    ) async {
      final rejection = EvidenceRejection.fromFailure(
        const ApiFailure(
          code: 'EVIDENCE_INVALID',
          messageKey: 'error.evidence.invalid',
          statusCode: 422,
          errors: <Map<String, dynamic>>[
            <String, dynamic>{
              'field': 'mime',
              'code': 'UNSUPPORTED',
              'messageEn': 'Unsupported photo type',
              'messageAr': 'نوع الصورة غير مدعوم',
            },
          ],
        ),
      );
      await _pumpStrip(
        tester,
        items: [
          _evidence(
            type: 'PHOTO',
            id: 'local-9',
            sha: 'sha-r',
            rejection: rejection,
          ),
        ],
      );

      // No live queue state: the row alone carries REJECTED + the reason.
      expect(find.text('Rejected'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(r'Photo, Rejected, Unsupported photo type'),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.refresh), findsNothing);
    });

    testWidgets('document tile shows its file subtype', (tester) async {
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'DOCUMENT', mime: 'application/pdf')],
      );

      expect(find.text('PDF'), findsOneWidget);
      expect(find.byIcon(Icons.description_outlined), findsOneWidget);
    });

    testWidgets('tile tap opens, × deletes without opening', (tester) async {
      Evidence? opened;
      Evidence? deleted;
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'PHOTO')],
        onOpen: (item) => opened = item,
        onDelete: (item) => deleted = item,
      );

      await tester.tap(find.bySemanticsLabel('Photo'));
      await tester.pumpAndSettle();
      expect(opened?.id, 'ev-1');
      expect(deleted, isNull);

      opened = null;
      await tester.tap(find.bySemanticsLabel('Delete evidence'));
      await tester.pumpAndSettle();
      expect(deleted?.id, 'ev-1');
      expect(opened, isNull);
    });

    // T4b QA: long-press menu wires Retake/Annotate/Delete distinctly.
    testWidgets('long-press menu wires retake, annotate, delete', (
      tester,
    ) async {
      Evidence? annotated;
      Evidence? retaken;
      Evidence? deleted;
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'PHOTO')],
        onOpen: (_) {},
        onDelete: (item) => deleted = item,
        onRetake: (item) => retaken = item,
        onAnnotate: (item) => annotated = item,
      );

      final tile = find.byKey(const ValueKey<String>('evidence-tile-ev-1'));
      await tester.longPress(tile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('evidence-tile-menu')), findsOneWidget);

      await tester.tap(find.byKey(const Key('evidence-menu-annotate')));
      await tester.pumpAndSettle();
      expect(annotated?.id, 'ev-1');
      expect(retaken, isNull);
      expect(deleted, isNull);

      await tester.longPress(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-menu-retake')));
      await tester.pumpAndSettle();
      expect(retaken?.id, 'ev-1');

      await tester.longPress(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-menu-delete')));
      await tester.pumpAndSettle();
      expect(deleted?.id, 'ev-1');
    });

    testWidgets('read-only hides the delete affordance', (tester) async {
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'PHOTO')],
        interactive: false,
      );

      expect(find.bySemanticsLabel('Delete evidence'), findsNothing);
      expect(find.bySemanticsLabel('Photo'), findsOneWidget);
    });

    testWidgets('photo bytes render the captured thumbnail', (tester) async {
      // A 1x1 transparent PNG: decodes in the test engine, no assets needed.
      const png = <int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82,
      ];
      await _pumpStrip(
        tester,
        items: [_evidence(type: 'PHOTO')],
        loadBytes: (_) async => Uint8List.fromList(png),
      );

      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('ItemEvidenceSection', () {
    Future<void> pumpSection(
      WidgetTester tester, {
      int photos = 0,
      int minPhotos = 1,
      int videos = 0,
      int minVideos = 1,
      int documents = 0,
      int minDocuments = 0,
      VoidCallback? onCaptureDocument,
      bool interactive = true,
      bool busy = false,
      String? progressLabel,
      VoidCallback? onCancel,
      bool failed = false,
      VoidCallback? onRetry,
      String? error,
      bool queued = false,
      double textScale = 1.0,
      String? uploadingSha,
      List<Evidence>? evidenceOverride,
    }) async {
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
            requiredEvidenceType: minDocuments > 0 ? 'DOCUMENT' : null,
          ),
        ],
        issueFields: const [],
        measurementBands: const [],
        assessment: null,
      );
      final controller = ItemAssessmentController(
        item: item,
        readOnly: !interactive,
      )..selectedResultCode = 'ATTENTION_RECOMMENDED';
      controller.setEvidence(
        evidenceOverride ??
            [
              for (var i = 0; i < photos; i++)
                _evidence(type: 'PHOTO', id: 'ev-p$i'),
              for (var i = 0; i < videos; i++)
                _evidence(type: 'VIDEO', id: 'ev-v$i'),
              for (var i = 0; i < documents; i++)
                _evidence(type: 'DOCUMENT', id: 'ev-doc$i'),
            ],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 358,
                child: ItemEvidenceSection(
                  controller: controller,
                  upload: busy
                      ? const EvidenceUploadState(
                          stage: EvidenceUploadStage.uploading,
                          type: 'PHOTO',
                          sent: 45,
                          total: 100,
                        )
                      : const EvidenceUploadState(),
                  uploadingSha: uploadingSha,
                  failedSha: null,
                  interactive: interactive,
                  onOpen: (_) {},
                  onDelete: (_) {},
                  loadBytes: (_) async => null,
                  onCapturePhoto: () {},
                  onCaptureVideo: () {},
                  onCaptureDocument: onCaptureDocument,
                  busy: busy,
                  progressLabel: progressLabel,
                  onCancel: onCancel,
                  failed: failed,
                  onRetry: onRetry,
                  error: error,
                  queued: queued,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'shows Add document when required and hides count when need is 0',
      (tester) async {
        await pumpSection(
          tester,
          photos: 1,
          minPhotos: 1,
          videos: 0,
          minVideos: 1,
          documents: 0,
          minDocuments: 1,
          onCaptureDocument: () {},
        );

        expect(find.text('1 / 1 photos'), findsOneWidget);
        expect(find.text('0 / 1 videos'), findsOneWidget);
        expect(find.text('0 / 1 documents'), findsOneWidget);
        expect(
          find.byKey(const Key('item-evidence-add-photo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('item-evidence-add-video')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('item-evidence-add-document')),
          findsOneWidget,
        );
        expect(
          find.text(
            'At least 1 more video is required\nAt least 1 more document is required',
          ),
          findsOneWidget,
        );

        await pumpSection(
          tester,
          photos: 0,
          minPhotos: 0,
          videos: 0,
          minVideos: 0,
          documents: 0,
          minDocuments: 0,
        );
        // FIX.3/D-FF-03: an explicit all-zero rule is honored exactly —
        // nothing is required, so no requirement chip exists at all.
        expect(
          find.byKey(const ValueKey<String>('evidence-requirement-PHOTO')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('evidence-requirement-VIDEO')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('item-evidence-add-document')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'busy, queued, and failed states wire cancel and retry callbacks',
      (tester) async {
        var cancelled = false;
        await pumpSection(
          tester,
          busy: true,
          progressLabel: 'Uploading Photo',
          onCancel: () => cancelled = true,
        );
        // Shown in the busy progress label and the queue panel row.
        expect(find.text('Uploading Photo'), findsWidgets);
        await tester.tap(find.byKey(const Key('item-evidence-cancel')));
        await tester.pump();
        expect(cancelled, isTrue);

        var retried = false;
        await pumpSection(
          tester,
          failed: true,
          error: 'Upload timed out',
          onRetry: () => retried = true,
          queued: true,
        );
        expect(find.text('Upload timed out'), findsOneWidget);
        expect(
          find.text(
            'Saved on this phone. It uploads when you are back online.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('item-evidence-retry')));
        await tester.pump();
        expect(retried, isTrue);
      },
    );

    testWidgets('read-only hides add tiles and shows no missing note', (
      tester,
    ) async {
      await pumpSection(
        tester,
        photos: 0,
        minPhotos: 1,
        videos: 1,
        minVideos: 1,
        documents: 1,
        interactive: false,
      );

      expect(find.byKey(const Key('item-evidence-add-photo')), findsNothing);
      expect(find.byKey(const Key('item-evidence-add-video')), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('evidence-delete-ev-doc')),
        findsNothing,
      );
      expect(find.text('VIDEO'), findsNothing);
      expect(find.text('MP4'), findsOneWidget);
      // Read-only: no actionable missing-evidence banner.
      expect(find.textContaining('more photo is required'), findsNothing);
    });

    testWidgets(
      '200% text scale renders document tile and summary without overflow',
      (tester) async {
        await pumpSection(
          tester,
          photos: 0,
          minPhotos: 1,
          videos: 0,
          minVideos: 1,
          documents: 0,
          minDocuments: 1,
          onCaptureDocument: () {},
          textScale: 2.0,
        );

        expect(
          find.byKey(const Key('item-evidence-add-document')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    // T4b QA #3: the active upload counts once, not also as queued.
    testWidgets('queue panel counts active upload once', (tester) async {
      final local = _evidence(type: 'PHOTO', id: 'local-1', sha: 'sha-q');
      await pumpSection(
        tester,
        busy: true,
        uploadingSha: 'sha-q',
        evidenceOverride: [local],
      );

      expect(find.byKey(const Key('evidence-queue-panel')), findsOneWidget);
      expect(find.text('1 pending'), findsOneWidget);
      expect(find.text('2 pending'), findsNothing);
    });
  });
}
