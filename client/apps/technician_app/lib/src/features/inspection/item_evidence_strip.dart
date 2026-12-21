import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_evidence_tile.dart';

/// The thumbnail strip for one item's captured evidence, rendered through the
/// shared T-09 tile/state vocabulary.
class ItemEvidenceStrip extends StatelessWidget {
  const ItemEvidenceStrip({
    required this.items,
    required this.upload,
    required this.uploadingSha,
    required this.failedSha,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    this.onRetryFailed,
    this.onRetake,
    this.onAnnotate,
    super.key,
  });

  final List<Evidence> items;
  final EvidenceUploadState upload;
  final String? uploadingSha;
  final String? failedSha;
  final bool interactive;
  final ValueChanged<Evidence> onOpen;
  final ValueChanged<Evidence> onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  /// Retry affordance for a retryable failed tile (null = plain chip).
  final ValueChanged<Evidence>? onRetryFailed;

  /// Long-press menu "Retake" action (null hides the menu entry).
  final ValueChanged<Evidence>? onRetake;

  /// Long-press menu "Annotate" action for photos (null hides entry).
  final ValueChanged<Evidence>? onAnnotate;

  Widget _tile(BuildContext context, Evidence item) {
    final reason = evidenceProblemReason(
      UiStrings.of(context),
      upload,
      Localizations.localeOf(context).languageCode,
      item: item,
    );
    final state = evidenceStateFor(
      item: item,
      upload: upload,
      uploadingSha: uploadingSha,
      failedSha: failedSha,
    );
    return EvidenceTile(
      key: ValueKey<String>('evidence-tile-${item.id}'),
      item: item,
      state: state,
      reason: state.isProblem ? reason : null,
      interactive: interactive,
      onOpen: () => onOpen(item),
      onDelete: () => onDelete(item),
      loadBytes: loadBytes,
      onRetryFailed: onRetryFailed == null ? null : () => onRetryFailed!(item),
      onRetake: onRetake == null ? null : () => onRetake!(item),
      onAnnotate: onAnnotate == null ? null : () => onAnnotate!(item),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s8,
      children: [for (final item in items) _tile(context, item)],
    );
  }
}

/// Long-press overflow menu (T4b): Retake / Annotate / Delete.
void showEvidenceTileMenu(
  BuildContext context, {
  VoidCallback? onRetake,
  VoidCallback? onAnnotate,
  VoidCallback? onDelete,
}) {
  if (onRetake == null && onAnnotate == null && onDelete == null) {
    return;
  }
  final t = UiStrings.of(context);
  showTorqueModal<void>(
    context: context,
    builder: (sheetContext) => Column(
      key: const Key('evidence-tile-menu'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onRetake != null)
          _evidenceMenuRow(
            context,
            key: const Key('evidence-menu-retake'),
            icon: Icons.photo_camera_outlined,
            label: t(TechnicianKeys.vehiclePhotoRetake),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onRetake();
            },
          ),
        if (onAnnotate != null)
          _evidenceMenuRow(
            context,
            key: const Key('evidence-menu-annotate'),
            icon: Icons.edit_outlined,
            label: t(TechnicianKeys.technicianMarkPhotoAction),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onAnnotate();
            },
          ),
        if (onDelete != null)
          _evidenceMenuRow(
            context,
            key: const Key('evidence-menu-delete'),
            icon: Icons.delete_outline,
            label: t(TechnicianKeys.technicianDeleteEvidence),
            danger: true,
            onTap: () {
              Navigator.of(sheetContext).pop();
              onDelete();
            },
          ),
      ],
    ),
  );
}

Widget _evidenceMenuRow(
  BuildContext context, {
  required Key key,
  required IconData icon,
  required String label,
  required VoidCallback onTap,
  bool danger = false,
}) {
  final type = context.torque.type;
  final color = danger ? TorquePalette.danger : TorquePalette.ink;
  return Material(
    color: TorquePalette.surface,
    child: InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: TorqueTokens.s16,
        ),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: TorqueTokens.s12),
            Expanded(
              child: Text(
                label,
                style: type.body.copyWith(color: color),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
