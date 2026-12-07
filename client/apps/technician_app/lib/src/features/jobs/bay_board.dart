import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

class BayLiveCarData {
  const BayLiveCarData({
    required this.id,
    required this.statusLabel,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.customer,
    required this.jobRef,
    required this.done,
    required this.total,
    required this.progressText,
    required this.actionLabel,
  });

  final String id;
  final String statusLabel;
  final String time;
  final String vehicle;
  final String plate;
  final String customer;
  final String jobRef;
  final int done;
  final int total;
  final String progressText;
  final String actionLabel;
}

class BayCompactCarData {
  const BayCompactCarData({
    required this.id,
    required this.time,
    required this.vehicle,
    required this.plate,
    required this.statusLabel,
    required this.statusTone,
    required this.progressText,
  });

  final String id;
  final String time;
  final String vehicle;
  final String plate;
  final String statusLabel;
  final PitTone statusTone;
  final String progressText;
}

class BayBoard extends StatelessWidget {
  const BayBoard({
    required this.title,
    required this.dateLabel,
    required this.filterTooltip,
    required this.notificationsTooltip,
    required this.filterActive,
    required this.onFilter,
    required this.onNotifications,
    required this.onRefresh,
    required this.scrollController,
    required this.loading,
    required this.loadingMore,
    required this.loadMoreError,
    required this.onRetryLoadMore,
    required this.toStartCount,
    required this.inProgressCount,
    required this.doneCount,
    required this.shiftSummaryLine,
    required this.toStartLabel,
    required this.inProgressLabel,
    required this.doneLabel,
    required this.todayLabel,
    required this.sectionTitle,
    required this.sectionMeta,
    required this.doneRowLabel,
    required this.cars,
    required this.onOpenJob,
    required this.onDoneTodayTap,
    this.liveCar,
    this.offlineMessage,
    this.emptyTitle,
    this.emptyBody,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.errorTitle,
    this.errorBody,
    this.errorRetryLabel,
    this.onRetry,
    super.key,
  });

  final String title;
  final String dateLabel;
  final String filterTooltip;
  final String notificationsTooltip;
  final bool filterActive;
  final VoidCallback onFilter;
  final VoidCallback onNotifications;
  final Future<void> Function() onRefresh;
  final ScrollController scrollController;
  final bool loading;
  final bool loadingMore;
  final bool loadMoreError;
  final VoidCallback onRetryLoadMore;
  final int toStartCount;
  final int inProgressCount;
  final int doneCount;
  final String shiftSummaryLine;
  final String toStartLabel;
  final String inProgressLabel;
  final String doneLabel;
  final String todayLabel;
  final String sectionTitle;
  final String sectionMeta;
  final String doneRowLabel;
  final List<BayCompactCarData> cars;
  final ValueChanged<String> onOpenJob;
  final VoidCallback onDoneTodayTap;
  final BayLiveCarData? liveCar;
  final String? offlineMessage;
  final String? emptyTitle;
  final String? emptyBody;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final String? errorTitle;
  final String? errorBody;
  final String? errorRetryLabel;
  final VoidCallback? onRetry;

  static const double _topBarHeight = 72;
  static const double _liveDesktopWidth = 720;
  static const double _filterDotSize = 6;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final width = MediaQuery.sizeOf(context).width;
    final isLarge = width >= PitTokens.bpLarge;
    final hasRail = width >= PitTokens.bpExpanded;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final gridColumns = highScale
        ? (width < PitTokens.bpExpanded ? 1 : 2)
        : (isLarge ? 3 : 2);
    final bottomInset = hasRail
        ? pit.space.s24 + MediaQuery.paddingOf(context).bottom
        : pit.sizes.dock + pit.space.s16 + MediaQuery.paddingOf(context).bottom;

    return Column(
      children: [
        _BayHeader(
          title: title,
          dateLabel: dateLabel,
          filterTooltip: filterTooltip,
          notificationsTooltip: notificationsTooltip,
          filterActive: filterActive,
          isLarge: isLarge,
          onFilter: onFilter,
          onNotifications: onNotifications,
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: CustomScrollView(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    isLarge ? 0 : pit.space.s16,
                    pit.space.s16,
                    isLarge ? 0 : pit.space.s16,
                    bottomInset,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: PitTokens.widthBoard,
                        ),
                        child: _buildBody(
                          context,
                          isLarge: isLarge,
                          gridColumns: gridColumns,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required bool isLarge,
    required int gridColumns,
  }) {
    final pit = context.pit;

    if (loading) {
      return _BayLoadingSkeleton(isLarge: isLarge);
    }

    if (errorTitle != null) {
      return PitCard(
        child: PitError(
          title: errorTitle!,
          body: errorBody ?? '',
          retryLabel: errorRetryLabel ?? 'Retry',
          onRetry: onRetry ?? () {},
        ),
      );
    }

    if (emptyTitle != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (offlineMessage != null) ...[
            PitNote(message: offlineMessage!, tone: PitTone.warning),
            SizedBox(height: pit.space.s16),
          ],
          PitCard(
            child: PitEmpty(
              title: emptyTitle!,
              body: emptyBody ?? '',
              action: emptyActionLabel != null && onEmptyAction != null
                  ? PitButton(
                      label: emptyActionLabel!,
                      variant: PitButtonVariant.tonal,
                      onPressed: onEmptyAction,
                    )
                  : null,
            ),
          ),
        ],
      );
    }

    final liveWidget = liveCar == null
        ? null
        : PitCarTile(
            key: const Key('bay_live_tile'),
            variant: PitCarTileVariant.live,
            time: liveCar!.time,
            vehicle: liveCar!.vehicle,
            plate: liveCar!.plate,
            statusLabel: liveCar!.statusLabel,
            done: liveCar!.done,
            total: liveCar!.total,
            customer: liveCar!.customer,
            jobRef: liveCar!.jobRef,
            progressText: liveCar!.progressText,
            actionLabel: liveCar!.actionLabel,
            onTap: () => onOpenJob(liveCar!.id),
          );

    final rows = <Widget>[];
    for (var i = 0; i < cars.length; i += gridColumns) {
      final slice = cars.skip(i).take(gridColumns).toList();
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < gridColumns; c++) ...[
              Expanded(
                child: c < slice.length
                    ? PitCarTile(
                        key: Key('bay_tile_${slice[c].id}'),
                        variant: PitCarTileVariant.compact,
                        time: slice[c].time,
                        vehicle: slice[c].vehicle,
                        plate: slice[c].plate,
                        statusLabel: slice[c].statusLabel,
                        statusTone: slice[c].statusTone,
                        total: 0,
                        progressText: slice[c].progressText,
                        onTap: () => onOpenJob(slice[c].id),
                      )
                    : const SizedBox.shrink(),
              ),
              if (c < gridColumns - 1) SizedBox(width: pit.space.s12),
            ],
          ],
        ),
      );
      if (i + gridColumns < cars.length) {
        rows.add(SizedBox(height: pit.space.s12));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (offlineMessage != null) ...[
          PitNote(message: offlineMessage!, tone: PitTone.warning),
          SizedBox(height: pit.space.s16),
        ],
        if (isLarge)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (liveWidget != null)
                SizedBox(width: _liveDesktopWidth, child: liveWidget),
              if (liveWidget != null) SizedBox(width: pit.space.s20),
              Expanded(
                child: _TodayStatTile(
                  title: todayLabel,
                  toStartCount: toStartCount,
                  inProgressCount: inProgressCount,
                  doneCount: doneCount,
                  toStartLabel: toStartLabel,
                  inProgressLabel: inProgressLabel,
                  doneLabel: doneLabel,
                ),
              ),
            ],
          )
        else ...[
          if (liveWidget != null) ...[
            liveWidget,
            SizedBox(height: pit.space.s12),
          ],
          Text(
            shiftSummaryLine,
            style: pit.type.bodySm.copyWith(
              color: pit.colors.ink2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (cars.isNotEmpty) ...[
          SizedBox(height: pit.space.s20),
          PitSectionHeader(title: sectionTitle, meta: sectionMeta),
          SizedBox(height: pit.space.s12),
          ...rows,
        ],
        if (doneCount > 0) ...[
          SizedBox(height: pit.space.s16),
          PitCarTile(
            variant: PitCarTileVariant.done,
            time: '',
            vehicle: doneRowLabel,
            plate: '',
            statusLabel: '',
            total: 0,
            onTap: onDoneTodayTap,
          ),
        ],
        if (loadingMore) ...[
          SizedBox(height: pit.space.s12),
          const _BayMoreSkeleton(),
        ],
        if (loadMoreError) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            message: errorBody ?? 'Could not load more jobs.',
            tone: PitTone.danger,
            action: PitButton(
              label: errorRetryLabel ?? 'Retry',
              variant: PitButtonVariant.text,
              onPressed: onRetryLoadMore,
            ),
          ),
        ],
        SizedBox(height: pit.space.s16),
        const PitDivider(key: Key('bay_end_rule')),
      ],
    );
  }
}

class _BayHeader extends StatelessWidget {
  const _BayHeader({
    required this.title,
    required this.dateLabel,
    required this.filterTooltip,
    required this.notificationsTooltip,
    required this.filterActive,
    required this.isLarge,
    required this.onFilter,
    required this.onNotifications,
  });

  final String title;
  final String dateLabel;
  final String filterTooltip;
  final String notificationsTooltip;
  final bool filterActive;
  final bool isLarge;
  final VoidCallback onFilter;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: BayBoard._topBarHeight),
      padding: EdgeInsetsDirectional.symmetric(
        horizontal: isLarge ? 0 : pit.space.s16,
        vertical: pit.space.s8,
      ),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(bottom: BorderSide(color: pit.colors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: pit.type.page),
                      Text(dateLabel, style: pit.type.meta),
                    ],
                  ),
                ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PitIconButton(
                      icon: Icons.filter_list,
                      tooltip: filterTooltip,
                      selected: filterActive,
                      onPressed: onFilter,
                    ),
                    if (filterActive)
                      PositionedDirectional(
                        end: 8,
                        top: 8,
                        child: Container(
                          width: BayBoard._filterDotSize,
                          height: BayBoard._filterDotSize,
                          decoration: BoxDecoration(
                            color: pit.colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: pit.space.s8),
                PitIconButton(
                  icon: Icons.notifications_none,
                  tooltip: notificationsTooltip,
                  onPressed: onNotifications,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayStatTile extends StatelessWidget {
  const _TodayStatTile({
    required this.title,
    required this.toStartCount,
    required this.inProgressCount,
    required this.doneCount,
    required this.toStartLabel,
    required this.inProgressLabel,
    required this.doneLabel,
  });

  final String title;
  final int toStartCount;
  final int inProgressCount;
  final int doneCount;
  final String toStartLabel;
  final String inProgressLabel;
  final String doneLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: pit.type.section),
          SizedBox(height: pit.space.s16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$toStartCount', style: pit.type.display),
                    Text(toStartLabel, style: pit.type.meta),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$inProgressCount',
                      style: pit.type.display.copyWith(color: pit.colors.accent),
                    ),
                    Text(inProgressLabel, style: pit.type.meta),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$doneCount', style: pit.type.display),
                    Text(doneLabel, style: pit.type.meta),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BayLoadingSkeleton extends StatelessWidget {
  const _BayLoadingSkeleton({required this.isLarge});

  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        PitCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const PitSkeleton(width: 80, height: 14),
              SizedBox(height: pit.space.s12),
              const PitSkeleton(width: 240, height: 28),
              SizedBox(height: pit.space.s8),
              const PitSkeleton(width: 160, height: 20),
              SizedBox(height: pit.space.s16),
              const PitSkeleton(height: 6),
              SizedBox(height: pit.space.s16),
              const PitSkeleton(height: 56, radius: PitTokens.radiusControl),
            ],
          ),
        ),
        SizedBox(height: pit.space.s16),
        Row(
          children: [
            const Expanded(
              child: PitSkeleton(height: 148, radius: PitTokens.radiusCard),
            ),
            SizedBox(width: pit.space.s12),
            const Expanded(
              child: PitSkeleton(height: 148, radius: PitTokens.radiusCard),
            ),
            if (isLarge) ...[
              SizedBox(width: pit.space.s12),
              const Expanded(
                child: PitSkeleton(height: 148, radius: PitTokens.radiusCard),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _BayMoreSkeleton extends StatelessWidget {
  const _BayMoreSkeleton();

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      children: [
        const Expanded(
          child: PitSkeleton(height: 148, radius: PitTokens.radiusCard),
        ),
        SizedBox(width: pit.space.s12),
        const Expanded(
          child: PitSkeleton(height: 148, radius: PitTokens.radiusCard),
        ),
      ],
    );
  }
}
