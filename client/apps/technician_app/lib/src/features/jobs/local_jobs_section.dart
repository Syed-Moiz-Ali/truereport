import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_providers.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// JC-06: jobs created on this phone, shown above the bay board with their
/// replay state (LOCAL / SYNCING / SYNCED / REJECTED). A rejected create keeps
/// its payload and evidence and is retried explicitly (never auto-drained).
class LocalJobsSection extends ConsumerWidget {
  const LocalJobsSection({required this.onOpenJob, super.key});

  final ValueChanged<String> onOpenJob;

  Future<void> _retry(WidgetRef ref) async {
    final sync = ref.read(syncServiceProvider);
    final retried = await sync.retryRejected();
    if (retried > 0 && (ref.read(connectivityProvider).value ?? true)) {
      await sync.syncAll();
    }
    ref
      ..invalidate(localJobsProvider)
      ..invalidate(syncQueueStatusProvider)
      ..invalidate(pendingOperationsProvider)
      ..invalidate(technicianJobPageProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final jobs =
        ref.watch(localJobsProvider).asData?.value ?? const <LocalJob>[];
    if (jobs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(
          title: t(TechnicianKeys.savedOnPhone),
          countText: '${jobs.length}',
        ),
        const SizedBox(height: TorqueTokens.s12),
        TorqueSurface(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < jobs.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: TorquePalette.border,
                  ),
                _LocalJobRow(
                  job: jobs[i],
                  onRetry: () => _retry(ref),
                  onOpen: jobs[i].isSynced && jobs[i].serverJobId != null
                      ? () => onOpenJob(jobs[i].serverJobId!)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Sliver wrapper so the bay page only adds one line for the whole section.
class BayLocalJobsSliver extends StatelessWidget {
  const BayLocalJobsSliver({required this.onOpenJob, super.key});

  final ValueChanged<String> onOpenJob;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width >= TorqueTokens.bpTablet
        ? TorqueTokens.s24
        : TorqueTokens.s16;
    return SliverPadding(
      padding: EdgeInsetsDirectional.fromSTEB(hPad, TorqueTokens.s16, hPad, 0),
      sliver: SliverToBoxAdapter(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: LocalJobsSection(onOpenJob: onOpenJob),
          ),
        ),
      ),
    );
  }
}

class _LocalJobRow extends StatelessWidget {
  const _LocalJobRow({
    required this.job,
    required this.onRetry,
    required this.onOpen,
  });

  final LocalJob job;
  final VoidCallback onRetry;
  final VoidCallback? onOpen;

  (String, TorqueStatusTone) _state(UiStrings t) {
    switch (job.state) {
      case LocalJobState.local:
        return (t(TechnicianKeys.technicianQueued), TorqueStatusTone.pending);
      case LocalJobState.syncing:
        return (
          t(TechnicianKeys.technicianSyncStateSyncing),
          TorqueStatusTone.active,
        );
      case LocalJobState.synced:
        return (t(TechnicianKeys.statusReady), TorqueStatusTone.done);
      case LocalJobState.rejected:
        return (t(TechnicianKeys.jobsRejected), TorqueStatusTone.blocked);
      default:
        return (job.state, TorqueStatusTone.neutral);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final payload = job.payload;
    String text(String field) => (payload[field] ?? '').toString().trim();
    final vehicle = [
      text('vehicleMake'),
      text('vehicleModel'),
    ].where((value) => value.isNotEmpty).join(' ');
    final plate = text('vehiclePlate');
    final customer = text('customerName');
    final (stateLabel, tone) = _state(t);
    final subtitle = [
      if (plate.isNotEmpty) plate,
      if (customer.isNotEmpty) customer,
      if (job.isRejected && (job.rejectReason ?? '').isNotEmpty)
        '${t(TechnicianKeys.technicianSyncLastError)}: ${job.rejectReason}',
    ].join(' · ');
    return TorqueRow(
      key: Key('local-job-${job.localId}'),
      leading: Icon(
        job.isRejected ? Icons.error_outline : Icons.phone_iphone,
        size: 22,
        color: job.isRejected ? TorquePalette.danger : TorquePalette.muted,
      ),
      title: vehicle.isEmpty ? job.reference : vehicle,
      subtitle: subtitle.isEmpty ? job.reference : subtitle,
      onTap: onOpen,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TorqueStatusChip(label: stateLabel, tone: tone),
          if (job.isRejected)
            TorqueButton(
              key: Key('local-job-retry-${job.localId}'),
              label: t(TechnicianKeys.retryAction),
              variant: TorqueButtonVariant.text,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}
