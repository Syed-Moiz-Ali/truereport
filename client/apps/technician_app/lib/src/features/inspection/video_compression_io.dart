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
  // Start at 540p @ 30fps so a 10s phone clip compresses in one fast pass
  // instead of burning 20-30s on a 720p pass that still exceeds 15 MB.
  const qualities = <VideoQuality>[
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
        frameRate: 30,
      ).timeout(const Duration(seconds: 35));
      final compressedPath = info?.path;
      if (compressedPath == null || compressedPath.isEmpty) {
        continue;
      }
      final file = File(compressedPath);
      final bytes = await file.readAsBytes();
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } on Object {
        // Best-effort temp cleanup.
      }
      if (bytes.length <= maxVideoBytes) {
        return bytes;
      }
    } on Object {
      // Unsupported codecs, timeout, or cancelled native job: try next preset,
      // then fall back to the size validation.
    }
  }
  return null;
}
