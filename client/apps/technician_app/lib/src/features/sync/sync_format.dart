import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Humanized singular/plural count of pending changes (e.g. `1 change` / `2 changes`).
String syncChangeCountLabel(UiStrings t, int count) {
  return count == 1
      ? t(TechnicianKeys.technicianSyncChange, {'count': count})
      : t(TechnicianKeys.technicianSyncChanges, {'count': count});
}

/// Post-sync result line with singular/plural agreement.
String syncAppliedLabel(UiStrings t, int count) {
  return count == 1
      ? t(TechnicianKeys.technicianSyncAppliedOne)
      : t(TechnicianKeys.technicianSyncApplied, {'count': count});
}

/// Humanized singular/plural count of conflicts (e.g. `1 conflict` / `2 conflicts`).
String syncConflictCountLabel(UiStrings t, int count) {
  return count == 1
      ? t(TechnicianKeys.technicianConflictSingle, {'count': count})
      : t(TechnicianKeys.technicianSyncConflictsCount, {'count': count});
}

/// Scoped counter for the conflict detail top bar (e.g. `1 of 2 total`).
String syncConflictCounterLabel(
  UiStrings t, {
  required int index,
  required int total,
}) {
  return t(TechnicianKeys.technicianConflictCounter, {
    'index': index,
    'total': total,
  });
}

/// Human operation title in the Torque outbox.
String syncOperationTitle(UiStrings t, String type) {
  switch (type.replaceAll('_clean', '')) {
    case 'assessment':
      return t(TechnicianKeys.technicianSyncTypeInspection);
    case 'evidence':
      return t(TechnicianKeys.technicianSyncTypeEvidence);
    case 'vehicle':
    case 'vehicle_cover':
      return t(TechnicianKeys.technicianSyncTypeVehicle);
    case 'customer':
      return t(TechnicianKeys.technicianSyncTypeCustomer);
    case 'consent':
      return t(TechnicianKeys.technicianSyncTypeConsent);
    case 'signature':
      return t(TechnicianKeys.technicianSyncTypeSignature);
    default:
      return t(TechnicianKeys.technicianSyncTypeInspection);
  }
}

IconData syncOperationIcon(String type) {
  switch (type.replaceAll('_clean', '')) {
    case 'evidence':
      return Icons.photo_camera_outlined;
    case 'customer':
      return Icons.person_outline;
    case 'vehicle':
    case 'vehicle_cover':
      return Icons.directions_car_outlined;
    case 'consent':
      return Icons.verified_user_outlined;
    case 'signature':
      return Icons.draw_outlined;
    default:
      return Icons.checklist_rounded;
  }
}

/// Human sync operation state label + tone. CONFLICT operations are
/// surfaced by the conflicts section, never as queued rows. These are
/// client-local queue states (the server does not own them): labels
/// resolve through TechnicianKeys, tones are client behaviour.
(String, TorqueStatusTone) syncOperationState(UiStrings t, String state) {
  switch (state.toUpperCase()) {
    // gate-allow: behaviour - local queue state; label via TechnicianKeys, tone is behaviour.
    case 'SYNCING':
      return (
        t(TechnicianKeys.technicianSyncStateSyncing),
        TorqueStatusTone.active,
      );
    // gate-allow: behaviour - local queue state; label via TechnicianKeys, tone is behaviour.
    case 'FAILED':
      return (
        t(TechnicianKeys.technicianSyncStateFailed),
        TorqueStatusTone.blocked,
      );
    // gate-allow: behaviour - local queue state; label via TechnicianKeys, tone is behaviour.
    case 'PENDING':
      return (
        t(TechnicianKeys.technicianSyncStateWaiting),
        TorqueStatusTone.pending,
      );
    default:
      return (
        t(TechnicianKeys.technicianSyncStateQueued),
        TorqueStatusTone.neutral,
      );
  }
}

/// Resolves a human job header (vehicle, plate, reference) without ever
/// leaking a raw UUID or `Job #<id>`.
({String vehicle, String plate, String reference}) resolveHumanJobIdentity({
  required JobSummary? job,
  Map<String, dynamic>? payload,
}) {
  if (job != null) {
    final vehicle = queueVehicleLabel(job).trim();
    return (
      vehicle: vehicle.isEmpty ? 'Inspection' : vehicle,
      plate: (job.vehiclePlate ?? '').trim(),
      reference: job.reference.trim(),
    );
  }
  final ref = (payload?['reference'] ?? payload?['jobReference'] ?? '')
      .toString()
      .trim();
  final plate = (payload?['vehiclePlate'] ?? '').toString().trim();
  return (
    vehicle: ref.isEmpty ? 'Inspection' : 'Inspection · $ref',
    plate: plate,
    reference: ref,
  );
}

/// A queued change's clock time, localized (never a raw ISO string).
String syncClockLabel(MaterialLocalizations localizations, DateTime value) {
  return localizations.formatTimeOfDay(
    TimeOfDay.fromDateTime(value.toLocal()),
    alwaysUse24HourFormat: true,
  );
}

/// The oldest change's age as humanized, localized text.
String syncOldestLabel(
  MaterialLocalizations localizations,
  DateTime oldest,
  DateTime now,
) {
  final local = oldest.toLocal();
  final today = now.toLocal();
  final sameDay =
      local.year == today.year &&
      local.month == today.month &&
      local.day == today.day;
  final clock = syncClockLabel(localizations, local);
  if (sameDay) {
    return clock;
  }
  return '${localizations.formatShortDate(local)} · $clock';
}
