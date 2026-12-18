import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/item_sync_badge.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_format.dart';
import 'bay_board_empty.dart';
import 'bay_group_summary.dart';
import 'bay_job_tile.dart';
import 'bay_live_tile.dart';

/// Body composition for the bay board (T2.5 enterprise anatomy): live hero,
/// next-up agenda row, later-today agenda rows (hour-grouped, capped with
/// inline expansion), expandable done-today group, load-more footer, and
/// the designed loading/error/empty states. The shift header + KPI strip
/// stay mounted above this body in every state (page-level).
class BayBoardBody extends StatelessWidget {
  const BayBoardBody({
    required this.loading,
    required this.page0Error,
    required this.emptyQueue,
    required this.noMatches,
    required this.liveData,
    required this.nextUpCar,
    required this.laterCars,
    required this.doneCars,
    required this.groupToStart,
    required this.groupActive,
    required this.groupDone,
    required this.doneSummaryLabel,
    required this.doneExpanded,
    required this.expandedLater,
    required this.laterTitle,
    required this.isDoneView,
    required this.loadingMore,
    required this.loadMoreErrorText,
    required this.footerText,
    required this.onOpenJob,
    required this.onRefresh,
    required this.onCreateJob,
    required this.onClearFilters,
    required this.onToggleDone,
    required this.onExpandLater,
    required this.onRetryLoadMore,
    super.key,
  });

  final bool loading;
  final bool page0Error;
  final bool emptyQueue;
  final bool noMatches;
  final BayLiveCarData? liveData;
  final BayCompactCarData? nextUpCar;
  final List<BayCompactCarData> laterCars;
  final List<BayCompactCarData> doneCars;

  /// Ready / active / done counts from the same buckets as the rows.
  final int groupToStart;
  final int groupActive;
  final int groupDone;
  final String? doneSummaryLabel;
  final bool doneExpanded;
  final bool expandedLater;
  final String laterTitle;
  final bool isDoneView;
  final bool loadingMore;
  final String? loadMoreErrorText;
  final String footerText;
  final ValueChanged<String> onOpenJob;
  final VoidCallback onRefresh;
  final VoidCallback onCreateJob;
  final VoidCallback onClearFilters;
  final VoidCallback onToggleDone;
  final VoidCallback onExpandLater;
  final VoidCallback onRetryLoadMore;

  static const int _laterCap = 5;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;

    if (loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const TorqueSurface(
            padding: EdgeInsetsDirectional.all(TorqueTokens.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TorqueSkeleton(
                      width: 96,
                      height: 96,
                      radius: TorqueTokens.radiusField,
                    ),
                    SizedBox(width: TorqueTokens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TorqueSkeleton(width: 80, height: 14),
                          SizedBox(height: TorqueTokens.s12),
                          TorqueSkeleton(width: 200, height: 22),
                          SizedBox(height: TorqueTokens.s8),
                          TorqueSkeleton(width: 140, height: 18),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: TorqueTokens.s16),
                TorqueSkeleton(height: 10),
                SizedBox(height: TorqueTokens.s16),
                TorqueSkeleton(
                  height: TorqueTokens.controlHeight,
                  radius: TorqueTokens.radiusPill,
                ),
              ],
            ),
          ),
          const SizedBox(height: TorqueTokens.s16),
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(height: TorqueTokens.s12),
            const TorqueSkeleton(height: 88),
          ],
        ],
      );
    }

    if (page0Error) {
      return TorqueSurface(
        padding: EdgeInsets.zero,
        child: TorqueError(
          message: t(TechnicianKeys.genericError),
          retryLabel: t(TechnicianKeys.retryAction),
          onRetry: onRefresh,
        ),
      );
    }

    if (emptyQueue || noMatches) {
      return BayBoardEmpty(
        emptyQueue: emptyQueue,
        onCreateJob: onCreateJob,
        onRefresh: onRefresh,
        onClearFilters: onClearFilters,
      );
    }

    final visibleLater = expandedLater
        ? laterCars
        : laterCars.take(_laterCap).toList();
    final hiddenCount = laterCars.length - visibleLater.length;
    final groupByHour = visibleLater.length > 3;
    final hasGroups =
        !isDoneView && (groupToStart + groupActive + groupDone) > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasGroups) ...[
          BayGroupSummary(
            toStart: groupToStart,
            active: groupActive,
            done: groupDone,
          ),
          const SizedBox(height: TorqueTokens.s16),
        ],
        if (liveData != null) ...[
          BayLiveTile(data: liveData!, onOpen: () => onOpenJob(liveData!.id)),
        ],
        if (nextUpCar != null) ...[
          const SizedBox(height: TorqueTokens.s20),
          TorqueSectionHeader(
            micro: _nextMicro(t, nextUpCar!.time),
            countText: bayJobsCountLabel(t, 1),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: _bayAgendaRow(
              context,
              nextUpCar!,
              () => onOpenJob(nextUpCar!.id),
              key: Key('bay_agenda_${nextUpCar!.id}'),
            ),
          ),
        ],
        if (laterCars.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s20),
          TorqueSectionHeader(
            title: laterTitle,
            countText: bayJobsCountLabel(t, laterCars.length),
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < visibleLater.length; i++) ...[
                  if (groupByHour && _hourChanged(visibleLater, i))
                    _HourHeader(hour: _hourOf(visibleLater[i].time)),
                  if (i > 0 && !(groupByHour && _hourChanged(visibleLater, i)))
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                    ),
                  _bayAgendaRow(
                    context,
                    visibleLater[i],
                    () => onOpenJob(visibleLater[i].id),
                    key: Key('bay_agenda_${visibleLater[i].id}'),
                  ),
                ],
                if (hiddenCount > 0)
                  TorqueRow(
                    key: const Key('bay-later-more'),
                    title: t(
                      TechnicianKeys.technicianBayMore,
                      <String, Object?>{'count': hiddenCount},
                    ),
                    trailing: const Icon(
                      Icons.expand_more,
                      size: 20,
                      color: TorquePalette.muted,
                    ),
                    onTap: onExpandLater,
                  ),
              ],
            ),
          ),
        ],
        if (doneCars.isNotEmpty && isDoneView) ...[
          const SizedBox(height: TorqueTokens.s20),
          TorqueSectionHeader(
            title: laterTitle,
            countText: bayJobsCountLabel(t, doneCars.length),
          ),
          const SizedBox(height: TorqueTokens.s12),
          BayDoneList(cars: doneCars, onOpenJob: onOpenJob),
        ],
        if (doneCars.isNotEmpty && !isDoneView && doneSummaryLabel != null) ...[
          const SizedBox(height: TorqueTokens.s16),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: TorqueRow(
              leading: const Icon(
                Icons.check_circle_outline,
                size: 22,
                color: TorquePalette.done,
              ),
              title: doneSummaryLabel!,
              trailing: Icon(
                doneExpanded ? Icons.expand_less : Icons.chevron_right,
                size: 20,
                color: TorquePalette.muted,
              ),
              onTap: onToggleDone,
            ),
          ),
          if (doneExpanded) ...[
            const SizedBox(height: TorqueTokens.s12),
            BayDoneList(cars: doneCars, onOpenJob: onOpenJob),
          ],
        ],
        if (loadingMore) ...[
          const SizedBox(height: TorqueTokens.s12),
          const Row(
            children: [
              Expanded(child: TorqueSkeleton(height: 88)),
              SizedBox(width: TorqueTokens.s12),
              Expanded(child: TorqueSkeleton(height: 88)),
            ],
          ),
        ],
        if (loadMoreErrorText != null) ...[
          const SizedBox(height: TorqueTokens.s12),
          Container(
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
            decoration: BoxDecoration(
              color: TorquePalette.dangerSoft,
              borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    loadMoreErrorText!,
                    style: type.bodySm.copyWith(color: TorquePalette.danger),
                  ),
                ),
                TorqueButton(
                  label: t(TechnicianKeys.retryAction),
                  variant: TorqueButtonVariant.text,
                  onPressed: onRetryLoadMore,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: TorqueTokens.s20),
        Container(
          key: const Key('bay_end_rule'),
          height: 1,
          color: TorquePalette.border,
        ),
        const SizedBox(height: TorqueTokens.s12),
        Text(
          footerText,
          style: type.meta.tabular(),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  String _nextMicro(UiStrings t, String time) =>
      '${t(TechnicianKeys.technicianBayNext)} · $time'.toUpperCase();

  String _hourOf(String time) =>
      time.length >= 2 ? '${time.substring(0, 2)}:00' : time;

  bool _hourChanged(List<BayCompactCarData> rows, int i) =>
      i == 0 || _hourOf(rows[i].time) != _hourOf(rows[i - 1].time);
}

/// Bay adapter onto the shared [TorqueAgendaRow]: time leading column,
/// 52px vehicle image, plate+customer secondary, chip-over-chevron
/// trailing column (72 wide).
TorqueAgendaRow _bayAgendaRow(
  BuildContext context,
  BayCompactCarData data,
  VoidCallback onTap, {
  Key? key,
}) {
  return TorqueAgendaRow(
    key: key,
    leadingLabel: data.time,
    image: const TorqueVehicleImage(size: 52),
    title: data.vehicle,
    secondary: Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        BayPlatePill(text: data.plate),
        Text(
          data.customer,
          style: context.torque.type.meta.copyWith(color: TorquePalette.muted),
          maxLines: 2,
        ),
        if (data.syncState != null)
          ItemSyncBadge(state: data.syncState!, compact: true),
      ],
    ),
    trailing: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueStatusChip(label: data.statusLabel, tone: data.statusTone),
        const SizedBox(height: TorqueTokens.s4),
        const Icon(Icons.chevron_right, size: 20, color: TorquePalette.muted),
      ],
    ),
    onTap: onTap,
  );
}

class _HourHeader extends StatelessWidget {
  const _HourHeader({required this.hour});

  final String hour;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s12,
        TorqueTokens.s16,
        TorqueTokens.s4,
      ),
      child: Text(hour, style: type.eyebrow.tabular()),
    );
  }
}
