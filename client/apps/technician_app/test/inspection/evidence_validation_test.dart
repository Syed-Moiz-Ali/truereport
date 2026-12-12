import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';

/// The client must mirror `TechnicianInspectionService` exactly: video
/// evidence is valid from 5s to 10s. A mismatch in either direction makes
/// uploads impossible (client rejects what the server accepts, or vice versa).
void main() {
  EvidenceValidationFailure? check(int durationMs) => validateEvidenceMetadata(
    type: 'VIDEO',
    mime: 'video/mp4',
    bytes: 1024,
    sha256: 'f' * 64,
    captureSource: 'CAMERA',
    width: 320,
    height: 240,
    durationMs: durationMs,
  );

  group('video duration bounds mirror the server (5s..10s)', () {
    test('4999ms is too short', () {
      expect(check(4999), EvidenceValidationFailure.tooShort);
    });

    test('5000ms is accepted', () {
      expect(check(5000), isNull);
    });

    test('10000ms and 10500ms muxer-rounded 10s clips are accepted', () {
      expect(check(10000), isNull);
      expect(check(10500), isNull);
      expect(check(11000), isNull);
    });

    test('11001ms is too long', () {
      expect(check(11001), EvidenceValidationFailure.tooLong);
    });

    test('missing duration is unavailable, not silently accepted', () {
      expect(
        validateEvidenceMetadata(
          type: 'VIDEO',
          mime: 'video/mp4',
          bytes: 1024,
          sha256: 'f' * 64,
          captureSource: 'CAMERA',
          width: 320,
          height: 240,
        ),
        EvidenceValidationFailure.durationUnavailable,
      );
    });
  });

  group('video bytes cap fits the 16MB tunnel limit', () {
    EvidenceValidationFailure? checkBytes(int bytes) =>
        validateEvidenceMetadata(
          type: 'VIDEO',
          mime: 'video/mp4',
          bytes: bytes,
          sha256: 'f' * 64,
          captureSource: 'CAMERA',
          width: 1280,
          height: 720,
          durationMs: 8000,
        );

    test('the cap is 15 MiB', () {
      expect(maxVideoBytes, 15 * 1024 * 1024);
    });

    test('15 MiB is accepted', () {
      expect(checkBytes(maxVideoBytes), isNull);
    });

    test('one byte over 15 MiB is too large', () {
      expect(checkBytes(maxVideoBytes + 1), EvidenceValidationFailure.tooLarge);
    });
  });

  group('document MIME and size rules', () {
    EvidenceValidationFailure? checkDoc({
      String mime = 'application/pdf',
      int bytes = 1024,
      String source = 'FILE',
    }) => validateEvidenceMetadata(
      type: 'DOCUMENT',
      mime: mime,
      bytes: bytes,
      sha256: 'a' * 64,
      captureSource: source,
    );

    test('accepts PDF and image document mimes up to 20 MiB', () {
      expect(checkDoc(mime: 'application/pdf'), isNull);
      expect(checkDoc(mime: 'image/png'), isNull);
      expect(checkDoc(mime: 'image/jpeg', bytes: maxDocumentBytes), isNull);
    });

    test('rejects unsupported document MIME and oversize documents', () {
      expect(
        checkDoc(mime: 'text/plain'),
        EvidenceValidationFailure.unsupportedDocumentType,
      );
      expect(
        checkDoc(bytes: maxDocumentBytes + 1),
        EvidenceValidationFailure.tooLarge,
      );
    });
  });
}
