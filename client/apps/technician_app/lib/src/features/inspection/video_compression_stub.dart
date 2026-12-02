import 'dart:typed_data';

/// No native compressor on this platform; the caller keeps the original bytes
/// and the regular size validation reports the failure.
Future<Uint8List?> compressVideoForUpload(String path) async => null;
