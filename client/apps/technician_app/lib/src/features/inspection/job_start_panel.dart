import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// True when the job is ready but not started yet, so the technician must
/// explicitly Start before any item can be opened.
///
/// INVITED jobs are handled by the assignment sheet, and IN_PROGRESS (or
/// later) jobs are already past this gate: opening a job never starts it.
bool jobStartRequired(JobSummary job) {
  if (job.assignmentStatus == 'INVITED') return false;
  switch (job.status) {
    case 'ASSIGNED':
    case 'SCHEDULED':
    case 'DRAFT':
      return true;
    default:
      return false;
  }
}

/// Ready state of the job board: vehicle identity, the start hint and the
/// single explicit Start action. While this renders, no item row exists, so
/// nothing can be assessed (and nothing can move the job to IN_PROGRESS)
/// before the technician starts.
class JobStartPanel extends StatelessWidget {
  const JobStartPanel({required this.job, required this.onStart, super.key});

  final JobSummary job;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final plate = (job.vehiclePlate ?? '').trim();
    final customer = job.customerName.trim();

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s16,
        TorqueTokens.s16,
        TorqueTokens.s24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TorqueSurface(
            key: const Key('job-start-panel'),
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(t(TechnicianKeys.startInspection), style: type.eyebrow),
                const SizedBox(height: TorqueTokens.s8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    queueVehicleLabel(job),
                    textAlign: Directionality.of(context) == TextDirection.rtl
                        ? TextAlign.right
                        : TextAlign.left,
                    style: type.page,
                    maxLines: 2,
                  ),
                ),
                const SizedBox(height: TorqueTokens.s8),
                Wrap(
                  spacing: TorqueTokens.s8,
                  runSpacing: TorqueTokens.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (plate.isNotEmpty) BayPlatePill(text: plate),
                    if (customer.isNotEmpty)
                      Text(
                        customer,
                        style: type.meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Text(job.reference, style: type.meta.tabular()),
                  ],
                ),
                const SizedBox(height: TorqueTokens.s16),
                Text(t(TechnicianKeys.technicianStartHint), style: type.meta),
                const SizedBox(height: TorqueTokens.s20),
                TorqueButton(
                  key: const Key('job-start-action'),
                  label: t(TechnicianKeys.startInspection),
                  expand: true,
                  onPressed: onStart,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
