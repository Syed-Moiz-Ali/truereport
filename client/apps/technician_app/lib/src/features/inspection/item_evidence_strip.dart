import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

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

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s8,
      children: [
        for (final item in items)
          _EvidenceTile(
            key: ValueKey<String>('evidence-tile-${item.id}'),
            item: item,
            state: tileStateFor(
              item: item,
              upload: upload,
              uploadingSha: uploadingSha,
              failedSha: failedSha,
            ),
            interactive: interactive,
            onOpen: () => onOpen(item),
            onDelete: () => onDelete(item),
            loadBytes: loadBytes,
          ),
      ],
    );
  }
}

enum EvidenceTileState { uploading, queued, failed, ready }

EvidenceTileState tileStateFor({
  required Evidence item,
  required EvidenceUploadState upload,
  required String? uploadingSha,
  required String? failedSha,
}) {
  final sha = item.sha256;
  if (uploadingSha != null &&
      sha != null &&
      uploadingSha == sha &&
      (upload.stage == EvidenceUploadStage.capturing ||
          upload.stage == EvidenceUploadStage.uploading)) {
    return EvidenceTileState.uploading;
  }
  if (failedSha != null && sha != null && failedSha == sha) {
    return EvidenceTileState.failed;
  }
  if (item.id.startsWith('local-')) {
    return EvidenceTileState.queued;
  }
  return EvidenceTileState.ready;
}

class _EvidenceTile extends StatefulWidget {
  const _EvidenceTile({
    required this.item,
    required this.state,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    super.key,
  });

  final Evidence item;
  final EvidenceTileState state;
  final bool interactive;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  @override
  State<_EvidenceTile> createState() => _EvidenceTileState();
}

class _EvidenceTileState extends State<_EvidenceTile> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.item.isPhoto) {
      _bytesFuture = widget.loadBytes(widget.item);
    }
  }

  String _badgeLabel(UiStrings t, EvidenceTileState state) {
    return switch (state) {
      EvidenceTileState.uploading => t(
        TechnicianKeys.technicianEvidenceStateUploading,
      ),
      EvidenceTileState.queued => t(
        TechnicianKeys.technicianEvidenceStateQueued,
      ),
      EvidenceTileState.failed => t(
        TechnicianKeys.technicianEvidenceStateFailed,
      ),
      EvidenceTileState.ready => '',
    };
  }

  String _documentShortName(Evidence item) {
    final mime = (item.mime ?? '').trim();
    final parts = mime.split('/');
    final subtype = parts.length > 1 ? parts.last.trim() : mime;
    return subtype.isEmpty ? 'FILE' : subtype.toUpperCase();
  }

  String _formatDuration(int ms) {
    final totalSeconds = (ms / 1000).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final badge = _badgeLabel(t, widget.state);
    final IconData typeIcon = widget.item.isPhoto
        ? Icons.photo_outlined
        : widget.item.isVideo
        ? Icons.videocam_outlined
        : Icons.description_outlined;
    final String typeLabel = widget.item.isPhoto
        ? t(TechnicianKeys.technicianPhoto)
        : widget.item.isVideo
        ? t(TechnicianKeys.technicianVideo)
        : t(TechnicianKeys.technicianDocument);
    final durationLabel = widget.item.isVideo && widget.item.durationMs != null
        ? _formatDuration(widget.item.durationMs!)
        : '';
    final bottomBadge = badge.isNotEmpty ? badge : durationLabel;
    final borderColor = switch (widget.state) {
      EvidenceTileState.queued => TorquePalette.warning,
      EvidenceTileState.failed => TorquePalette.danger,
      _ => TorquePalette.border,
    };
    final borderWidth = widget.state == EvidenceTileState.ready ? 1.0 : 2.0;

    return SizedBox(
      width: 80,
      height: 80,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: badge.isEmpty ? typeLabel : '$typeLabel, $badge',
              child: Material(
                color: TorquePalette.surfaceMuted,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                child: InkWell(
                  onTap: widget.onOpen,
                  borderRadius: BorderRadius.circular(
                    TorqueTokens.radiusControl,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusControl,
                      ),
                      border: Border.all(
                        color: borderColor,
                        width: borderWidth,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusControl,
                      ),
                      child: _bytesFuture == null
                          ? widget.item.isDocument
                                ? ExcludeSemantics(
                                    child: Padding(
                                      padding:
                                          const EdgeInsetsDirectional.symmetric(
                                            horizontal: TorqueTokens.s4,
                                          ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            typeIcon,
                                            size: 24,
                                            color: TorquePalette.ink2,
                                          ),
                                          const SizedBox(height: 2),
                                          Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              _documentShortName(widget.item),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              textAlign: TextAlign.center,
                                              style: type.micro.copyWith(
                                                color: TorquePalette.ink,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Icon(
                                      typeIcon,
                                      size: 24,
                                      color: TorquePalette.ink2,
                                    ),
                                  )
                          : FutureBuilder<Uint8List?>(
                              future: _bytesFuture,
                              builder: (context, snapshot) {
                                final bytes = snapshot.data;
                                if (bytes == null || bytes.isEmpty) {
                                  return Center(
                                    child: Icon(
                                      typeIcon,
                                      size: 24,
                                      color: TorquePalette.ink2,
                                    ),
                                  );
                                }
                                return Image.memory(
                                  bytes,
                                  fit: BoxFit.cover,
                                  gaplessPlayback: true,
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.interactive)
            PositionedDirectional(
              top: -8,
              end: -8,
              child: Semantics(
                button: true,
                label: t(TechnicianKeys.technicianDeleteEvidence),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey<String>('evidence-delete-${widget.item.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onDelete,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    color: TorquePalette.transparent,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: TorquePalette.ink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 14,
                        color: TorquePalette.surface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (durationLabel.isNotEmpty && badge.isNotEmpty)
            PositionedDirectional(
              start: 4,
              top: 4,
              child: _MiniBadge(text: durationLabel, danger: false),
            ),
          if (bottomBadge.isNotEmpty)
            PositionedDirectional(
              start: 4,
              end: 4,
              bottom: 4,
              child: _MiniBadge(
                text: bottomBadge,
                danger: widget.state == EvidenceTileState.failed,
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.text, required this.danger});

  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: danger
            ? TorquePalette.dangerSoft
            : TorquePalette.ink.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPlate),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: type.micro.copyWith(
          color: danger ? TorquePalette.danger : TorquePalette.surface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
