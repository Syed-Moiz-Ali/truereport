import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';
import 'package:technician_app/src/features/inspection/video_compression.dart';
import 'package:technician_app/src/features/inspection/video_duration_probe.dart';

/// Where a photo/video came from. The server stores this as CAMERA or FILE.
enum EvidenceSource { camera, file }

extension EvidenceSourceWire on EvidenceSource {
  String get wire => this == EvidenceSource.camera ? 'CAMERA' : 'FILE';
}

typedef VideoDurationProbe = Future<Duration?> Function(String path);
typedef ImageSizeDecoder = Future<({int width, int height})?> Function(
  List<int> bytes,
);
typedef VideoCompressor = Future<Uint8List?> Function(String path);

class EvidenceCaptureException implements Exception {
  const EvidenceCaptureException(this.failure);

  final EvidenceValidationFailure failure;
}

class CapturedEvidence {
  const CapturedEvidence({
    required this.type,
    required this.bytes,
    required this.mime,
    required this.capturedAt,
    required this.captureSource,
    this.width,
    this.height,
    this.durationMs,
    this.posterBase64,
  });

  final String type;
  final Uint8List bytes;
  final String mime;
  final String capturedAt;
  final String captureSource;
  final int? width;
  final int? height;
  final int? durationMs;
  final String? posterBase64;
}

class EvidenceCaptureService {
  EvidenceCaptureService({
    ImagePicker? picker,
    VideoDurationProbe? durationProbe,
    ImageSizeDecoder? imageSizeDecoder,
    VideoCompressor? videoCompressor,
  }) : _picker = picker ?? ImagePicker(),
       _durationProbe = durationProbe ?? probeVideoDuration,
       _imageSizeDecoder = imageSizeDecoder ?? decodeImageSize,
       _videoCompressor = videoCompressor ?? compressVideoForUpload;

  final ImagePicker _picker;
  final VideoDurationProbe _durationProbe;
  final ImageSizeDecoder _imageSizeDecoder;
  final VideoCompressor _videoCompressor;

  ImageSource _imageSource(EvidenceSource source) =>
      source == EvidenceSource.camera
      ? ImageSource.camera
      : ImageSource.gallery;

  String _mimeFor(XFile file, String fallback) {
    final byPath = mimeForPath(file.path, fallback: '');
    if (byPath.isNotEmpty) {
      return byPath;
    }
    final declared = file.mimeType?.trim().toLowerCase() ?? '';
    if (declared.isNotEmpty && !declared.contains('*')) {
      return declared;
    }
    return fallback;
  }

  Future<CapturedEvidence?> capturePhoto({
    EvidenceSource source = EvidenceSource.camera,
  }) async {
    final file = await _picker.pickImage(
      source: _imageSource(source),
      imageQuality: 88,
      maxWidth: 2400,
    );
    if (file == null) {
      return null;
    }
    return _photoEvidence(file, source);
  }

  /// Captures the one report-cover photo.
  ///
  /// Same picker options as [capturePhoto], but the cover-photo rules allow PNG
  /// and cap at 8 MB. Item evidence rules stay unchanged.
  Future<CapturedEvidence?> captureVehiclePhoto({
    required EvidenceSource source,
  }) async {
    final file = await _picker.pickImage(
      source: _imageSource(source),
      imageQuality: 88,
      maxWidth: 2400,
    );
    if (file == null) {
      return null;
    }
    return _photoEvidence(file, source, vehicleCover: true);
  }

  Future<CapturedEvidence?> recordVideo({
    EvidenceSource source = EvidenceSource.camera,
    bool capturePoster = false,
    Iterable<String> existingSha256 = const <String>[],
  }) async {
    final file = await _picker.pickVideo(
      source: _imageSource(source),
      maxDuration: const Duration(seconds: 10),
    );
    if (file == null) {
      return null;
    }
    final originalBytes = await file.length();
    Uint8List bytes;
    var mime = _mimeFor(file, 'video/mp4');
    // A 10s phone clip can exceed the 16 MB dev-tunnel request limit. Re-encode
    // down to 720p/540p/480p only when the clip is over the upload cap.
    if (originalBytes > maxVideoBytes) {
      final compressed = await _videoCompressor(file.path);
      if (compressed != null && compressed.isNotEmpty) {
        bytes = compressed;
        mime = 'video/mp4';
      } else {
        bytes = await file.readAsBytes();
      }
    } else {
      bytes = await file.readAsBytes();
    }
    Duration? duration;
    try {
      duration = await _durationProbe(
        file.path,
      ).timeout(const Duration(seconds: 8));
    } on TimeoutException {
      duration = null;
    }
    String? poster;
    if (capturePoster) {
      final posterFile = await _picker.pickImage(source: ImageSource.camera);
      if (posterFile != null) {
        poster = base64Encode(await posterFile.readAsBytes());
      }
    }
    final captured = CapturedEvidence(
      type: 'VIDEO',
      bytes: bytes,
      mime: mime,
      capturedAt: DateTime.now().toUtc().toIso8601String(),
      captureSource: source.wire,
      durationMs: duration?.inMilliseconds,
      posterBase64: poster,
    );
    _ensureValid(captured, existingSha256);
    return captured;
  }

  Future<CapturedEvidence?> pickDocument() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'jpg',
        'jpeg',
        'png',
        'heic',
        'heif',
        'webp',
      ],
    );
    if (files.isEmpty) {
      return null;
    }
    final file = files.single;
    final bytes = await file.readAsBytes();
    final mime = mimeForPath(file.name);
    final size = mime.startsWith('image/')
        ? await _imageSizeDecoder(bytes)
        : null;
    final captured = CapturedEvidence(
      type: 'DOCUMENT',
      bytes: bytes,
      mime: mime,
      capturedAt: DateTime.now().toUtc().toIso8601String(),
      captureSource: 'FILE',
      width: size?.width,
      height: size?.height,
    );
    _ensureValid(captured);
    return captured;
  }

  Future<CapturedEvidence> _photoEvidence(
    XFile file,
    EvidenceSource source, {
    bool vehicleCover = false,
  }) async {
    final bytes = await file.readAsBytes();
    final size = await _imageSizeDecoder(bytes);
    final captured = CapturedEvidence(
      type: 'PHOTO',
      bytes: bytes,
      mime: _mimeFor(file, 'image/jpeg'),
      capturedAt: DateTime.now().toUtc().toIso8601String(),
      captureSource: source.wire,
      width: size?.width,
      height: size?.height,
    );
    if (vehicleCover) {
      final failure = validateVehiclePhotoMetadata(
        mime: captured.mime,
        bytes: captured.bytes.length,
        sha256: sha256Hex(captured.bytes),
        captureSource: captured.captureSource,
        width: captured.width,
        height: captured.height,
      );
      if (failure != null) {
        throw EvidenceCaptureException(failure);
      }
    } else {
      _ensureValid(captured);
    }
    return captured;
  }

  void _ensureValid(
    CapturedEvidence captured, [
    Iterable<String> existingSha256 = const <String>[],
  ]) {
    final failure = validateEvidenceMetadata(
      type: captured.type,
      mime: captured.mime,
      bytes: captured.bytes.length,
      sha256: sha256Hex(captured.bytes),
      captureSource: captured.captureSource,
      width: captured.width,
      height: captured.height,
      durationMs: captured.durationMs,
      existingSha256: existingSha256,
    );
    if (failure != null) {
      throw EvidenceCaptureException(failure);
    }
  }
}
