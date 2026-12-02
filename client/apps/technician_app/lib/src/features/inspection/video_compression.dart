/// Platform bridge for re-encoding oversized evidence videos.
///
/// The web/stub build returns null so the normal size validation reports the
/// failure; native builds use the `video_compress` plugin.
library;

export 'video_compression_stub.dart'
    if (dart.library.io) 'video_compression_io.dart';
