import 'dart:io';
import 'dart:typed_data';

import 'package:video_compress/video_compress.dart';

import 'evidence_validation.dart';

/// Re-encodes an oversized camera clip at progressively lower resolutions
/// until it fits [maxVideoBytes].
///
/// Returns null when the plugin cannot compress the file or every attempt is
/// still too large; the caller then surfaces the normal too-large validation
/// instead of uploading something the tunnel/proxy will reject with a 413.
Future<Uint8List?> compressVideoForUpload(String path) async {
  const qualities = <VideoQuality>[
    VideoQuality.Res1280x720Quality,
    VideoQuality.Res960x540Quality,
    VideoQuality.Res640x480Quality,
  ];
  for (final quality in qualities) {
    try {
      final info = await VideoCompress.compressVideo(
        path,
        quality: quality,
        deleteOrigin: false,
        includeAudio: true,
      );
      final compressedPath = info?.path;
      if (compressedPath == null || compressedPath.isEmpty) {
        continue;
      }
      final bytes = await File(compressedPath).readAsBytes();
      if (bytes.length <= maxVideoBytes) {
        return bytes;
      }
    } on Object {
      // Unsupported codecs or a cancelled native job: try the next preset,
      // then fall back to the size validation.
    }
  }
  return null;
}
