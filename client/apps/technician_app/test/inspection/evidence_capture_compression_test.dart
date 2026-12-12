import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_validation.dart';

class _FakePicker extends ImagePicker {
  _FakePicker(this.file);

  final XFile file;

  @override
  Future<XFile?> pickVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async => file;
}

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('evidence-video');
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('oversized video is re-encoded before it is validated', () async {
    final original = File('${directory.path}/clip.mp4');
    await original.writeAsBytes(Uint8List(maxVideoBytes + 1));
    final compressed = Uint8List(2048);
    var calls = 0;

    final service = EvidenceCaptureService(
      picker: _FakePicker(XFile(original.path)),
      durationProbe: (_) async => const Duration(seconds: 8),
      videoCompressor: (_) async {
        calls += 1;
        return compressed;
      },
    );

    final captured = await service.recordVideo();

    expect(calls, 1, reason: 'the oversized clip must be re-encoded');
    expect(captured, isNotNull);
    expect(captured!.bytes.length, compressed.length);
    expect(captured.mime, 'video/mp4');
    expect(captured.durationMs, 8000);
  });

  test('video inside the cap is uploaded unchanged', () async {
    final original = File('${directory.path}/small.mp4');
    await original.writeAsBytes(Uint8List(4096));
    var calls = 0;

    final service = EvidenceCaptureService(
      picker: _FakePicker(XFile(original.path)),
      durationProbe: (_) async => const Duration(seconds: 8),
      videoCompressor: (_) async {
        calls += 1;
        return Uint8List(16);
      },
    );

    final captured = await service.recordVideo();

    expect(calls, 0, reason: 'a clip already inside the cap is not touched');
    expect(captured, isNotNull);
    expect(captured!.bytes.length, 4096);
  });

  test('video still too large after compression surfaces tooLarge', () async {
    final original = File('${directory.path}/huge.mp4');
    await original.writeAsBytes(Uint8List(maxVideoBytes + 1));

    final service = EvidenceCaptureService(
      picker: _FakePicker(XFile(original.path)),
      durationProbe: (_) async => const Duration(seconds: 8),
      videoCompressor: (_) async => Uint8List(maxVideoBytes + 1),
    );

    expect(
      () => service.recordVideo(),
      throwsA(
        isA<EvidenceCaptureException>().having(
          (error) => error.failure,
          'failure',
          EvidenceValidationFailure.tooLarge,
        ),
      ),
    );
  });
}
