import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'completed_recap.dart';
import 'summary_derived.dart';

/// Handover confirmation page for `/jobs/:id/completed` (Torque, T5).
/// The status shown is the served taxonomy label only: when the
/// server sends no usable status the recap renders the neutral
/// "Status unavailable" chip — a status is never invented here.
class TechnicianCompletedPage extends ConsumerWidget {
  const TechnicianCompletedPage({required this.jobId, super.key});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(technicianJobSummaryProvider(jobId));
    final summaryAsync = ref.watch(technicianSummaryProvider(jobId));
    final checklist = ref
        .watch(technicianChecklistProvider(jobId))
        .asData
        ?.value;
    final statuses = ref.watch(statusesProvider('job')).asData?.value;

    final loading = jobAsync.isLoading || summaryAsync.isLoading;
    final hasError = !loading && (jobAsync.hasError || summaryAsync.hasError);

    final job = jobAsync.asData?.value;
    final summary = summaryAsync.asData?.value;

    final reference = (job?.reference ?? '').trim();
    final vehicle = job == null ? '' : queueVehicleLabel(job);
    final plate = (job?.vehiclePlate ?? '').trim();
    final statusCode = (job?.status ?? summary?.status ?? '').trim();
    final hasServerStatus =
        statusCode.isNotEmpty &&
        statuses != null &&
        statuses.any((entry) => entry.code == statusCode);

    return CompletedRecap(
      loading: loading,
      hasError: hasError || (!loading && job == null && summary == null),
      errorBody: t(TechnicianKeys.technicianCompletedErrorBody),
      retryLabel: t(TechnicianKeys.retryAction),
      onRetry: () {
        ref.invalidate(technicianJobSummaryProvider(jobId));
        ref.invalidate(technicianSummaryProvider(jobId));
      },
      title: t(TechnicianKeys.technicianJobComplete),
      reference: reference,
      statusLabel: hasServerStatus
          ? _sentenceCase(jobStatusLabel(ref, statusCode))
          : null,
      statusTone: hasServerStatus
          ? _torqueTone(jobStatusTone(ref, statusCode))
          : TorqueStatusTone.neutral,
      statusUnavailableLabel: t(TechnicianKeys.technicianStatusUnavailable),
      score: summary?.score,
      gradeCode: summary?.gradeCode,
      gradeLabel: t(TechnicianKeys.technicianSummaryGrade),
      notGradedLabel: t(TechnicianKeys.technicianSummaryNotGraded),
      itemsLineLabel: summary == null
          ? null
          : t(TechnicianKeys.technicianItemsAssessed, {
              'done': summary.itemsAssessed,
              'total': summary.itemsTotal,
            }),
      vehicleLabel: t(TechnicianKeys.technicianSummaryVehicle),
      vehicleValue: vehicle,
      plateValue: plate,
      issueCountLabel: t(TechnicianKeys.technicianIssues),
      issueCount: checklist == null
          ? null
          : summaryIssuesOf(checklist.items).length,
      signatureCaptured:
          summary != null &&
          !summary.blockers.any((b) => b.code == 'SIGNATURE_MISSING'),
      signatureCapturedLabel: t(TechnicianKeys.technicianSignatureCaptured),
      primaryLabel: t(TechnicianKeys.technicianBackToBay),
      onPrimary: () => context.go('/jobs'),
      viewSummaryLabel: t(TechnicianKeys.technicianJobViewSummary),
      onViewSummary: () => context.push('/jobs/$jobId/summary'),
    );
  }

  /// Legacy label presentation: first letter up, the rest lowered.
  String _sentenceCase(String text) {
    final trimmed = text.trim();
    if (trimmed.length <= 1) return trimmed;
    final first = trimmed[0];
    final rest = trimmed.substring(1);
    if (!RegExp(r'^[A-Za-z]').hasMatch(first)) return trimmed;
    return '${first.toUpperCase()}${rest.toLowerCase()}';
  }

  TorqueStatusTone _torqueTone(StatusTone tone) => switch (tone) {
    StatusTone.success => TorqueStatusTone.done,
    StatusTone.warning => TorqueStatusTone.pending,
    StatusTone.danger || StatusTone.critical => TorqueStatusTone.blocked,
    StatusTone.info => TorqueStatusTone.active,
    StatusTone.neutral => TorqueStatusTone.neutral,
  };
}
