import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_state.dart';
import 'package:technician_app/src/features/inspection/evidence_state_widgets.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'item_evidence_strip.dart';

/// One captured evidence artifact in the shared T-09 state vocabulary.
/// Photo bytes preview, video/document show their type glyph; the state
/// badge and the retry affordance come from [EvidenceState].
class EvidenceTile extends StatefulWidget {
  const EvidenceTile({
    required this.item,
    required this.state,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    this.reason,
    this.onRetryFailed,
    this.onRetake,
    this.onAnnotate,
    super.key,
  });

  final Evidence item;
  final EvidenceState state;
  final bool interactive;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  /// Why the upload failed/was rejected (shown to the screen reader and
  /// carried by the section banner).
  final String? reason;
  final VoidCallback? onRetryFailed;
  final VoidCallback? onRetake;
  final VoidCallback? onAnnotate;

  @override
  State<EvidenceTile> createState() => _EvidenceTileState();
}

class _EvidenceTileState extends State<EvidenceTile> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.item.isPhoto) {
      _bytesFuture = widget.loadBytes(widget.item);
    }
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
    final visual = EvidenceTypeVisual.of(widget.item.type);
    final stateLabelKey = widget.state.labelKey;
    final stateLabel = stateLabelKey == null ? '' : t(stateLabelKey);
    final badgeLabelKey = widget.state.badgeLabelKey;
    final badgeLabel = badgeLabelKey == null ? '' : t(badgeLabelKey);
    final typeLabel = t(visual.labelKey);
    final reason = widget.reason;
    final semantics = [
      typeLabel,
      if (stateLabel.isNotEmpty && widget.state != EvidenceState.uploaded)
        stateLabel,
      if (widget.state == EvidenceState.rejected && reason != null) reason,
    ].join(', ');
    final durationLabel = widget.item.isVideo && widget.item.durationMs != null
        ? _formatDuration(widget.item.durationMs!)
        : '';
    final borderColor = switch (widget.state) {
      EvidenceState.captured ||
      EvidenceState.uploading ||
      EvidenceState.failed ||
      EvidenceState.required => TorquePalette.warning,
      EvidenceState.rejected => TorquePalette.danger,
      EvidenceState.uploaded => TorquePalette.border,
    };
    final borderWidth = widget.state == EvidenceState.uploaded ? 1.0 : 2.0;

    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: semantics,
              child: Material(
                color: TorquePalette.surfaceMuted,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                child: InkWell(
                  onTap: widget.onOpen,
                  onLongPress: () => showEvidenceTileMenu(
                    context,
                    onRetake: widget.onRetake,
                    onAnnotate: widget.item.isPhoto ? widget.onAnnotate : null,
                    onDelete: widget.interactive ? widget.onDelete : null,
                  ),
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
                                      padding: const EdgeInsetsDirectional.only(
                                        start: TorqueTokens.s4,
                                        end: TorqueTokens.s4,
                                        bottom: 14,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            visual.icon,
                                            size: 24,
                                            color: TorquePalette.ink2,
                                          ),
                                          // A state badge owns the bottom
                                          // band; the subtype is then only
                                          // announced, not drawn.
                                          if (badgeLabel.isEmpty) ...[
                                            const SizedBox(height: 2),
                                            Directionality(
                                              textDirection: TextDirection.ltr,
                                              child: Text(
                                                evidenceFileShortName(
                                                  widget.item.mime,
                                                ),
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
                                        ],
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Icon(
                                      visual.icon,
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
                                      visual.icon,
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
          if (durationLabel.isNotEmpty && badgeLabel.isNotEmpty)
            PositionedDirectional(
              start: 4,
              top: 4,
              child: _DurationBadge(text: durationLabel),
            ),
          if (badgeLabel.isNotEmpty || durationLabel.isNotEmpty)
            PositionedDirectional(
              start: 4,
              end: 4,
              bottom: 4,
              child: badgeLabel.isEmpty
                  ? _DurationBadge(text: durationLabel)
                  : EvidenceStateBadge(
                      state: widget.state,
                      onTap: widget.state.canRetry
                          ? widget.onRetryFailed
                          : null,
                    ),
            ),
        ],
      ),
    );
  }
}

/// Neutral dark chip for non-state metadata (video length).
class _DurationBadge extends StatelessWidget {
  const _DurationBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: TorquePalette.ink.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(TorqueTokens.radiusPlate),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: context.torque.type.micro.copyWith(
            color: TorquePalette.surface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
