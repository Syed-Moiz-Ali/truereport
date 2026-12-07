import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Humanized singular/plural count of pending changes (e.g. `1 change` / `2 changes`).
String syncChangeCountLabel(UiStrings t, int count) {
  return count == 1
      ? t(TechnicianKeys.technicianSyncChange, {'count': count})
      : t(TechnicianKeys.technicianSyncChanges, {'count': count});
}

/// Humanized singular/plural count of conflicts (e.g. `1 conflict` / `2 conflicts`).
String syncConflictCountLabel(UiStrings t, int count) {
  return count == 1
      ? t(TechnicianKeys.technicianConflictSingle, {'count': count})
      : t(TechnicianKeys.technicianSyncConflictsCount, {'count': count});
}

/// Scoped conflicts summary for the sync outbox banner (e.g. `2 conflicts · 2 jobs`).
String syncConflictsBannerLabel(
  UiStrings t, {
  required int conflictCount,
  required int jobCount,
}) {
  final conflictsPart = syncConflictCountLabel(t, conflictCount);
  final jobsPart = jobCount == 1
      ? t(TechnicianKeys.technicianSyncJobSingle, {'count': jobCount})
      : t(TechnicianKeys.technicianSyncJobsCount, {'count': jobCount});
  return '$conflictsPart · $jobsPart';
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

/// Human operation title in the Pit Lane outbox.
String syncOperationTitle(UiStrings t, String type) {
  switch (type.replaceAll('_clean', '')) {
    case 'assessment':
      return t(TechnicianKeys.technicianSyncTypeInspection);
    case 'evidence':
      return t(TechnicianKeys.technicianSyncTypeEvidence);
    case 'vehicle':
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
      return Icons.directions_car_outlined;
    case 'consent':
      return Icons.verified_user_outlined;
    case 'signature':
      return Icons.draw_outlined;
    default:
      return Icons.checklist_rounded;
  }
}

/// Human sync operation state label + PitTone.
(String, PitTone) syncOperationState(UiStrings t, String state) {
  switch (state.toUpperCase()) {
    case 'SYNCING':
      return (t(TechnicianKeys.technicianSyncStateSyncing), PitTone.info);
    case 'FAILED':
      return (t(TechnicianKeys.technicianSyncStateFailed), PitTone.danger);
    case 'PENDING':
      return (t(TechnicianKeys.technicianSyncStateWaiting), PitTone.warning);
    default:
      return (t(TechnicianKeys.technicianSyncStateQueued), PitTone.neutral);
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

/// One human-readable field comparison between workshop and technician.
class HumanConflictField {
  const HumanConflictField({
    required this.label,
    required this.workshopValue,
    required this.yoursValue,
    required this.changed,
    this.ltr = false,
  });

  final String label;
  final String workshopValue;
  final String yoursValue;
  final bool changed;
  final bool ltr;
}

/// Builds human-readable comparison rows from client & server conflict JSON
/// without ever exposing raw JSON, enums, or revision numbers.
List<HumanConflictField> buildHumanConflictFields({
  required UiStrings t,
  required String? clientJson,
  required String? serverJson,
  List<ReferenceRecord> results = const <ReferenceRecord>[],
}) {
  final client = _flattenPayload(_asMap(clientJson));
  final server = _flattenPayload(_asMap(serverJson));

  String? rawStr(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v != null && '$v'.trim().isNotEmpty) {
        return '$v'.trim();
      }
    }
    return null;
  }

  String resultLabel(String? code) {
    if (code == null) return '—';
    for (final r in results) {
      if (r.code == code) {
        return t(UiMessageKey.technician(r.labelKey));
      }
    }
    switch (code.toUpperCase()) {
      case 'NO_ISSUE':
        return t(TechnicianKeys.noIssueObserved);
      case 'ATTENTION_RECOMMENDED':
        return t(TechnicianKeys.attentionRecommended);
      case 'DEFECT_FOUND':
        return t(TechnicianKeys.defectFound);
      case 'NOT_APPLICABLE':
        return t(TechnicianKeys.notApplicable);
      case 'NOT_CHECKED':
        return t(TechnicianKeys.notChecked);
      default:
        return code.replaceAll('_', ' ');
    }
  }

  String severityLabel(String? code) {
    if (code == null) return '—';
    switch (code.toUpperCase()) {
      case 'MINOR':
        return t(TechnicianKeys.minor);
      case 'MODERATE':
        return t(TechnicianKeys.moderate);
      case 'MAJOR':
        return t(TechnicianKeys.major);
      case 'SAFETY_CRITICAL':
        return t(TechnicianKeys.safetyCritical);
      default:
        return code.replaceAll('_', ' ');
    }
  }

  String measurementText(Map<String, dynamic> map) {
    final val = rawStr(map, ['measurementValue', 'measurement']);
    if (val == null) return '—';
    final unit = rawStr(map, ['measurementUnit']);
    return unit == null ? val : '$val $unit';
  }

  final out = <HumanConflictField>[];

  void addRow({
    required String label,
    required String workshop,
    required String yours,
    bool ltr = false,
  }) {
    if (workshop == '—' && yours == '—') return;
    out.add(
      HumanConflictField(
        label: label,
        workshopValue: workshop,
        yoursValue: yours,
        changed: workshop != yours,
        ltr: ltr,
      ),
    );
  }

  addRow(
    label: t(TechnicianKeys.result),
    workshop: resultLabel(rawStr(server, ['resultCode', 'result'])),
    yours: resultLabel(rawStr(client, ['resultCode', 'result'])),
  );
  addRow(
    label: t(TechnicianKeys.severity),
    workshop: severityLabel(rawStr(server, ['severityCode', 'severity'])),
    yours: severityLabel(rawStr(client, ['severityCode', 'severity'])),
  );
  addRow(
    label: t(TechnicianKeys.technicianScore),
    workshop: rawStr(server, ['score']) ?? '—',
    yours: rawStr(client, ['score']) ?? '—',
    ltr: true,
  );
  addRow(
    label: t(TechnicianKeys.technicianMeasurement),
    workshop: measurementText(server),
    yours: measurementText(client),
    ltr: true,
  );
  addRow(
    label: t(TechnicianKeys.technicianNotes),
    workshop: rawStr(server, ['notesEn', 'notes', 'notesAr']) ?? '—',
    yours: rawStr(client, ['notesEn', 'notes', 'notesAr']) ?? '—',
  );

  return out;
}

Map<String, dynamic> _flattenPayload(Map<String, dynamic>? raw) {
  if (raw == null) return const {};
  final nested = raw['mutation'];
  if (nested is Map<String, dynamic>) {
    return {...raw, ...nested};
  }
  return raw;
}

Map<String, dynamic>? _asMap(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on Object {
    return null;
  }
}
