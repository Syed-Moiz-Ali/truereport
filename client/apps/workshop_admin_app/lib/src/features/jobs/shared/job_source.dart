import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// JC-07: whether the job carries a served creation source.
bool hasJobSource(String? source) => (source ?? '').trim().isNotEmpty;

/// Human label for a `platform_jobs.source` value (`ADMIN` / `TECHNICIAN`).
///
/// The source enum is not part of the reference taxonomy yet, so it reuses the
/// served role labels instead of shipping new l10n keys; anything unknown
/// renders no label rather than inventing one.
String jobSourceLabel(UiStrings t, String? source) {
  final normalized = (source ?? '').trim().toUpperCase();
  if (normalized == 'TECHNICIAN') return t(WorkshopAdminKeys.roleTechnician);
  if (normalized == 'ADMIN') return t(WorkshopAdminKeys.roleWorkshopAdmin);
  return '';
}

/// Source badge for job rows: technician-created jobs read as the exception
/// (accent tone), admin-created jobs stay neutral.
class JobSourcePill extends StatelessWidget {
  const JobSourcePill({required this.source, super.key});

  final String? source;

  @override
  Widget build(BuildContext context) {
    final normalized = (source ?? '').trim().toUpperCase();
    final label = jobSourceLabel(UiStrings.of(context), normalized);
    if (label.isEmpty) return const SizedBox.shrink();
    final technician = normalized == 'TECHNICIAN';
    return WsPill(
      key: Key('job-source-$normalized'),
      label: label,
      tone: technician ? WsTone.info : WsTone.neutral,
      showDot: false,
      icon: technician ? Icons.person_outline_rounded : Icons.badge_outlined,
    );
  }
}
