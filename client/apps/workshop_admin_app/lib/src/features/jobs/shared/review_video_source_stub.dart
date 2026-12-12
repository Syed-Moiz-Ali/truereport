import 'dart:typed_data';

import 'package:video_player/video_player.dart';

Future<({VideoPlayerController controller, Future<void> Function() release})>
openReviewVideo(Uint8List bytes, String mime) =>
    throw UnsupportedError('Video playback is unavailable on this platform');
