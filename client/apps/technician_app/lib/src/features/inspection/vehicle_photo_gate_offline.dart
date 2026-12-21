part of 'vehicle_photo_gate.dart';

/// Offline side of the cover gate (TCH-03/REC-11): keeping a capture that
/// could not be sent and clearing it once the server has the cover. Same
/// library as the gate, split out to stay under the 400-line hygiene cap.
extension _VehiclePhotoGateOffline on _VehiclePhotoGateState {
  /// Persists the captured cover through the offline evidence queue.
  /// Returns true when the capture is safely queued; the caller owns the
  /// UI state (setState) because extensions cannot touch protected members.
  Future<bool> _queueOffline(CapturedEvidence captured, String sha) async {
    try {
      await ref
          .read(offlineStoreProvider)
          .queueVehicleCover(
            jobId: widget.jobId,
            bytes: captured.bytes,
            mimeType: captured.mime,
            sha256: sha,
            capturedAt: captured.capturedAt,
            captureSource: captured.captureSource,
            width: captured.width,
            height: captured.height,
          );
      ref.invalidate(vehicleCoverLocalProvider(widget.jobId));
      return true;
    } on Object {
      return false;
    }
  }

  /// Drops a cover kept locally once the server has it (or on retake).
  Future<void> _discardQueuedCover() async {
    try {
      await ref.read(offlineStoreProvider).deleteVehicleCover(widget.jobId);
      ref.invalidate(vehicleCoverLocalProvider(widget.jobId));
    } on Object {
      // Best effort: the server copy wins in the UI once uploaded.
    }
  }
}
