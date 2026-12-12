import 'dart:io';
import 'dart:typed_data';

import 'package:video_player/video_player.dart';

Future<({VideoPlayerController controller, Future<void> Function() release})>
openReviewVideo(Uint8List bytes, String mime) async {
  final directory = await Directory.systemTemp.createTemp('truereport-review-');
  final extension = mime == 'video/webm'
      ? 'webm'
      : mime == 'video/quicktime'
      ? 'mov'
      : 'mp4';
  final file = File('${directory.path}/video.$extension');
  try {
    await file.writeAsBytes(bytes, flush: true);
  } catch (_) {
    await directory.delete(recursive: true);
    rethrow;
  }
  return (
    controller: VideoPlayerController.file(file),
    release: () async {
      if (await directory.exists()) await directory.delete(recursive: true);
    },
  );
}
