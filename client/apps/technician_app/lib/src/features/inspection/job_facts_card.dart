import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/shared/technician_intl.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_photo_gate.dart';

/// Served-only facts for the tablet left column (T3.1): customer,
/// reference, started/scheduled times when present, items done/total,
/// and the vehicle photo when one is served. No bay number, estimate,
/// or last-synced — none are served by any model/provider.
class JobFactsData {
  const JobFactsData({
    required this.customerName,
    required this.reference,
    required this.itemsText,
    required this.jobId,
    required this.hasPhoto,
    this.startedText,
    this.scheduledText,
    this.onRetake,
  });

  final String customerName;
  final String reference;

  /// Preformatted "Started 9:05" when served, else null.
  final String? startedText;

  /// Preformatted "Scheduled · 9:30" when served, else null.
  final String? scheduledText;

  /// Preformatted "{done} of {total}" items readout.
  final String itemsText;
  final String jobId;
  final bool hasPhoto;

  /// Null (read-only boards) renders a static thumbnail.
  final VoidCallback? onRetake;
}

/// Builds [JobFactsData] from served job fields only (T3.1).
JobFactsData buildJobFactsData({
  required UiStrings t,
  required JobSummary job,
  required String jobId,
  required int done,
  required int total,
  required bool hasPhoto,
  required bool readOnly,
  required VoidCallback onOpenPhoto,
}) {
  final startedTime = bayStartedTime(job);
  final scheduledWall = parseWallTime(job.scheduledAt);
  return JobFactsData(
    customerName: job.customerName.trim(),
    reference: job.reference,
    startedText: startedTime == null
        ? null
        : t(TechnicianKeys.technicianBayStartedAt, {'time': startedTime}),
    scheduledText: scheduledWall == null
        ? null
        : '${t(TechnicianKeys.technicianScheduledAt)} · '
              '${scheduledWall.hour}:'
              '${scheduledWall.minute.toString().padLeft(2, '0')}',
    itemsText: t(TechnicianKeys.technicianBayItemsOf, {
      'done': '$done',
      'total': '$total',
    }),
    jobId: jobId,
    hasPhoto: hasPhoto,
    onRetake: readOnly ? null : onOpenPhoto,
  );
}

/// Compact job-facts card shown under the sections grid at >= 768px.
/// When vertical space is short ([compact]), collapses to a single
/// 60px row (customer · reference … items) so the sections grid never
/// gets pushed past the item pane's first screen.
class JobFactsCard extends StatelessWidget {
  const JobFactsCard({required this.data, this.compact = false, super.key});

  final JobFactsData data;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    if (compact) {
      return TorqueSurface(
        key: const Key('job-facts-card'),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: TorqueTokens.s12,
        ),
        // 58 + surface border (1+1) = the 60px collapsed row.
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  data.customerName.isEmpty
                      ? data.reference
                      : '${data.customerName} · ${data.reference}',
                  style: type.bodySm.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: TorqueTokens.s12),
              Text(
                data.itemsText,
                style: type.meta
                    .copyWith(
                      color: TorquePalette.ink2,
                      fontWeight: FontWeight.w600,
                    )
                    .tabular(),
              ),
            ],
          ),
        ),
      );
    }
    return TorqueSurface(
      key: const Key('job-facts-card'),
      padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.hasPhoto) ...[
                TorqueVehiclePhotoThumb(
                  jobId: data.jobId,
                  onRetake: data.onRetake,
                  thumbKey: const Key('job-facts-photo'),
                ),
                const SizedBox(width: TorqueTokens.s12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      data.customerName.isEmpty
                          ? data.reference
                          : data.customerName,
                      style: type.cardTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (data.customerName.isNotEmpty) ...[
                      const SizedBox(height: TorqueTokens.s4),
                      Text(
                        data.reference,
                        style: type.meta.copyWith(color: TorquePalette.muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: TorqueTokens.s12),
          const Divider(height: 1, thickness: 1, color: TorquePalette.border),
          const SizedBox(height: TorqueTokens.s8),
          if (data.startedText != null)
            _FactRow(icon: Icons.schedule_outlined, text: data.startedText!),
          if (data.scheduledText != null)
            _FactRow(icon: Icons.event_outlined, text: data.scheduledText!),
          _FactRow(icon: Icons.fact_check_outlined, text: data.itemsText),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: TorqueTokens.s4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: TorquePalette.muted),
          const SizedBox(width: TorqueTokens.s8),
          Flexible(
            child: Text(
              text,
              style: type.bodySm.copyWith(color: TorquePalette.ink2),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
