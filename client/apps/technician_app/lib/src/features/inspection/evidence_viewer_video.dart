import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:video_player/video_player.dart';

/// Video playback body for the evidence viewer (T4b): player with
/// play/pause toggle, position/duration and size readouts, and the
/// load-failure banner with retry. Logic ported from the legacy
/// fieldwork viewer; keys preserved.
class EvidenceVideoPlayer extends StatefulWidget {
  const EvidenceVideoPlayer({
    required this.item,
    this.videoControllerFactory,
    super.key,
  });

  final Evidence item;
  final VideoPlayerController Function(String url)? videoControllerFactory;

  @override
  State<EvidenceVideoPlayer> createState() => _EvidenceVideoPlayerState();
}

class _EvidenceVideoPlayerState extends State<EvidenceVideoPlayer> {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _error = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.contentUrl != null && widget.item.contentUrl!.isNotEmpty) {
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
    final type = context.torque.type;
    final controller = _controller;
    final initialized = controller != null && controller.value.isInitialized;
    final totalDuration = initialized
        ? controller.value.duration
        : Duration(milliseconds: widget.item.durationMs ?? 0);
    final position = initialized ? controller.value.position : Duration.zero;
    final aspect = initialized && controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;

    return LayoutBuilder(
      builder: (context, constraints) {
        const reserved = 120.0;
        final maxPlayerHeight = math.max(
          120.0,
          constraints.maxHeight - reserved,
        );
        final playerHeight = math.min(
          (constraints.maxWidth - 32) / aspect,
          maxPlayerHeight,
        );
        final playerWidth = playerHeight * aspect;
        return Padding(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error)
                TorqueBanner(
                  key: const Key('viewer-video-error'),
                  tone: TorqueBannerTone.danger,
                  icon: Icons.error_outline,
                  message: t(TechnicianKeys.commonLoadFailed),
                  action: TorqueButton(
                    key: const Key('viewer-video-retry'),
                    label: t(TechnicianKeys.retry),
                    variant: TorqueButtonVariant.text,
                    onPressed: _initVideo,
                  ),
                )
              else ...[
                Center(
                  child: SizedBox(
                    width: playerWidth,
                    height: playerHeight,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusCard,
                      ),
                      child: AspectRatio(
                        aspectRatio: aspect,
                        child: Container(
                          decoration: BoxDecoration(
                            color: TorquePalette.surfaceMuted,
                            border: Border.all(color: TorquePalette.border),
                            borderRadius: BorderRadius.circular(
                              TorqueTokens.radiusCard,
                            ),
                          ),
                          child: initialized
                              ? VideoPlayer(controller)
                              : Center(
                                  child: _loading
                                      ? const TorqueSkeleton(
                                          width: 48,
                                          height: 48,
                                        )
                                      : const Icon(
                                          Icons.videocam_outlined,
                                          size: 32,
                                          color: TorquePalette.muted,
                                        ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: TorqueTokens.s12),
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: _playing
                          ? t(TechnicianKeys.technicianVideoPause)
                          : t(TechnicianKeys.technicianVideoPlay),
                      excludeSemantics: true,
                      child: TorqueIconButton(
                        key: const Key('viewer-video-toggle'),
                        icon: _playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        tooltip: _playing
                            ? t(TechnicianKeys.technicianVideoPause)
                            : t(TechnicianKeys.technicianVideoPlay),
                        onPressed: _loading ? null : _togglePlay,
                      ),
                    ),
                    const SizedBox(width: TorqueTokens.s12),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${_formatDuration(position)} / ${_formatDuration(totalDuration)}',
                          style: type.bodySm.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _formatBytes(widget.item.bytes),
                        style: type.meta.copyWith(color: TorquePalette.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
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
