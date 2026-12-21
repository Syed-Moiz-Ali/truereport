import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:technician_app/src/ui_helpers.dart';

import 'item_assessment_controller.dart';
import 'item_assessment_logic.dart';
import 'item_evidence_actions.dart';
import 'item_evidence_section.dart';
import 'item_form_services.dart';
import 'item_issue_section.dart';
import 'item_measurement_section.dart';
import 'item_notes_section.dart';
import 'item_readonly_section.dart';
import 'item_report_line.dart';
import 'item_result_section.dart';
import 'item_skip_reason_section.dart';
import 'item_skip_state.dart';
import 'item_stage_block_section.dart';
import 'measurement_rules.dart';

/// Body composition for the item sheet (T4): instruction/spec, then
/// Result → Measurement → Issue details → Report line → Evidence →
/// Mark prompt → Notes, each headed by a TorqueSectionHeader with
/// hairline dividers. Read-only renders values only + evidence.
class ItemSheetBody extends ConsumerWidget {
  const ItemSheetBody({
    required this.controller,
    required this.readOnly,
    required this.resultRecords,
    required this.actions,
    required this.upload,
    required this.evidenceTypes,
    this.onAnnotate,
    required this.showValidation,
    required this.errorText,
    required this.savedNoteVisible,
    required this.severityLabel,
    required this.markedPhoto,
    required this.markCandidatePresent,
    required this.onSelectResult,
    required this.onUseSuggestion,
    required this.onMark,
    required this.measurementControllerFor,
    required this.measurementFocusFor,
    required this.scoreController,
    required this.scoreFocusNode,
    required this.scoreReasonController,
    required this.scoreReasonFocusNode,
    required this.fieldControllerFor,
    required this.fieldFocusFor,
    required this.onChanged,
    required this.notesController,
    required this.notesFocusNode,
    this.evidenceError,
    super.key,
  });

  final ItemAssessmentController controller;
  final bool readOnly;
  final List<ReferenceRecord>? resultRecords;
  final ItemEvidenceActions actions;
  final EvidenceUploadState upload;
  final List<ReferenceRecord>? evidenceTypes;

  /// Annotate a photo tile (markup); null on read-only boards.
  final ValueChanged<Evidence>? onAnnotate;
  final bool showValidation;
  final String? errorText;
  final bool savedNoteVisible;
  final String? severityLabel;
  final bool markedPhoto;
  final bool markCandidatePresent;
  final ValueChanged<String> onSelectResult;
  final VoidCallback onUseSuggestion;
  final VoidCallback onMark;
  final TextEditingController Function(MeasurementField field, String? index)
  measurementControllerFor;
  final FocusNode? Function(MeasurementField field, String? index)
  measurementFocusFor;
  final TextEditingController scoreController;
  final FocusNode scoreFocusNode;
  final TextEditingController scoreReasonController;
  final FocusNode scoreReasonFocusNode;
  final TextEditingController Function(IssueField field, String? index)
  fieldControllerFor;
  final FocusNode Function(IssueField field, String? index) fieldFocusFor;
  final VoidCallback onChanged;
  final TextEditingController notesController;
  final FocusNode notesFocusNode;
  final String? evidenceError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final language = Localizations.localeOf(context).languageCode;
    final c = controller;
    final item = c.item;
    const divider = Divider(
      height: 1,
      thickness: 1,
      color: TorquePalette.border,
    );
    const gap = SizedBox(height: TorqueTokens.s20);

    final instruction = item.instructionFor(language);
    final spec = item.standardSpecFor(language);

    final evidenceZone = ItemEvidenceSection(
      controller: c,
      upload: upload,
      uploadingSha: actions.uploadingSha,
      failedSha: actions.failedSha,
      interactive: !readOnly,
      onOpen: actions.openEvidence,
      onAnnotate: onAnnotate,
      onDelete: actions.confirmDeleteEvidence,
      loadBytes: (e) => evidenceBytesFor(ref, e),
      onCapturePhoto: () =>
          actions.captureEvidence('PHOTO', evidenceTypes ?? const []),
      onCaptureVideo: () =>
          actions.captureEvidence('VIDEO', evidenceTypes ?? const []),
      onCaptureDocument: c.evidenceRequirement.requiresDocument
          ? () => actions.captureEvidence('DOCUMENT', evidenceTypes ?? const [])
          : null,
      busy:
          upload.stage == EvidenceUploadStage.capturing ||
          upload.stage == EvidenceUploadStage.uploading,
      progressLabel: upload.stage == EvidenceUploadStage.capturing
          ? t(TechnicianKeys.technicianEvidenceStateCapturing)
          : t(TechnicianKeys.technicianEvidenceUploading, {
              'type': evidenceTypeLabel(evidenceTypes, upload.type ?? 'PHOTO'),
            }),
      onCancel: actions.cancelEvidence,
      failed:
          upload.stage == EvidenceUploadStage.failed && upload.failure == null,
      onRetry: actions.retryEvidence,
      error: evidenceError,
      queued: upload.stage == EvidenceUploadStage.queued,
    );

    if (readOnly) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (instruction != null && instruction.isNotEmpty) ...[
            Text(
              t(TechnicianKeys.technicianItemHowToCheck),
              style: type.eyebrow,
            ),
            const SizedBox(height: TorqueTokens.s4),
            Text(
              instruction,
              style: type.bodySm.copyWith(color: TorquePalette.ink2),
            ),
            const SizedBox(height: TorqueTokens.s8),
          ],
          if (spec != null && spec.isNotEmpty) ...[
            Text(
              t(TechnicianKeys.technicianItemPassCriteria),
              style: type.eyebrow,
            ),
            const SizedBox(height: TorqueTokens.s4),
            Text(spec, style: type.meta.copyWith(color: TorquePalette.ink2)),
            const SizedBox(height: TorqueTokens.s8),
          ],
          ItemReadOnlySection(
            controller: c,
            language: language,
            resultRecords: resultRecords,
          ),
          gap,
          divider,
          gap,
          evidenceZone,
        ],
      );
    }

    // gate-allow: codes - presentation preference over served result options, not taxonomy.
    const primaryCodes = [
      'NO_ISSUE_OBSERVED',
      'ATTENTION_RECOMMENDED',
      'DEFECT_FOUND',
    ];
    final primary = [
      for (final code in primaryCodes)
        if (item.resultOptions.contains(code)) code,
    ];
    final rest = [
      for (final code in item.resultOptions)
        if (!primaryCodes.contains(code) &&
            // T-01 config gate: a safety-critical item never offers the
            // skip/unable workflow states (the server rejects them too).
            !(item.safetyCritical &&
                (code == skippedResultCode || code == unableResultCode)))
          code,
    ];
    ItemResultOptionData viewFor(String code) => ItemResultOptionData(
      code: code,
      label: resultLabel(resultRecords, code),
      tone: resultTone(resultRecords, code),
    );

    final measurementPresent =
        item.executableMeasurementFields.isNotEmpty ||
        c.selectedScoreBand != null;
    final reportLine = composeItemReportLine(
      t: t,
      language: language,
      item: item,
      controller: c,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (instruction != null && instruction.isNotEmpty) ...[
          Text(t(TechnicianKeys.technicianItemHowToCheck), style: type.eyebrow),
          const SizedBox(height: TorqueTokens.s4),
          Text(
            instruction,
            style: type.bodySm.copyWith(color: TorquePalette.ink2),
          ),
          const SizedBox(height: TorqueTokens.s8),
        ],
        if (spec != null && spec.isNotEmpty) ...[
          Text(
            t(TechnicianKeys.technicianItemPassCriteria),
            style: type.eyebrow,
          ),
          const SizedBox(height: TorqueTokens.s4),
          Text(spec, style: type.meta.copyWith(color: TorquePalette.ink2)),
          const SizedBox(height: TorqueTokens.s8),
        ],
        if (c.stageBlocked)
          ItemStageBlockSection(
            controller: c,
            enabled: !c.busy,
            onChanged: onChanged,
          )
        else
          ItemResultSection(
            primary: [for (final code in primary) viewFor(code)],
            rest: [for (final code in rest) viewFor(code)],
            selected: c.selectedResultCode,
            moreOptionsLabel: t(TechnicianKeys.technicianItemMoreOptions),
            onSelect: onSelectResult,
            trailingPillLabel: c.selectedResultCode == 'DEFECT_FOUND'
                ? severityLabel
                : null,
            error: c.fieldErrors['resultCode']?.messageFor(language),
          ),
        if (!c.stageBlocked &&
            (c.skipState == ItemSkipState.notApplicable ||
                c.skipState == ItemSkipState.unableToInspect ||
                (c.skipState == ItemSkipState.skippedTemp &&
                    item.stageCode != null))) ...[
          const SizedBox(height: TorqueTokens.s16),
          ItemSkipReasonSection(
            controller: c,
            enabled: !c.busy,
            onChanged: onChanged,
          ),
        ],
        if (c.suggestedResultCode != null &&
            c.suggestedResultCode != c.selectedResultCode) ...[
          const SizedBox(height: TorqueTokens.s12),
          ItemSuggestionNote(
            suggestedLabel: resultLabel(resultRecords, c.suggestedResultCode!),
            suggestedScore: c.suggestedScore,
            onUse: onUseSuggestion,
          ),
        ],
        if (errorText != null) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            key: const Key('item-sheet-error-note'),
            tone: TorqueBannerTone.danger,
            icon: Icons.error_outline,
            message: errorText!,
          ),
        ],
        if (savedNoteVisible) ...[
          const SizedBox(height: TorqueTokens.s12),
          TorqueBanner(
            key: const Key('item-sheet-saved-note'),
            tone: TorqueBannerTone.info,
            icon: Icons.check_circle_outline,
            message: c.savedOffline
                ? t(TechnicianKeys.technicianItemOfflineSaved)
                : t(TechnicianKeys.technicianItemSavedInline),
          ),
        ],
        if (measurementPresent) ...[
          gap,
          divider,
          gap,
          ItemMeasurementSection(
            controller: c,
            language: language,
            showValidation: showValidation,
            enabled: !c.busy,
            measurementControllerFor: measurementControllerFor,
            measurementFocusFor: measurementFocusFor,
            scoreController: scoreController,
            scoreFocusNode: scoreFocusNode,
            scoreReasonController: scoreReasonController,
            scoreReasonFocusNode: scoreReasonFocusNode,
          ),
        ],
        if (item.issueFields.isNotEmpty && c.showIssueDetails) ...[
          gap,
          divider,
          gap,
          ItemIssueSection(
            controller: c,
            language: language,
            showValidation: showValidation,
            enabled: !c.busy,
            controllerFor: fieldControllerFor,
            focusNodeFor: fieldFocusFor,
            onChanged: onChanged,
          ),
        ],
        if (reportLine.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s16),
          ItemReportLinePreview(line: reportLine),
        ],
        gap,
        divider,
        gap,
        evidenceZone,
        if (c.selectedResultCode == 'DEFECT_FOUND' && c.photoCount > 0) ...[
          const SizedBox(height: TorqueTokens.s12),
          ItemMarkPrompt(
            marked: markedPhoto,
            onMark: onMark,
            markCandidatePresent: markCandidatePresent,
          ),
        ],
        if (c.notesVisible) ...[
          gap,
          divider,
          gap,
          ItemNotesSection(
            controller: c,
            notesController: notesController,
            focusNode: notesFocusNode,
            enabled: !c.busy,
          ),
        ],
      ],
    );
  }
}
