import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque_palette.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/pit.dart';
import 'package:video_player/video_player.dart';

/// Read-only Pit Lane evidence viewer for video and documents.
///
/// Photos open [PhotoMarkupPage] instead; this sheet renders video playback
/// controls or attached document metadata inside a light [PitDecisionSheet].
Future<void> showEvidenceViewer(
  BuildContext context,
  Evidence item, {
  VoidCallback? onDelete,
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
    ),
  );
}

/// Pit Lane sheet body for viewing a video or document [Evidence] item.
class EvidenceViewerSheet extends StatefulWidget {
  const EvidenceViewerSheet({
    required this.item,
    required this.onClose,
    this.onDelete,
    this.videoControllerFactory,
    super.key,
  });

  final Evidence item;
  final VoidCallback onClose;
  final VoidCallback? onDelete;
  final VideoPlayerController Function(String url)? videoControllerFactory;

  @override
  State<EvidenceViewerSheet> createState() => _EvidenceViewerSheetState();
}

class _EvidenceViewerSheetState extends State<EvidenceViewerSheet> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _error = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo &&
        widget.item.contentUrl != null &&
        widget.item.contentUrl!.isNotEmpty) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    final url = widget.item.contentUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    final controller =
        widget.videoControllerFactory?.call(url) ??
        VideoPlayerController.networkUrl(Uri.parse(url));
    _controller = controller;
    try {
      await controller.initialize();
      if (!mounted) {
        return;
      }
      controller.addListener(_onVideoTick);
      setState(() {
        _loading = false;
        _playing = controller.value.isPlaying;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  void _onVideoTick() {
    if (!mounted || _controller == null) {
      return;
    }
    final playing = _controller!.value.isPlaying;
    if (playing != _playing) {
      setState(() => _playing = playing);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onVideoTick);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null) {
      setState(() => _playing = !_playing);
      return;
    }
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final title = widget.item.isVideo
        ? t(TechnicianKeys.technicianVideo)
        : t(TechnicianKeys.technicianDocument);

    return PitDecisionSheet(
      eyebrow: t(TechnicianKeys.technicianEvidence),
      title: title,
      wrapContent: true,
      heightFactor: 0.72,
      onClose: widget.onClose,
      onScrimTap: widget.onClose,
      footer: _buildFooter(context, t, pit),
      child: widget.item.isVideo
          ? _buildVideoBody(context, t, pit)
          : _buildDocumentBody(context, t, pit),
    );
  }

  Widget _buildVideoBody(BuildContext context, UiStrings t, PitTheme pit) {
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized;
    final totalDuration = initialized
        ? controller.value.duration
        : Duration(milliseconds: widget.item.durationMs ?? 0);
    final position = initialized ? controller.value.position : Duration.zero;
    final aspect = initialized && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error)
          PitNote(
            key: const Key('viewer-video-error'),
            tone: PitTone.danger,
            icon: Icons.error_outline,
            message: t(TechnicianKeys.commonLoadFailed),
            action: PitButton(
              key: const Key('viewer-video-retry'),
              label: t(TechnicianKeys.retry),
              variant: PitButtonVariant.text,
              onPressed: _initVideo,
            ),
          )
        else ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(pit.radius.card),
            child: AspectRatio(
              aspectRatio: aspect,
              child: Container(
                decoration: BoxDecoration(
                  color: pit.colors.surfaceMuted,
                  border: Border.all(color: pit.colors.border),
                  borderRadius: BorderRadius.circular(pit.radius.card),
                ),
                child: initialized
                    ? VideoPlayer(controller)
                    : Center(
                        child: _loading
                            ? SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: pit.colors.ink2,
                                ),
                              )
                            : Icon(
                                Icons.videocam_outlined,
                                size: pit.space.s32,
                                color: pit.colors.ink2,
                              ),
                      ),
              ),
            ),
          ),
          SizedBox(height: pit.space.s12),
          Row(
            children: [
              PitIconButton(
                key: const Key('viewer-video-toggle'),
                icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                tooltip: _playing
                    ? t(TechnicianKeys.technicianVideoPause)
                    : t(TechnicianKeys.technicianVideoPlay),
                onPressed: _loading ? null : _togglePlay,
              ),
              SizedBox(width: pit.space.s12),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${_formatDuration(position)} / ${_formatDuration(totalDuration)}',
                    style: pit.type.bodySm.copyWith(
                      fontWeight: FontWeight.w600,
                      color: pit.colors.ink,
                    ),
                  ),
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _formatBytes(widget.item.bytes),
                  style: pit.type.meta.copyWith(color: pit.colors.ink2),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDocumentBody(BuildContext context, UiStrings t, PitTheme pit) {
    final subtype = _mimeSubtype(widget.item.mime);
    return Container(
      padding: EdgeInsets.all(pit.space.s16),
      decoration: BoxDecoration(
        color: pit.colors.surfaceMuted,
        borderRadius: BorderRadius.circular(pit.radius.card),
        border: Border.all(color: pit.colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: pit.colors.surface,
              borderRadius: BorderRadius.circular(pit.radius.control),
              border: Border.all(color: pit.colors.border),
            ),
            child: Icon(
              Icons.description_outlined,
              size: pit.space.s24,
              color: pit.colors.ink,
            ),
          ),
          SizedBox(width: pit.space.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$subtype · ${_formatBytes(widget.item.bytes)}',
                    style: pit.type.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: pit.colors.ink,
                    ),
                  ),
                ),
                SizedBox(height: pit.space.s4),
                Text(
                  t(TechnicianKeys.technicianAttachedDocument),
                  style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context, UiStrings t, PitTheme pit) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PitButton(
          key: const Key('viewer-close'),
          label: MaterialLocalizations.of(context).closeButtonLabel,
          variant: PitButtonVariant.tonal,
          expand: true,
          onPressed: widget.onClose,
        ),
        if (widget.onDelete != null) ...[
          SizedBox(height: pit.space.s8),
          PitButton(
            key: const Key('viewer-delete'),
            label: t(TechnicianKeys.technicianDeleteEvidence),
            variant: PitButtonVariant.dangerText,
            expand: true,
            onPressed: widget.onDelete,
          ),
        ],
      ],
    );
  }

  String _mimeSubtype(String? mime) {
    final trimmed = (mime ?? '').trim();
    final parts = trimmed.split('/');
    final subtype = parts.length > 1 ? parts.last.trim() : trimmed;
    return subtype.isEmpty ? 'FILE' : subtype.toUpperCase();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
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
