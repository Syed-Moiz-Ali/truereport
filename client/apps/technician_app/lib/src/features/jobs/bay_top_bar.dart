import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Offline notice above the board. Lives beside the shift header so the
/// bay page stays under the 400-line cap.
class BayOfflineBanner extends StatelessWidget {
  const BayOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Container(
      width: double.infinity,
      color: TorquePalette.surfaceMuted,
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s8,
        TorqueTokens.s16,
        TorqueTokens.s8,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 16,
            color: TorquePalette.muted,
          ),
          const SizedBox(width: TorqueTokens.s8),
          Flexible(
            child: Text(
              t(TechnicianKeys.offlineBanner),
              style: type.meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bay shift header (T2.5): sticky canvas header with title + technician,
/// filter/bell actions, localized date micro-line, and the KPI strip
/// (JOBS / DONE / LEFT / OVERDUE from the same loaded jobs as the list).
class BayShiftHeader extends StatelessWidget {
  const BayShiftHeader({
    super.key,
    required this.title,
    required this.technicianName,
    required this.workshopName,
    required this.dateLabel,
    required this.filterTooltip,
    required this.notificationsTooltip,
    required this.filterCount,
    required this.unreadCount,
    required this.kpiLoading,
    required this.jobsLabel,
    required this.jobsCount,
    required this.doneLabel,
    required this.doneCount,
    required this.leftLabel,
    required this.leftCount,
    required this.overdueLabel,
    required this.overdueCount,
    required this.onFilter,
    required this.onNotifications,
    required this.onNewJob,
  });

  final String title;
  final String? technicianName;
  final String? workshopName;
  final String dateLabel;
  final String filterTooltip;
  final String notificationsTooltip;
  final int filterCount;
  final int unreadCount;
  final bool kpiLoading;
  final String jobsLabel;
  final int jobsCount;
  final String doneLabel;
  final int doneCount;
  final String leftLabel;
  final int leftCount;
  final String overdueLabel;
  final int overdueCount;
  final VoidCallback onFilter;
  final VoidCallback onNotifications;
  final VoidCallback onNewJob;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final name = technicianName?.trim() ?? '';
    final wide = MediaQuery.sizeOf(context).width >= TorqueTokens.bpTablet;
    final workshop = workshopName?.trim() ?? '';
    final subtitle = [
      if (name.isNotEmpty) name,
      if (wide && workshop.isNotEmpty) workshop,
    ].join(' · ');
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: TorquePalette.canvas,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                wide ? TorqueTokens.s24 : TorqueTokens.s16,
                TorqueTokens.s12,
                wide ? TorqueTokens.s24 : TorqueTokens.s16,
                TorqueTokens.s12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    style: type.page,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (subtitle.isNotEmpty) ...[
                                  const SizedBox(width: TorqueTokens.s8),
                                  Flexible(
                                    child: Text(
                                      subtitle,
                                      style: type.meta,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dateLabel.toUpperCase(),
                              style: type.eyebrow,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      TorqueIconButton(
                        key: const Key('bay-new-job-button'),
                        icon: Icons.add,
                        tooltip: UiStrings.of(context)(TechnicianKeys.newJob),
                        onPressed: onNewJob,
                      ),
                      const SizedBox(width: TorqueTokens.s8),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          TorqueIconButton(
                            key: const Key('bay-filter-button'),
                            icon: Icons.filter_list,
                            tooltip: filterTooltip,
                            onPressed: onFilter,
                          ),
                          if (filterCount > 0)
                            PositionedDirectional(
                              end: 2,
                              top: 2,
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 18),
                                height: 18,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: TorqueTokens.s4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: TorquePalette.warning,
                                  borderRadius: BorderRadius.circular(
                                    TorqueTokens.radiusPill,
                                  ),
                                ),
                                child: Text(
                                  '$filterCount',
                                  style: type.micro
                                      .copyWith(color: TorquePalette.onAccent)
                                      .tabular(),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: TorqueTokens.s8),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          TorqueIconButton(
                            key: const Key('bay-bell-button'),
                            icon: Icons.notifications_none,
                            tooltip: notificationsTooltip,
                            onPressed: onNotifications,
                          ),
                          if (unreadCount > 0)
                            PositionedDirectional(
                              end: 10,
                              top: 10,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: TorquePalette.warning,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: TorqueTokens.s12),
                  TorqueSurface(
                    key: const Key('bay-kpi-strip'),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: TorqueTokens.s16,
                      vertical: TorqueTokens.s12,
                    ),
                    child: kpiLoading
                        ? const Row(
                            children: [
                              Expanded(child: TorqueSkeleton(height: 44)),
                              SizedBox(width: TorqueTokens.s12),
                              Expanded(child: TorqueSkeleton(height: 44)),
                              SizedBox(width: TorqueTokens.s12),
                              Expanded(child: TorqueSkeleton(height: 44)),
                              SizedBox(width: TorqueTokens.s12),
                              Expanded(child: TorqueSkeleton(height: 44)),
                            ],
                          )
                        : IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: TorqueLiveCounter(
                                    label: jobsLabel,
                                    value: '$jobsCount',
                                    child: TorqueStat(
                                      label: jobsLabel,
                                      value: '$jobsCount',
                                    ),
                                  ),
                                ),
                                const VerticalDivider(
                                  width: 24,
                                  thickness: 1,
                                  color: TorquePalette.border,
                                ),
                                Expanded(
                                  child: TorqueLiveCounter(
                                    label: doneLabel,
                                    value: '$doneCount',
                                    child: TorqueStat(
                                      label: doneLabel,
                                      value: '$doneCount',
                                    ),
                                  ),
                                ),
                                const VerticalDivider(
                                  width: 24,
                                  thickness: 1,
                                  color: TorquePalette.border,
                                ),
                                Expanded(
                                  child: TorqueLiveCounter(
                                    label: leftLabel,
                                    value: '$leftCount',
                                    child: TorqueStat(
                                      label: leftLabel,
                                      value: '$leftCount',
                                    ),
                                  ),
                                ),
                                const VerticalDivider(
                                  width: 24,
                                  thickness: 1,
                                  color: TorquePalette.border,
                                ),
                                Expanded(
                                  child: TorqueLiveCounter(
                                    label: overdueLabel,
                                    value: '$overdueCount',
                                    child: TorqueStat(
                                      label: overdueLabel,
                                      value: '$overdueCount',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
