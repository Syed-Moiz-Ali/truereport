import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:video_player/video_player.dart';

import '../../../report_pdf_saver.dart';
import 'review_video_source.dart';

class ReviewVideoDialog extends StatefulWidget {
  const ReviewVideoDialog({
    required this.bytes,
    required this.mime,
    required this.filename,
    super.key,
  });
  final Uint8List bytes;
  final String mime;
  final String filename;
  @override
  State<ReviewVideoDialog> createState() => _ReviewVideoDialogState();
}

class _ReviewVideoDialogState extends State<ReviewVideoDialog> {
  VideoPlayerController? _player;
  Future<void> Function()? _release;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    ({VideoPlayerController controller, Future<void> Function() release})?
    source;
    try {
      source = await openReviewVideo(widget.bytes, widget.mime);
      await source.controller.initialize();
      if (!mounted) {
        await source.controller.dispose();
        await source.release();
        return;
      }
      setState(() {
        _player = source!.controller;
        _release = source.release;
      });
    } catch (_) {
      if (source != null) {
        await source.controller.dispose();
        await source.release();
      }
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _disposePlayer() async {
    try {
      await _player?.dispose();
    } finally {
      await _release?.call();
    }
  }

  @override
  void dispose() {
    unawaited(_disposePlayer());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context), player = _player;
    return Dialog(
      child: SizedBox(
        width: 900,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t(WorkshopAdminKeys.technicianVideo),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: t(WorkshopAdminKeys.close),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Flexible(
                child: _failed
                    ? Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(t(WorkshopAdminKeys.commonLoadFailed)),
                      )
                    : player == null
                    ? const SizedBox(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : AspectRatio(
                        aspectRatio: player.value.aspectRatio,
                        child: VideoPlayer(player),
                      ),
              ),
              if (player != null)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: player,
                  builder: (context, value, _) => Row(
                    children: [
                      IconButton(
                        tooltip: t(
                          value.isPlaying
                              ? WorkshopAdminKeys.jobsPauseVideo
                              : WorkshopAdminKeys.jobsPlayVideo,
                        ),
                        onPressed: () =>
                            value.isPlaying ? player.pause() : player.play(),
                        icon: Icon(
                          value.isPlaying ? Icons.pause : Icons.play_arrow,
                        ),
                      ),
                      Expanded(
                        child: VideoProgressIndicator(
                          player,
                          allowScrubbing: true,
                        ),
                      ),
                    ],
                  ),
                ),
              TextButton.icon(
                icon: const Icon(Icons.download),
                label: Text(t(WorkshopAdminKeys.commonDownload)),
                onPressed: () async {
                  try {
                    await saveReviewMedia(
                      widget.bytes,
                      widget.filename,
                      widget.mime,
                    );
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(t(WorkshopAdminKeys.commonLoadFailed)),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
