import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:video_player/video_player.dart';

import 'evidence_viewer_video.dart';

/// Full-screen light evidence viewer (T4b): zoomable photo, video
/// playback, document summary, metadata row (captured time, type,
/// size), and Annotate / Delete / Close actions (all >= 48px).
Future<void> showEvidenceViewer(
  BuildContext context,
  Evidence item, {
  VoidCallback? onDelete,
  Future<Uint8List?> Function(Evidence item)? loadBytes,
  VoidCallback? onAnnotate,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: TorquePalette.transparent,
    builder: (sheetContext) => EvidenceViewerSheet(
      item: item,
      onClose: () => Navigator.of(sheetContext).pop(),
      onDelete: onDelete == null
          ? null
          : () {
              Navigator.of(sheetContext).pop();
              onDelete();
            },
      loadBytes: loadBytes,
      onAnnotate: onAnnotate,
    ),
  );
}

/// Viewer body for one [Evidence] item (photos zoom, videos play).
class EvidenceViewerSheet extends StatefulWidget {
  const EvidenceViewerSheet({
    required this.item,
    required this.onClose,
    this.onDelete,
    this.loadBytes,
    this.onAnnotate,
    this.transformationController,
    this.videoControllerFactory,
    super.key,
  });

  final Evidence item;
  final VoidCallback onClose;
  final VoidCallback? onDelete;
  final Future<Uint8List?> Function(Evidence item)? loadBytes;
  final VoidCallback? onAnnotate;

  /// Optional zoom controller (tests); owned by the caller when set.
  final TransformationController? transformationController;
  final VideoPlayerController Function(String url)? videoControllerFactory;

  @override
  State<EvidenceViewerSheet> createState() => _EvidenceViewerSheetState();
}

class _EvidenceViewerSheetState extends State<EvidenceViewerSheet> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.item.isPhoto && widget.loadBytes != null) {
      _bytesFuture = widget.loadBytes!(widget.item);
    }
  }

  String _metadataLine(UiStrings t, String language) {
    final captured = DateTime.tryParse(widget.item.capturedAt ?? '');
    final when = captured == null
        ? (widget.item.capturedAt ?? '')
        : '${bayDateLabel(captured, language)} · '
              '${captured.hour.toString().padLeft(2, '0')}:'
              '${captured.minute.toString().padLeft(2, '0')}';
    final typeLabel = widget.item.isPhoto
        ? t(TechnicianKeys.technicianPhoto)
        : widget.item.isVideo
        ? t(TechnicianKeys.technicianVideo)
        : t(TechnicianKeys.technicianDocument);
    final parts = [
      if (when.trim().isNotEmpty) when,
      typeLabel,
      _formatBytes(widget.item.bytes),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final language = Localizations.localeOf(context).languageCode;
    final title = widget.item.isPhoto
        ? t(TechnicianKeys.technicianPhoto)
        : widget.item.isVideo
        ? t(TechnicianKeys.technicianVideo)
        : t(TechnicianKeys.technicianDocument);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height,
      child: ColoredBox(
        color: TorquePalette.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s8,
                TorqueTokens.s8,
                TorqueTokens.s16,
                TorqueTokens.s8,
              ),
              child: Row(
                children: [
                  TorqueIconButton(
                    key: const Key('evidence-viewer-close'),
                    icon: Icons.close,
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    onPressed: widget.onClose,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Text(
                      title,
                      style: type.section.copyWith(
                        fontSize: 17,
                        height: 22 / 17,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: TorquePalette.border),
            Expanded(
              child: widget.item.isPhoto
                  ? _buildPhotoBody(context)
                  : widget.item.isVideo
                  ? _buildVideoBody(context, t)
                  : _buildDocumentBody(context, t),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: TorqueTokens.s16,
                vertical: TorqueTokens.s8,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.schedule_outlined,
                    size: 16,
                    color: TorquePalette.muted,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Text(
                      _metadataLine(t, language),
                      style: type.meta.copyWith(color: TorquePalette.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: TorquePalette.border)),
              ),
              padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.item.isPhoto && widget.onAnnotate != null) ...[
                    TorqueButton(
                      key: const Key('evidence-viewer-annotate'),
                      label: t(TechnicianKeys.technicianMarkPhotoAction),
                      icon: Icons.edit_outlined,
                      variant: TorqueButtonVariant.tonal,
                      expand: true,
                      onPressed: widget.onAnnotate,
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                  ],
                  if (widget.onDelete != null) ...[
                    TorqueButton(
                      key: const Key('viewer-delete'),
                      label: t(TechnicianKeys.technicianDeleteEvidence),
                      icon: Icons.delete_outline,
                      variant: TorqueButtonVariant.danger,
                      expand: true,
                      onPressed: widget.onDelete,
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                  ],
                  TorqueButton(
                    key: const Key('viewer-close'),
                    label: MaterialLocalizations.of(context).closeButtonLabel,
                    variant: TorqueButtonVariant.ghost,
                    expand: true,
                    onPressed: widget.onClose,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoBody(BuildContext context) {
    final type = context.torque.type;
    return LayoutBuilder(
      builder: (context, constraints) => InteractiveViewer(
        key: const Key('evidence-viewer-photo'),
        transformationController: widget.transformationController,
        constrained: false,
        child: SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: Center(
            child: _bytesFuture == null
                ? const Icon(
                    Icons.photo_outlined,
                    size: 48,
                    color: TorquePalette.muted,
                  )
                : FutureBuilder<Uint8List?>(
                    future: _bytesFuture,
                    builder: (context, snapshot) {
                      final bytes = snapshot.data;
                      if (snapshot.connectionState != ConnectionState.done) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const TorqueSkeleton(width: 120, height: 120),
                            const SizedBox(height: TorqueTokens.s12),
                            Text(
                              UiStrings.of(context)(
                                TechnicianKeys.technicianMarkupLoading,
                              ),
                              style: type.meta.copyWith(
                                color: TorquePalette.muted,
                              ),
                            ),
                          ],
                        );
                      }
                      if (snapshot.hasError || bytes == null || bytes.isEmpty) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 40,
                              color: TorquePalette.danger,
                            ),
                            const SizedBox(height: TorqueTokens.s12),
                            Text(
                              UiStrings.of(context)(
                                TechnicianKeys.commonLoadFailed,
                              ),
                              style: type.meta.copyWith(
                                color: TorquePalette.muted,
                              ),
                            ),
                          ],
                        );
                      }
                      return Image.memory(
                        bytes,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoBody(BuildContext context, UiStrings t) {
    return EvidenceVideoPlayer(
      item: widget.item,
      videoControllerFactory: widget.videoControllerFactory,
    );
  }

  Widget _buildDocumentBody(BuildContext context, UiStrings t) {
    final type = context.torque.type;
    final subtype = _mimeSubtype(widget.item.mime);
    return Center(
      child: Container(
        margin: const EdgeInsetsDirectional.all(TorqueTokens.s16),
        padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
        decoration: BoxDecoration(
          color: TorquePalette.surfaceMuted,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
          border: Border.all(color: TorquePalette.border),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: TorquePalette.surface,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
                border: Border.all(color: TorquePalette.border),
              ),
              child: const Icon(
                Icons.description_outlined,
                size: 24,
                color: TorquePalette.ink,
              ),
            ),
            const SizedBox(width: TorqueTokens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '$subtype · ${_formatBytes(widget.item.bytes)}',
                      style: type.body.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s4),
                  Text(
                    t(TechnicianKeys.technicianAttachedDocument),
                    style: type.bodySm.copyWith(color: TorquePalette.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _mimeSubtype(String? mime) {
    final trimmed = (mime ?? '').trim();
    final parts = trimmed.split('/');
    final subtype = parts.length > 1 ? parts.last.trim() : trimmed;
    return subtype.isEmpty ? 'FILE' : subtype.toUpperCase();
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1048576) {
      return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '$bytes B';
  }
}
