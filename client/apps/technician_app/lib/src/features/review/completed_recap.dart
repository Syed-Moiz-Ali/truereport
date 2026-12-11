import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'score_grade_block.dart';

/// Presentational Torque handover recap (T5): emerald success mark,
/// "Job complete" + served job reference, the served status chip
/// (neutral "Status unavailable" when the server sent none — never
/// an invented status), the shared [ScoreGradeBlock], items
/// done/total, the served issue count, the signature-captured line
/// when the served summary carries no signature blocker, and the
/// "Back to bay" primary with a ghost "View summary".
class CompletedRecap extends StatelessWidget {
  const CompletedRecap({
    required this.loading,
    required this.hasError,
    required this.errorBody,
    required this.retryLabel,
    required this.onRetry,
    required this.title,
    required this.reference,
    required this.statusLabel,
    required this.statusTone,
    required this.statusUnavailableLabel,
    required this.score,
    required this.gradeCode,
    required this.gradeLabel,
    required this.notGradedLabel,
    required this.itemsLineLabel,
    required this.vehicleLabel,
    required this.vehicleValue,
    required this.plateValue,
    required this.issueCountLabel,
    required this.issueCount,
    required this.signatureCaptured,
    required this.signatureCapturedLabel,
    required this.primaryLabel,
    required this.onPrimary,
    required this.viewSummaryLabel,
    required this.onViewSummary,
    super.key,
  });

  static const double maxWidth = 640;

  final bool loading;
  final bool hasError;
  final String errorBody;
  final String retryLabel;
  final VoidCallback onRetry;

  final String title;
  final String reference;

  /// Served status label; null when the server sent no usable status.
  final String? statusLabel;
  final TorqueStatusTone statusTone;
  final String statusUnavailableLabel;

  final int? score;
  final String? gradeCode;
  final String gradeLabel;
  final String notGradedLabel;
  final String? itemsLineLabel;

  final String vehicleLabel;
  final String vehicleValue;
  final String plateValue;
  final String issueCountLabel;
  final int? issueCount;
  final bool signatureCaptured;
  final String signatureCapturedLabel;

  final String primaryLabel;
  final VoidCallback onPrimary;
  final String viewSummaryLabel;
  final VoidCallback onViewSummary;

  Widget _successMark() {
    return Container(
      key: const Key('completed-success-mark'),
      width: 96,
      height: 96,
      decoration: const BoxDecoration(
        color: TorquePalette.successSoft,
        shape: BoxShape.circle,
      ),
      child: const Icon(
        Icons.check_rounded,
        size: 48,
        color: TorquePalette.success,
      ),
    );
  }

  Widget _receiptRow(
    BuildContext context, {
    required String label,
    required String value,
    bool tabular = false,
  }) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final valueStyle = type.body.copyWith(color: TorquePalette.ink);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: type.bodySm.copyWith(color: TorquePalette.muted),
          ),
        ),
        const SizedBox(width: TorqueTokens.s12),
        Expanded(
          flex: 6,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              textAlign: rtl ? TextAlign.right : TextAlign.left,
              style: tabular ? valueStyle.tabular() : valueStyle,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;

    if (loading) {
      return Scaffold(
        backgroundColor: TorquePalette.canvas,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(TorqueTokens.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: TorqueSkeleton(width: 96, height: 96, radius: 48),
                    ),
                    SizedBox(height: TorqueTokens.s24),
                    Center(child: TorqueSkeleton(width: 220, height: 28)),
                    SizedBox(height: TorqueTokens.s12),
                    Center(child: TorqueSkeleton(width: 140, height: 18)),
                    SizedBox(height: TorqueTokens.s24),
                    TorqueSkeleton(height: 160),
                    SizedBox(height: TorqueTokens.s24),
                    TorqueSkeleton(height: 56),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (hasError) {
      return Scaffold(
        backgroundColor: TorquePalette.canvas,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(TorqueTokens.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TorqueError(
                      message: errorBody,
                      retryLabel: retryLabel,
                      onRetry: onRetry,
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                    TorqueButton(
                      key: const Key('completed-back-to-jobs'),
                      label: primaryLabel,
                      variant: TorqueButtonVariant.ghost,
                      expand: true,
                      onPressed: onPrimary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final hasStatus = (statusLabel ?? '').trim().isNotEmpty;
    final receiptRows = <Widget>[
      if (vehicleValue.trim().isNotEmpty)
        _receiptRow(context, label: vehicleLabel, value: vehicleValue.trim()),
      if (plateValue.trim().isNotEmpty)
        _receiptRow(
          context,
          label: t(TechnicianKeys.technicianSummaryPlate),
          value: plateValue.trim(),
          tabular: true,
        ),
      if (issueCount != null)
        _receiptRow(
          context,
          label: issueCountLabel,
          value: '$issueCount',
          tabular: true,
        ),
      if (signatureCaptured)
        _receiptRow(
          context,
          label: t(TechnicianKeys.technicianSignature),
          value: signatureCapturedLabel,
        ),
    ];

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(TorqueTokens.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _successMark()),
                  const SizedBox(height: TorqueTokens.s24),
                  Text(title, textAlign: TextAlign.center, style: type.display),
                  if (reference.trim().isNotEmpty) ...[
                    const SizedBox(height: TorqueTokens.s8),
                    Text(
                      reference.trim(),
                      textAlign: TextAlign.center,
                      style: type.meta
                          .copyWith(color: TorquePalette.muted)
                          .tabular(),
                    ),
                  ],
                  const SizedBox(height: TorqueTokens.s12),
                  Center(
                    child: TorqueStatusChip(
                      key: const Key('completed-status-pill'),
                      label: hasStatus
                          ? statusLabel!.trim()
                          : statusUnavailableLabel,
                      tone: hasStatus ? statusTone : TorqueStatusTone.neutral,
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s24),
                  ScoreGradeBlock(
                    key: const Key('completed-score-block'),
                    score: score,
                    gradeCode: gradeCode,
                    label: gradeLabel,
                    notGradedLabel: notGradedLabel,
                  ),
                  if ((itemsLineLabel ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: TorqueTokens.s12),
                    ScoreItemsLine(label: itemsLineLabel!.trim()),
                  ],
                  if (receiptRows.isNotEmpty) ...[
                    const SizedBox(height: TorqueTokens.s24),
                    TorqueSurface(
                      key: const Key('completed-receipt'),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: TorqueTokens.s16,
                        vertical: TorqueTokens.s12,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < receiptRows.length; i++) ...[
                            if (i > 0) ...[
                              const SizedBox(height: TorqueTokens.s12),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: TorquePalette.border,
                              ),
                              const SizedBox(height: TorqueTokens.s12),
                            ],
                            receiptRows[i],
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: TorqueTokens.s24),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('completed-back-to-jobs'),
                        label: primaryLabel,
                        expand: true,
                        onPressed: onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: TorqueButton(
                        key: const Key('completed-view-summary'),
                        label: viewSummaryLabel,
                        variant: TorqueButtonVariant.ghost,
                        expand: true,
                        onPressed: onViewSummary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
