import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// M2-06 pre-transfer review panel: server-visible outstanding work of the
/// technician in the branch being left. The offline warning is not a count:
/// unsynchronised work lives on the device and the server cannot see it.
class TransferOutstandingPanel extends StatelessWidget {
  const TransferOutstandingPanel({required this.summary, super.key});

  final TransferSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final hasOutstanding = summary.openJobs > 0;
    return WsSurface(
      key: const Key('transfer-outstanding'),
      tone: WsSurfaceTone.sunken,
      header: WsSectionHeader(title: t(WorkshopAdminKeys.assignedJobs)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Metric(
            label: t(WorkshopAdminKeys.dashStaffOpen, <String, Object?>{
              'count': summary.openJobs,
            }),
          ),
          _Metric(
            label: t(WorkshopAdminKeys.dashGroupCountInBay, <String, Object?>{
              'count': summary.inProgressJobs,
            }),
          ),
          _Metric(
            label: t(WorkshopAdminKeys.dashGroupCountPending, <String, Object?>{
              'count': summary.pendingReviewJobs,
            }),
          ),
          if (summary.lastActivityAt != null)
            _Metric(
              label: t(WorkshopAdminKeys.dashUpdatedAgo, <String, Object?>{
                'relative': _lastActivity(context, summary.lastActivityAt!),
              }),
            ),
          if (!hasOutstanding) ...[
            const SizedBox(height: 6),
            Text(
              t(WorkshopAdminKeys.dashStaffEmpty),
              style: context.wsType.meta.copyWith(color: WsPalette.muted),
            ),
          ] else ...[
            const SizedBox(height: 10),
            WsBanner(
              key: const Key('transfer-outstanding-warning'),
              message: t(
                WorkshopAdminKeys.dashDecisionWaiting,
                <String, Object?>{'count': summary.openJobs},
              ),
              tone: WsTone.warning,
            ),
          ],
        ],
      ),
    );
  }

  /// Absolute date, deliberately not a relative time: the review is an audit
  /// surface and a "13 h ago" label would make every golden age out of date.
  static String _lastActivity(BuildContext context, String raw) {
    final normalized = raw.contains('Z') || raw.contains('+') ? raw : '${raw}Z';
    final at = DateTime.tryParse(normalized);
    if (at == null) return raw;
    return wsYmmmDate(context, at.toLocal());
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 6),
      child: Text(label, style: type.body.copyWith(color: WsPalette.ink)),
    );
  }
}

/// One icon + label line in the transfer consequence and success lists.
class TransferConsequence extends StatelessWidget {
  const TransferConsequence({
    required this.icon,
    required this.label,
    super.key,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: WsPalette.muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: context.wsType.meta.copyWith(color: WsPalette.ink),
            ),
          ),
        ],
      ),
    );
  }
}
