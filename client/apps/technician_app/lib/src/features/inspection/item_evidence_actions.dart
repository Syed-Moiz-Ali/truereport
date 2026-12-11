import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_sheet.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/fieldwork/fieldwork_evidence_viewer.dart';
import 'package:technician_app/src/features/inspection/photo_markup_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'item_assessment_controller.dart';
import 'item_form_services.dart';
import 'item_validation.dart';

/// Evidence orchestration for the item sheet (T4): capture -> queue ->
/// result handling, retry/cancel, delete confirm, viewer/markup
/// pushes. Ported 1:1 from the legacy form state; the host widget owns
/// lifecycle + setState, this class owns the async flows.
class ItemEvidenceActions {
  ItemEvidenceActions({
    required this.contextOf,
    required this.ref,
    required this.queue,
    required this.controller,
    required this.jobId,
    required this.item,
    required this.onChanged,
    required this.isMounted,
    required this.setEvidenceError,
    required this.readOnly,
  });

  final BuildContext Function() contextOf;
  final WidgetRef ref;
  final EvidenceUploadQueue queue;
  final ItemAssessmentController controller;
  final String jobId;
  final ChecklistItem item;
  final VoidCallback onChanged;
  final bool Function() isMounted;
  final void Function(String? message) setEvidenceError;
  final bool readOnly;

  String? activeSha;
  String? uploadingSha;
  String? failedSha;
  ({Uint8List bytes, String caption})? markCandidate;
  bool markedPhoto = false;

  EvidenceCaptureService get _service =>
      ref.read(evidenceCaptureServiceProvider);

  Future<void> flushQueuedEvidence() async {
    if (queue.isBusy) {
      return;
    }
    final report = await ref.read(syncServiceProvider).syncAll();
    ref.invalidate(syncQueueStatusProvider);
    if (!isMounted()) {
      return;
    }
    if (report.synced > 0 || report.conflicts > 0) {
      invalidateEvidence();
    }
  }

  Future<void> captureEvidence(
    String type,
    List<ReferenceRecord> evidenceTypes,
  ) async {
    final t = UiStrings.of(contextOf());
    if (queue.isBusy) {
      return;
    }
    final request = await showEvidenceCaptureSheet(
      contextOf(),
      evidenceTypes: evidenceTypes,
      evidenceType: type,
    );
    if (!isMounted() || request == null) {
      return;
    }
    setEvidenceError(null);
    failedSha = null;
    onChanged();
    queue.markCapturing(type);
    try {
      final existing = await existingSha256For(ref, jobId, item.itemCode);
      final CapturedEvidence? captured = switch (type) {
        'PHOTO' => await _service.capturePhoto(source: request.source),
        'VIDEO' => await _service.recordVideo(
          source: request.source,
          existingSha256: existing,
        ),
        _ => await _service.pickDocument(),
      };
      if (captured == null) {
        queue.clearCapturing();
        return;
      }
      activeSha = sha256Hex(captured.bytes);
      uploadingSha = activeSha;
      final result = await queue.enqueue(
        captured,
        captionEn: null,
        captionAr: null,
        existingSha256: existing,
      );
      if (!isMounted()) {
        return;
      }
      await handleEvidenceResult(result);
      if (type == 'PHOTO' &&
          (result.outcome == EvidenceUploadOutcome.uploaded ||
              result.outcome == EvidenceUploadOutcome.queued)) {
        if (!isMounted()) {
          return;
        }
        markCandidate = (bytes: captured.bytes, caption: '');
        markedPhoto = false;
        onChanged();
      }
    } on EvidenceCaptureException catch (error) {
      queue.clearCapturing();
      if (!isMounted()) {
        return;
      }
      setEvidenceError(evidenceFailureCopy(t, error.failure));
      onChanged();
    } on Object catch (error) {
      queue.clearCapturing();
      if (!isMounted()) {
        return;
      }
      setEvidenceError(
        serverEvidenceErrorCopy(
          t,
          error,
          Localizations.localeOf(contextOf()).languageCode,
        ),
      );
      onChanged();
    }
  }

  Future<void> handleEvidenceResult(EvidenceUploadResult result) async {
    final t = UiStrings.of(contextOf());
    switch (result.outcome) {
      case EvidenceUploadOutcome.uploaded:
        uploadingSha = null;
        controller.autoSaveArmed = true;
        if (result.evidence != null) controller.addEvidence(result.evidence!);
        invalidateEvidence();
      case EvidenceUploadOutcome.queued:
        uploadingSha = null;
        controller.autoSaveArmed = true;
        if (result.evidence != null) controller.addEvidence(result.evidence!);
        invalidateEvidence();
        ref.invalidate(syncQueueStatusProvider);
      case EvidenceUploadOutcome.invalid:
        uploadingSha = null;
        failedSha = activeSha;
        setEvidenceError(evidenceFailureCopy(t, result.failure!));
        onChanged();
      case EvidenceUploadOutcome.failed:
        uploadingSha = null;
        failedSha = activeSha;
        setEvidenceError(
          serverEvidenceErrorCopy(
            t,
            result.error!,
            Localizations.localeOf(contextOf()).languageCode,
          ),
        );
        onChanged();
      case EvidenceUploadOutcome.cancelled:
        uploadingSha = null;
    }
  }

  void invalidateEvidence() {
    ref
      ..invalidate(
        technicianEvidenceListProvider((jobId: jobId, itemCode: item.itemCode)),
      )
      ..invalidate(technicianSummaryProvider(jobId))
      ..invalidate(syncQueueStatusProvider);
  }

  Future<void> retryEvidence() async {
    failedSha = null;
    uploadingSha = activeSha;
    final result = await queue.retryLast();
    if (!isMounted()) {
      return;
    }
    await handleEvidenceResult(result);
  }

  void cancelEvidence() {
    queue.cancel();
  }

  Future<void> markCandidateDamage() async {
    final candidate = markCandidate;
    if (candidate == null || queue.isBusy) {
      return;
    }
    setEvidenceError(null);
    onChanged();
    final language = Localizations.localeOf(contextOf()).languageCode;
    try {
      final marked = await Navigator.of(contextOf()).push<MarkedPhoto>(
        MaterialPageRoute(
          builder: (_) => PhotoMarkupPage(
            photoBytes: candidate.bytes,
            title: item.labelFor(language),
          ),
        ),
      );
      if (marked == null || !isMounted()) {
        return;
      }
      markedPhoto = true;
      onChanged();
      await enqueueMarked(
        marked.bytes,
        marked.width,
        marked.height,
        candidate.caption,
      );
    } on Object catch (error) {
      queue.clearCapturing();
      if (!isMounted()) {
        return;
      }
      setEvidenceError(
        serverEvidenceErrorCopy(
          UiStrings.of(contextOf()),
          error,
          Localizations.localeOf(contextOf()).languageCode,
        ),
      );
      onChanged();
    }
  }

  Future<void> confirmDeleteEvidence(Evidence evidence) async {
    final t = UiStrings.of(contextOf());
    final confirmed = await showAppConfirmDialog(
      contextOf(),
      title: t(TechnicianKeys.technicianDeleteEvidence),
      message: t(TechnicianKeys.technicianDeleteEvidenceBody),
      confirmLabel: t(TechnicianKeys.delete),
      cancelLabel: MaterialLocalizations.of(contextOf()).cancelButtonLabel,
      destructive: true,
    );
    if (!confirmed || !isMounted()) {
      return;
    }
    try {
      if (evidence.id.startsWith('local-')) {
        await ref
            .read(offlineStoreProvider)
            .deleteLocalEvidence(evidence.id.substring('local-'.length));
      } else {
        await ref
            .read(technicianApiProvider)
            .deleteEvidence(jobId, evidence.itemCode, evidence.id);
      }
    } on Object catch (error) {
      if (!isMounted()) return;
      setEvidenceError(
        serverEvidenceErrorCopy(
          t,
          error,
          Localizations.localeOf(contextOf()).languageCode,
        ),
      );
      onChanged();
      return;
    }
    controller.removeEvidence(evidence.id);
    invalidateEvidence();
  }

  Future<void> openEvidence(Evidence evidence) async {
    if (!evidence.isPhoto || readOnly) {
      await showEvidenceViewer(
        contextOf(),
        evidence,
        onDelete: readOnly ? null : () => confirmDeleteEvidence(evidence),
      );
      return;
    }
    final bytes = await evidenceBytesFor(ref, evidence);
    if (!isMounted()) {
      return;
    }
    if (bytes == null) {
      setEvidenceError(
        UiStrings.of(contextOf())(TechnicianKeys.commonLoadFailed),
      );
      onChanged();
      return;
    }
    final language = Localizations.localeOf(contextOf()).languageCode;
    final marked = await Navigator.of(contextOf()).push<MarkedPhoto>(
      MaterialPageRoute(
        builder: (_) =>
            PhotoMarkupPage(photoBytes: bytes, title: item.labelFor(language)),
      ),
    );
    if (marked == null || !isMounted()) {
      return;
    }
    markedPhoto = true;
    onChanged();
    await enqueueMarked(
      marked.bytes,
      marked.width,
      marked.height,
      evidence.captionFor(language) ?? '',
    );
  }

  Future<void> enqueueMarked(
    Uint8List bytes,
    int? width,
    int? height,
    String baseCaption,
  ) async {
    final t = UiStrings.of(contextOf());
    queue.markCapturing('PHOTO');
    activeSha = sha256Hex(bytes);
    uploadingSha = activeSha;
    failedSha = null;
    try {
      final existing = await existingSha256For(ref, jobId, item.itemCode);
      final caption = baseCaption.isEmpty
          ? t(TechnicianKeys.technicianMarkupCaption)
          : '$baseCaption · ${t(TechnicianKeys.technicianMarkupCaption)}';
      final captured = CapturedEvidence(
        type: 'PHOTO',
        bytes: bytes,
        mime: 'image/jpeg',
        capturedAt: DateTime.now().toUtc().toIso8601String(),
        captureSource: 'CAMERA',
        width: width,
        height: height,
      );
      final result = await queue.enqueue(
        captured,
        captionEn: caption,
        captionAr: null,
        existingSha256: existing,
      );
      if (!isMounted()) {
        return;
      }
      await handleEvidenceResult(result);
    } on Object catch (error) {
      queue.clearCapturing();
      if (!isMounted()) {
        return;
      }
      uploadingSha = null;
      failedSha = activeSha;
      setEvidenceError(
        serverEvidenceErrorCopy(
          t,
          error,
          Localizations.localeOf(contextOf()).languageCode,
        ),
      );
      onChanged();
    }
  }
}
