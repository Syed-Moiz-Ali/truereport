/// Server-aligned evidence validation shared by capture and the upload queue.
///
/// These rules mirror `TechnicianInspectionService` exactly: photo mimes do not
/// include PNG, photos must be at least 640x480, videos 5-10 seconds, and photo
/// and video sources are camera or local file. Keeping them pure makes them
/// testable without a camera, a browser, or a server.
library;

enum EvidenceValidationFailure {
  empty,
  tooLarge,
  resolutionTooLow,
  unsupportedPhotoType,
  unsupportedVideoType,
  unsupportedDocumentType,
  unsupportedType,
  cameraRequired,
  durationUnavailable,
  tooShort,
  tooLong,
  invalidHash,
  duplicate,
}

class EvidenceValidationException implements Exception {
  const EvidenceValidationException(this.failure);

  final EvidenceValidationFailure failure;
}

/// A 4xx the same request cannot get past; auth (401), timeout (408) and
/// throttling (429) stay retryable. Shared by the upload queue, the shared
/// evidence vocabulary and the vehicle-cover gate.
bool isPermanentEvidenceStatus(int? status) {
  if (status == null) {
    return false;
  }
  return status >= 400 &&
      status < 500 &&
      status != 401 &&
      status != 408 &&
      status != 429;
}

const Set<String> photoMimes = <String>{
  'image/jpeg',
  'image/heic',
  'image/heif',
  'image/webp',
};

/// Cover-photo rules for the one report hero; item evidence keeps [photoMimes].
///
/// HEIC/HEIF stay allowed because camera captures can still produce them; the
/// new addition is PNG.
const Set<String> vehiclePhotoMimes = <String>{
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
};

const int maxVehiclePhotoBytes = 8 * 1024 * 1024;
const int minVehiclePhotoWidth = 640;
const int minVehiclePhotoHeight = 480;

const Set<String> videoMimes = <String>{
  'video/mp4',
  'video/webm',
  'video/quicktime',
};

const Set<String> documentMimes = <String>{
  'application/pdf',
  'image/jpeg',
  'image/png',
  'image/heic',
  'image/heif',
  'image/webp',
};

const int maxPhotoBytes = 20 * 1024 * 1024;
// Kept under the 16 MB request-body limit of Microsoft Dev Tunnels so videos
// captured on a phone can also be uploaded while testing through a tunnel.
// The server itself still accepts up to 50 MB per object.
const int maxVideoBytes = 15 * 1024 * 1024;
const int maxDocumentBytes = 20 * 1024 * 1024;

const int minPhotoWidth = 640;
const int minPhotoHeight = 480;

const int minVideoDurationMs = 5000;
// Native camera pickers cap at 10s, but MP4 muxers routinely write 10.05-10.9s
// due to keyframe/audio frame alignment.
const int maxVideoDurationMs = 11000;

bool isSha256Hex(String value) => RegExp(r'^[0-9a-f]{64}$').hasMatch(value);

/// Vehicle-cover validation, deliberately separate from item evidence.
///
/// PNG is allowed here (the backend accepts it for this resource), the size cap
/// is 8 MB, and no duplicate check applies because a job has one cover photo.
EvidenceValidationFailure? validateVehiclePhotoMetadata({
  required String mime,
  required int bytes,
  required String sha256,
  String? captureSource,
  int? width,
  int? height,
}) {
  final normalizedMime = mime.trim().toLowerCase();
  if (!vehiclePhotoMimes.contains(normalizedMime)) {
    return EvidenceValidationFailure.unsupportedPhotoType;
  }
  if (bytes <= 0) {
    return EvidenceValidationFailure.empty;
  }
  if (bytes > maxVehiclePhotoBytes) {
    return EvidenceValidationFailure.tooLarge;
  }
  final source = (captureSource ?? '').trim().toUpperCase();
  if (source != 'CAMERA' && source != 'FILE') {
    return EvidenceValidationFailure.cameraRequired;
  }
  if (width == null ||
      height == null ||
      width < minVehiclePhotoWidth ||
      height < minVehiclePhotoHeight) {
    return EvidenceValidationFailure.resolutionTooLow;
  }
  if (!isSha256Hex(sha256.trim().toLowerCase())) {
    return EvidenceValidationFailure.invalidHash;
  }
  return null;
}

/// Returns the first rule the capture violates, or null when it may be uploaded.
EvidenceValidationFailure? validateEvidenceMetadata({
  required String type,
  required String mime,
  required int bytes,
  required String sha256,
  String? captureSource,
  int? width,
  int? height,
  int? durationMs,
  Iterable<String> existingSha256 = const <String>[],
}) {
  final normalizedType = type.trim().toUpperCase();
  final normalizedMime = mime.trim().toLowerCase();
  final source = (captureSource ?? '').trim().toUpperCase();
  final hash = sha256.trim().toLowerCase();

  final Set<String> allowedMimes;
  final int maxBytes;
  switch (normalizedType) {
    case 'PHOTO':
      allowedMimes = photoMimes;
      maxBytes = maxPhotoBytes;
    case 'VIDEO':
      allowedMimes = videoMimes;
      maxBytes = maxVideoBytes;
    case 'DOCUMENT':
      allowedMimes = documentMimes;
      maxBytes = maxDocumentBytes;
    default:
      return EvidenceValidationFailure.unsupportedType;
  }

  if (!allowedMimes.contains(normalizedMime)) {
    return switch (normalizedType) {
      'PHOTO' => EvidenceValidationFailure.unsupportedPhotoType,
      'VIDEO' => EvidenceValidationFailure.unsupportedVideoType,
      _ => EvidenceValidationFailure.unsupportedDocumentType,
    };
  }
  if (bytes <= 0) {
    return EvidenceValidationFailure.empty;
  }
  if (bytes > maxBytes) {
    return EvidenceValidationFailure.tooLarge;
  }
  if ((normalizedType == 'PHOTO' || normalizedType == 'VIDEO') &&
      source != 'CAMERA' &&
      source != 'FILE') {
    return EvidenceValidationFailure.cameraRequired;
  }
  if (normalizedType == 'PHOTO' &&
      (width == null ||
          height == null ||
          width < minPhotoWidth ||
          height < minPhotoHeight)) {
    return EvidenceValidationFailure.resolutionTooLow;
  }
  if (normalizedType == 'VIDEO') {
    if (durationMs == null || durationMs <= 0) {
      return EvidenceValidationFailure.durationUnavailable;
    }
    if (durationMs < minVideoDurationMs) {
      return EvidenceValidationFailure.tooShort;
    }
    if (durationMs > maxVideoDurationMs) {
      return EvidenceValidationFailure.tooLong;
    }
  }
  if (!isSha256Hex(hash)) {
    return EvidenceValidationFailure.invalidHash;
  }
  for (final existing in existingSha256) {
    if (existing.trim().toLowerCase() == hash) {
      return EvidenceValidationFailure.duplicate;
    }
  }
  return null;
}
