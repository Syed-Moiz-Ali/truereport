import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'bay_grid.dart';
import 'bay_job_tile.dart';
import 'bay_live_tile.dart';

/// Body composition for the bay board (T2): loading skeleton, error,
/// empty states, live card, shift line, grid/done rows, load-more footer.
class BayBoardBody extends StatelessWidget {
  const BayBoardBody({
    required this.loading,
    required this.page0Error,
    required this.emptyQueue,
    required this.noMatches,
    required this.liveData,
    required this.compactCars,
    required this.summaryLine,
    required this.doneCount,
    required this.isDoneView,
    required this.loadingMore,
    required this.loadMoreError,
    required this.onOpenJob,
    required this.onRefresh,
    required this.onClearFilters,
    required this.onDoneTodayTap,
    required this.onRetryLoadMore,
    super.key,
  });

  final bool loading;
  final bool page0Error;
  final bool emptyQueue;
  final bool noMatches;
  final BayLiveCarData? liveData;
  final List<BayCompactCarData> compactCars;
  final String summaryLine;
  final int doneCount;
  final bool isDoneView;
  final bool loadingMore;
  final bool loadMoreError;
  final ValueChanged<String> onOpenJob;
  final VoidCallback onRefresh;
  final VoidCallback onClearFilters;
  final VoidCallback onDoneTodayTap;
  final VoidCallback onRetryLoadMore;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final width = MediaQuery.sizeOf(context).width;
    final liveData = this.liveData;
    final columns = BayGrid.columnsFor(
      width,
      MediaQuery.textScalerOf(context).scale(1) > 1.3,
    );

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
                TorqueSkeleton(width: 80, height: 14),
                SizedBox(height: TorqueTokens.s12),
                TorqueSkeleton(width: 240, height: 28),
                SizedBox(height: TorqueTokens.s8),
                TorqueSkeleton(width: 160, height: 20),
                SizedBox(height: TorqueTokens.s16),
                TorqueSkeleton(height: 6),
                SizedBox(height: TorqueTokens.s16),
                TorqueSkeleton(
                  height: TorqueTokens.controlHeight,
                  radius: TorqueTokens.radiusPill,
                ),
              ],
            ),
          ),
          const SizedBox(height: TorqueTokens.s16),
          Row(
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: TorqueTokens.s12),
                const Expanded(child: TorqueSkeleton(height: 148)),
              ],
            ],
          ),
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
      return TorqueSurface(
        padding: EdgeInsets.zero,
        child: TorqueEmpty(
          icon: emptyQueue ? Icons.directions_car_outlined : Icons.search_off,
          title: emptyQueue
              ? t(TechnicianKeys.technicianBayNoCar)
              : t(TechnicianKeys.technicianBayNoResults),
          message: emptyQueue
              ? t(TechnicianKeys.technicianBayEmptyBody)
              : t(TechnicianKeys.technicianNoJobsBody),
          action: TorqueButton(
            label: emptyQueue
                ? t(TechnicianKeys.refresh)
                : t(TechnicianKeys.technicianBayClear),
            variant: TorqueButtonVariant.tonal,
            onPressed: emptyQueue ? onRefresh : onClearFilters,
          ),
        ),
      );
    }

    // isDoneView comes from the constructor field.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (liveData != null) ...[
          BayLiveTile(data: liveData, onOpen: () => onOpenJob(liveData.id)),
          const SizedBox(height: TorqueTokens.s12),
        ],
        Text(
          summaryLine,
          style: type.meta.copyWith(fontWeight: FontWeight.w600).tabular(),
        ),
        if (compactCars.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s20),
          Row(
            children: [
              Expanded(
                child: Text(
                  isDoneView
                      ? t(TechnicianKeys.technicianBayDoneToday)
                      : t(TechnicianKeys.technicianBayLaterToday),
                  style: type.section,
                ),
              ),
              Text(
                t(TechnicianKeys.technicianBayJobsCount, {
                  'count': '${compactCars.length}',
                }),
                style: type.meta.tabular(),
              ),
            ],
          ),
          const SizedBox(height: TorqueTokens.s12),
          if (isDoneView)
            BayDoneList(cars: compactCars, onOpenJob: onOpenJob)
          else
            BayGrid(cars: compactCars, onOpenJob: onOpenJob),
        ],
        if (doneCount > 0 && !isDoneView) ...[
          const SizedBox(height: TorqueTokens.s16),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: TorqueRow(
              leading: const Icon(
                Icons.check_circle_outline,
                size: 22,
                color: TorquePalette.done,
              ),
              title: t(TechnicianKeys.technicianBayDoneRow, {
                'count': '$doneCount',
              }),
              trailing: const Icon(
                Icons.chevron_right,
                size: 20,
                color: TorquePalette.muted,
              ),
              onTap: onDoneTodayTap,
            ),
          ),
        ],
        if (loadingMore) ...[
          const SizedBox(height: TorqueTokens.s12),
          Row(
            children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: TorqueTokens.s12),
                const Expanded(child: TorqueSkeleton(height: 148)),
              ],
            ],
          ),
        ],
        if (loadMoreError) ...[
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
                    t(TechnicianKeys.genericError),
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
        const SizedBox(height: TorqueTokens.s16),
        Container(
          key: const Key('bay_end_rule'),
          height: 1,
          color: TorquePalette.border,
        ),
      ],
    );
  }
}
