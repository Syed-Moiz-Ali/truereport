import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/review/completed_view.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Handover confirmation page for `/jobs/:id/completed`.
class TechnicianCompletedPage extends ConsumerWidget {
  const TechnicianCompletedPage({required this.jobId, super.key});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(technicianJobSummaryProvider(jobId));
    final summaryAsync = ref.watch(technicianSummaryProvider(jobId));
    final statuses = ref.watch(statusesProvider('job')).asData?.value;

    final loading = jobAsync.isLoading || summaryAsync.isLoading;
    final hasError = !loading && (jobAsync.hasError || summaryAsync.hasError);

    final job = jobAsync.asData?.value;
    final summary = summaryAsync.asData?.value;

    final reference = (job?.reference ?? '').trim();
    final vehicle = job == null ? '' : queueVehicleLabel(job);
    final plate = (job?.vehiclePlate ?? '').trim();
    final statusCode = (job?.status ?? summary?.status ?? '').trim();
    final hasServerStatus = statusCode.isNotEmpty &&
        statuses != null &&
        statuses.any((entry) => entry.code == statusCode);

    final String? statusLabel =
        hasServerStatus ? _sentenceCase(jobStatusLabel(ref, statusCode)) : null;
    final PitTone statusTone = hasServerStatus
        ? _pitTone(jobStatusTone(ref, statusCode))
        : PitTone.neutral;

    final gradeCode = (summary?.gradeCode ?? '').trim();
    final entries = <CompletedReceiptEntry>[
      if (reference.isNotEmpty)
        CompletedReceiptEntry(
          label: t(TechnicianKeys.technicianSummaryJobReference),
          value: reference,
          ltr: true,
        ),
      if (vehicle.isNotEmpty)
        CompletedReceiptEntry(
          label: t(TechnicianKeys.technicianSummaryVehicle),
          value: vehicle,
          ltr: true,
        ),
      if (plate.isNotEmpty)
        CompletedReceiptEntry(
          label: t(TechnicianKeys.technicianSummaryPlate),
          value: plate,
          ltr: true,
        ),
      if (summary != null)
        CompletedReceiptEntry(
          label: t(TechnicianKeys.technicianSummaryItems),
          value: t(TechnicianKeys.technicianItemsAssessed, {
            'done': summary.itemsAssessed,
            'total': summary.itemsTotal,
          }),
        ),
      CompletedReceiptEntry(
        label: t(TechnicianKeys.technicianSummaryDraftScore),
        value: summary?.score != null ? '${summary!.score}' : '—',
        ltr: true,
      ),
      CompletedReceiptEntry(
        label: t(TechnicianKeys.technicianSummaryGrade),
        value: gradeCode.isEmpty
            ? t(TechnicianKeys.technicianSummaryNotGraded)
            : gradeCode,
      ),
    ];

    return CompletedView(
      loading: loading,
      hasError: hasError || (!loading && job == null && summary == null),
      errorTitle: t(TechnicianKeys.error),
      errorBody: t(TechnicianKeys.technicianCompletedErrorBody),
      retryLabel: t(TechnicianKeys.retryAction),
      onRetry: () {
        ref.invalidate(technicianJobSummaryProvider(jobId));
        ref.invalidate(technicianSummaryProvider(jobId));
      },
      title: t(TechnicianKeys.technicianCompletedTitle),
      body: t(TechnicianKeys.technicianCompletedBody),
      statusLabel: statusLabel,
      statusTone: statusTone,
      receiptEntries: entries,
      primaryLabel: t(TechnicianKeys.technicianBackToJobs),
      onPrimary: () => context.go('/jobs'),
    );
  }

  PitTone _pitTone(StatusTone tone) => switch (tone) {
    StatusTone.success => PitTone.success,
    StatusTone.warning => PitTone.warning,
    StatusTone.danger || StatusTone.critical => PitTone.danger,
    StatusTone.info => PitTone.info,
    StatusTone.neutral => PitTone.neutral,
  };

  String _sentenceCase(String text) {
    final trimmed = text.trim();
    if (trimmed.length <= 1) return trimmed;
    final first = trimmed[0];
    final rest = trimmed.substring(1);
    if (!RegExp(r'^[A-Za-z]').hasMatch(first)) return trimmed;
    return '${first.toUpperCase()}${rest.toLowerCase()}';
  }
}
