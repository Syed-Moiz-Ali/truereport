/// T-09: the shared evidence vocabulary - state derivation from the queue,
/// requirement slots from item config, badges, count chips and type visuals.
library;

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_requirement.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const Map<String, String> _bundle = <String, String>{
  'technicianPhoto': 'Photo',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianEvidenceStateUploading': 'Uploading',
  'technicianEvidenceStateQueued': 'Queued',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateComplete': 'Complete',
  'rejected': 'Rejected',
  'technicianEvidencePhotoCount': '{count} / {required} photos',
  'technicianEvidenceVideoCount': '{count} / {required} videos',
  'technicianEvidenceDocumentCount': '{count} / {required} documents',
  'technicianEvidenceFailed': 'Upload failed',
};

Evidence _evidence({
  String id = 'ev-1',
  String type = 'PHOTO',
  String? sha,
  int? durationMs,
  String? mime,
}) => Evidence(
  id: id,
  jobId: 'job-1',
  itemCode: 'item-1',
  type: type,
  status: 'RECEIVED',
  mime: mime ?? (type == 'PHOTO' ? 'image/jpeg' : 'video/mp4'),
  bytes: 100,
  sha256: sha ?? 'sha-$id',
  capturedAt: '2026-12-01T09:00:00Z',
  captureSource: 'CAMERA',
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

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  bool rtl = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: rtl
            ? Directionality(textDirection: TextDirection.rtl, child: appChild!)
            : appChild!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  group('evidenceStateFor', () {
    const idle = EvidenceUploadState();

    test('served rows are uploaded, local rows are captured', () {
      expect(
        evidenceStateFor(
          item: _evidence(),
          upload: idle,
          uploadingSha: null,
          failedSha: null,
        ),
        EvidenceState.uploaded,
      );
      expect(
        evidenceStateFor(
          item: _evidence(id: 'local-1'),
          upload: idle,
          uploadingSha: null,
          failedSha: null,
        ),
        EvidenceState.captured,
      );
    });

    test('the in-flight sha is uploading only while the queue is busy', () {
      final item = _evidence(sha: 'sha-a');
      expect(
        evidenceStateFor(
          item: item,
          upload: const EvidenceUploadState(
            stage: EvidenceUploadStage.uploading,
          ),
          uploadingSha: 'sha-a',
          failedSha: null,
        ),
        EvidenceState.uploading,
      );
      expect(
        evidenceStateFor(
          item: item,
          upload: const EvidenceUploadState(stage: EvidenceUploadStage.idle),
          uploadingSha: 'sha-a',
          failedSha: null,
        ),
        EvidenceState.uploaded,
      );
    });

    test('retryable failures stay failed; permanent ones are rejected', () {
      final item = _evidence(sha: 'sha-a');
      EvidenceState stateFor(EvidenceUploadState upload) => evidenceStateFor(
        item: item,
        upload: upload,
        uploadingSha: null,
        failedSha: 'sha-a',
      );

      // Network failure (no status), 5xx, throttling, timeout and auth are
      // all retryable.
      expect(
        stateFor(
          const EvidenceUploadState(
            stage: EvidenceUploadStage.failed,
            error: AppFailure(code: 'NETWORK', messageKey: 'error.network'),
          ),
        ),
        EvidenceState.failed,
      );
      for (final status in <int>[500, 503, 429, 408, 401]) {
        expect(
          stateFor(
            EvidenceUploadState(
              stage: EvidenceUploadStage.failed,
              error: AppFailure(
                code: 'HTTP_$status',
                messageKey: 'error.http',
                statusCode: status,
              ),
            ),
          ),
          EvidenceState.failed,
          reason: 'HTTP $status must stay retryable',
        );
      }
      // A 4xx refusal and a client validation failure cannot pass on retry.
      expect(
        stateFor(
          const EvidenceUploadState(
            stage: EvidenceUploadStage.failed,
            error: AppFailure(
              code: 'EVIDENCE_INVALID',
              messageKey: 'error.evidence.invalid',
              statusCode: 422,
            ),
          ),
        ),
        EvidenceState.rejected,
      );
      expect(
        stateFor(
          const EvidenceUploadState(
            stage: EvidenceUploadStage.failed,
            failure: EvidenceValidationFailure.tooLarge,
          ),
        ),
        EvidenceState.rejected,
      );
    });
  });

  group('evidenceSlotsFor', () {
    test('slots come from the item rules, in capture order', () {
      final slots = evidenceSlotsFor(
        requirement: const EvidenceRequirement(
          minPhotos: 2,
          minVideos: 1,
          requiredEvidenceType: 'DOCUMENT',
          minNotesChars: 0,
        ),
        photos: 1,
        videos: 0,
        documents: 0,
      );
      expect(slots.map((slot) => slot.type), ['PHOTO', 'VIDEO', 'DOCUMENT']);
      expect(slots.map((slot) => slot.required), [2, 1, 1]);
      expect(slots.map((slot) => slot.captured), [1, 0, 0]);
      expect(slots.map((slot) => slot.met), [false, false, false]);
    });

    test('a published all-zero rule yields no slots (nothing is required)', () {
      final slots = evidenceSlotsFor(
        requirement: const EvidenceRequirement(
          minPhotos: 0,
          minVideos: 0,
          requiredEvidenceType: null,
          minNotesChars: 0,
        ),
        photos: 3,
        videos: 1,
        documents: 1,
      );
      expect(slots, isEmpty);
    });

    test('shown count clamps extras but met uses the real count', () {
      const slot = EvidenceRequirementSlot(
        type: 'PHOTO',
        captured: 3,
        required: 1,
      );
      expect(slot.met, isTrue);
      expect(slot.shownCaptured, 1);
    });
  });

  group('EvidenceTypeVisual', () {
    test('maps each served type and falls back to photo', () {
      expect(EvidenceTypeVisual.of('PHOTO').icon, Icons.photo_outlined);
      expect(EvidenceTypeVisual.of('VIDEO').icon, Icons.videocam_outlined);
      expect(
        EvidenceTypeVisual.of('DOCUMENT').icon,
        Icons.description_outlined,
      );
      expect(EvidenceTypeVisual.of('SOMETHING').icon, Icons.photo_outlined);
    });

    test('file short name is the mime subtype in caps', () {
      expect(evidenceFileShortName('application/pdf'), 'PDF');
      expect(evidenceFileShortName('image/jpeg'), 'JPEG');
      expect(evidenceFileShortName(null), 'FILE');
    });
  });

  group('EvidenceStateBadge', () {
    testWidgets('one label per state; uploaded needs no chip', (tester) async {
      await _pump(
        tester,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final state in EvidenceState.values)
              EvidenceStateBadge(key: ValueKey<String>('$state'), state: state),
          ],
        ),
      );

      expect(find.text('Required'), findsOneWidget);
      expect(find.text('Queued'), findsOneWidget);
      expect(find.text('Uploading'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Complete'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('retry is offered for a failure, never for a rejection', (
      tester,
    ) async {
      var retries = 0;
      await _pump(
        tester,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            EvidenceStateBadge(
              key: const ValueKey<String>('failed'),
              state: EvidenceState.failed,
              onTap: () => retries++,
            ),
            EvidenceStateBadge(
              key: const ValueKey<String>('rejected'),
              state: EvidenceState.rejected,
              onTap: () => retries++,
            ),
          ],
        ),
      );

      expect(find.byIcon(Icons.refresh), findsOneWidget);
      final retry = find.byKey(const ValueKey<String>('failed'));
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(44));
      await tester.tap(retry);
      await tester.pump();
      expect(retries, 1);

      await tester.tap(find.byKey(const ValueKey<String>('rejected')));
      await tester.pump();
      expect(retries, 1);
    });

    testWidgets('RTL and 200% render without overflow', (tester) async {
      await _pump(
        tester,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final state in EvidenceState.values)
              EvidenceStateBadge(key: ValueKey<String>('$state'), state: state),
          ],
        ),
        rtl: true,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('EvidenceCountChip', () {
    testWidgets('reads n / m per type and turns done when met', (tester) async {
      await _pump(
        tester,
        const Wrap(
          spacing: 8,
          children: [
            EvidenceCountChip(
              key: ValueKey<String>('photo'),
              slot: EvidenceRequirementSlot(
                type: 'PHOTO',
                captured: 1,
                required: 2,
              ),
            ),
            EvidenceCountChip(
              key: ValueKey<String>('video'),
              slot: EvidenceRequirementSlot(
                type: 'VIDEO',
                captured: 1,
                required: 1,
              ),
            ),
            EvidenceCountChip(
              key: ValueKey<String>('document'),
              slot: EvidenceRequirementSlot(
                type: 'DOCUMENT',
                captured: 0,
                required: 1,
              ),
            ),
          ],
        ),
      );

      expect(find.text('1 / 2 photos'), findsOneWidget);
      expect(find.text('1 / 1 videos'), findsOneWidget);
      expect(find.text('0 / 1 documents'), findsOneWidget);

      Color textColor(String text) =>
          tester.widget<Text>(find.text(text)).style!.color!;
      expect(textColor('1 / 2 photos'), TorquePalette.warning);
      expect(textColor('1 / 1 videos'), TorquePalette.done);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the chips row hides when nothing is required', (tester) async {
      await _pump(tester, const EvidenceRequirementChips(slots: []));
      expect(
        find.byKey(const ValueKey<String>('evidence-requirement-PHOTO')),
        findsNothing,
      );
    });
  });

  group('EvidenceRequiredTile', () {
    testWidgets('shows the type glyph and the required state', (tester) async {
      var tapped = 0;
      await _pump(
        tester,
        EvidenceRequiredTile(type: 'DOCUMENT', onTap: () => tapped++),
      );

      expect(find.byIcon(Icons.description_outlined), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
      expect(find.bySemanticsLabel('Document, Required'), findsOneWidget);
      await tester.tap(find.byType(EvidenceRequiredTile));
      await tester.pump();
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
