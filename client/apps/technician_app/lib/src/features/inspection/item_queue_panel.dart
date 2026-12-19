import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_assessment_controller.dart';

/// Compact upload-queue panel (T4b): pending/failed uploads for this
/// item with retry/cancel; hidden when nothing is pending or failed.
/// Counts live in the header; shell sync strip is not duplicated.
class ItemUploadQueuePanel extends StatefulWidget {
  const ItemUploadQueuePanel({
    required this.controller,
    required this.upload,
    required this.uploadingSha,
    required this.failedSha,
    required this.interactive,
    required this.progressLabel,
    required this.onRetry,
    required this.onCancel,
    required this.onDelete,
    super.key,
  });

  final ItemAssessmentController controller;
  final EvidenceUploadState upload;
  final String? uploadingSha;
  final String? failedSha;
  final bool interactive;
  final String? progressLabel;
  final VoidCallback? onRetry;
  final VoidCallback? onCancel;
  final ValueChanged<Evidence> onDelete;

  @override
  State<ItemUploadQueuePanel> createState() => ItemUploadQueuePanelState();
}

class ItemUploadQueuePanelState extends State<ItemUploadQueuePanel> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final c = widget.controller;
    // The active upload is counted once (as the active row), never
    // also as a queued local row for the same sha.
    final pendingItems = c.evidence
        .where(
          (e) => e.id.startsWith('local-') && e.sha256 != widget.uploadingSha,
        )
        .toList(growable: false);
    final activeBusy =
        widget.upload.stage == EvidenceUploadStage.capturing ||
        widget.upload.stage == EvidenceUploadStage.uploading;
    final failedItem = widget.failedSha == null
        ? null
        : c.evidence.where((e) => e.sha256 == widget.failedSha).firstOrNull;
    // Failed uploads may have no evidence row yet (server-side
    // failure): show a synthetic failed row from queue state.
    final syntheticFailed =
        failedItem == null &&
        widget.failedSha != null &&
        widget.upload.stage == EvidenceUploadStage.failed;
    final pendingCount = pendingItems.length + (activeBusy ? 1 : 0);
    final failedCount = (failedItem != null || syntheticFailed) ? 1 : 0;
    if (pendingCount == 0 && failedCount == 0) {
      return const SizedBox.shrink();
    }
    final countText = [
      if (pendingCount > 0)
        t(TechnicianKeys.technicianEvidencePendingCount, {
          'count': pendingCount,
        }),
      if (failedCount > 0)
        t(TechnicianKeys.technicianEvidenceFailedCount, {'count': failedCount}),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: TorqueTokens.s12),
      child: TorqueSurface(
        key: const Key('evidence-queue-panel'),
        padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const Key('evidence-queue-toggle'),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.centerLeft,
                child: _headerRow(context, t, countText, failedCount),
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: TorqueTokens.s8),
              const Divider(
                height: 1,
                thickness: 1,
                color: TorquePalette.border,
              ),
              const SizedBox(height: TorqueTokens.s8),
              if (activeBusy)
                Row(
                  children: [
                    const Icon(
                      Icons.cloud_upload_outlined,
                      size: 18,
                      color: TorquePalette.warning,
                    ),
                    const SizedBox(width: TorqueTokens.s8),
                    Expanded(
                      child: Text(
                        widget.progressLabel ??
                            t(TechnicianKeys.technicianEvidenceStateUploading),
                        style: type.bodySm,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.upload.total > 0)
                      Text(
                        '${_formatQueueSize(widget.upload.sent)} / ${_formatQueueSize(widget.upload.total)}',
                        style: type.meta.tabular(),
                      ),
                    if (widget.onCancel != null)
                      TorqueIconButton(
                        key: const Key('evidence-queue-cancel'),
                        icon: Icons.close,
                        tooltip: MaterialLocalizations.of(context)
                            .cancelButtonLabel,
                        onPressed: widget.onCancel,
                      ),
                  ],
                ),
              for (final item in pendingItems)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: TorqueTokens.s4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        EvidenceTypeVisual.of(item.type).icon,
                        size: 18,
                        color: TorquePalette.warning,
                      ),
                      const SizedBox(width: TorqueTokens.s8),
                      Expanded(
                        child: Text(
                          t(TechnicianKeys.technicianEvidenceStateQueued),
                          style: type.bodySm,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.interactive)
                        TorqueIconButton(
                          key: ValueKey<String>(
                            'queue-panel-delete-${item.id}',
                          ),
                          icon: Icons.delete_outline,
                          tooltip: t(TechnicianKeys.technicianDeleteEvidence),
                          onPressed: () => widget.onDelete(item),
                        ),
                    ],
                  ),
                ),
              if (failedItem != null || syntheticFailed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    top: TorqueTokens.s4,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 18,
                        color: TorquePalette.danger,
                      ),
                      const SizedBox(width: TorqueTokens.s8),
                      Expanded(
                        child: Text(
                          t(TechnicianKeys.technicianEvidenceStateFailed),
                          style: type.bodySm.copyWith(
                            color: TorquePalette.danger,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.onRetry != null && widget.interactive)
                        TorqueButton(
                          key: const Key('evidence-queue-retry'),
                          label: t(TechnicianKeys.technicianRetryUpload),
                          variant: TorqueButtonVariant.text,
                          onPressed: widget.onRetry,
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Panel header: title, counts and expander. At high text scale the
  /// counts move under the title so nothing is squeezed into a column
  /// of single letters.
  Widget _headerRow(
    BuildContext context,
    UiStrings t,
    String countText,
    int failedCount,
  ) {
    final type = context.torque.type;
    final count = Text(
      countText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: type.meta
          .copyWith(
            color: failedCount > 0
                ? TorquePalette.danger
                : TorquePalette.warning,
            fontWeight: FontWeight.w600,
          )
          .tabular(),
    );
    final chevron = Icon(
      _expanded ? Icons.expand_less : Icons.expand_more,
      size: 20,
      color: TorquePalette.muted,
    );
    final title = Text(
      t(TechnicianKeys.technicianEvidenceQueue),
      style: type.panelTitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: title),
              chevron,
            ],
          ),
          count,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: title),
        count,
        const SizedBox(width: TorqueTokens.s8),
        chevron,
      ],
    );
  }
}

String _formatQueueSize(int bytes) {
  if (bytes >= 1048576) {
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '$bytes B';
}
