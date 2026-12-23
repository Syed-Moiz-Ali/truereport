import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/features/jobs/bay_job_tile.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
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
///
/// REC-10: Start calls the server (`POST /technician/jobs/{id}/start`).
/// The server transition is idempotent, so a repeat (already started) is a
/// success; while the call is in flight the action is disabled. On success
/// the pinned checklist and the job list are refreshed so every gate reads
/// server truth (status IN_PROGRESS, startedAt set) instead of local state.
class JobStartPanel extends ConsumerStatefulWidget {
  const JobStartPanel({required this.job, required this.onStarted, super.key});

  final JobSummary job;
  final VoidCallback onStarted;

  @override
  ConsumerState<JobStartPanel> createState() => _JobStartPanelState();
}

class _JobStartPanelState extends ConsumerState<JobStartPanel> {
  bool _busy = false;
  String? _error;

  Future<void> _start() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // The response carries the server truth (IN_PROGRESS + startedAt);
      // an already-started job returns the same summary instead of failing.
      await ref.read(technicianApiProvider).startJob(widget.job.id);
      ref
        ..invalidate(technicianChecklistProvider(widget.job.id))
        ..invalidate(technicianJobPageProvider);
      if (mounted) widget.onStarted();
    } on Object catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Transport failures keep the start retryable; HTTP failures surface the
  /// honest reason (forbidden / gone) instead of a generic banner.
  String _errorMessage(Object error) {
    final t = UiStrings.of(context);
    if (isNetworkFailure(error)) return t(TechnicianKeys.networkError);
    if (error is AppFailure) {
      return switch (error.statusCode) {
        403 => t(TechnicianKeys.jobsForbidden),
        404 => t(TechnicianKeys.jobsNotFound),
        _ => t(TechnicianKeys.genericError),
      };
    }
    return t(TechnicianKeys.genericError);
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final plate = (widget.job.vehiclePlate ?? '').trim();
    final customer = widget.job.customerName.trim();
    final online = ref.watch(connectivityProvider).value ?? true;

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
                    queueVehicleLabel(widget.job),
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
                    Text(widget.job.reference, style: type.meta.tabular()),
                  ],
                ),
                const SizedBox(height: TorqueTokens.s16),
                Text(t(TechnicianKeys.technicianStartHint), style: type.meta),
                if (!online) ...[
                  const SizedBox(height: TorqueTokens.s16),
                  TorqueBanner(
                    key: const Key('job-start-offline'),
                    tone: TorqueBannerTone.signal,
                    icon: Icons.wifi_off,
                    message: t(TechnicianKeys.networkError),
                  ),
                ] else if (_error != null) ...[
                  const SizedBox(height: TorqueTokens.s16),
                  TorqueBanner(
                    key: const Key('job-start-error'),
                    tone: TorqueBannerTone.danger,
                    message: _error!,
                  ),
                ],
                const SizedBox(height: TorqueTokens.s20),
                TorqueButton(
                  key: const Key('job-start-action'),
                  label: t(TechnicianKeys.startInspection),
                  expand: true,
                  loading: _busy,
                  onPressed: online && !_busy ? _start : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
