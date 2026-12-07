import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

class SyncOperationRowData {
  const SyncOperationRowData({
    required this.id,
    required this.icon,
    required this.typeLabel,
    required this.timeLabel,
    required this.stateLabel,
    required this.stateTone,
    required this.failed,
    this.itemLabel,
    this.failedReason,
    this.onOpenItem,
    this.onRetry,
  });

  final String id;
  final IconData icon;
  final String typeLabel;
  final String? itemLabel;
  final String timeLabel;
  final String stateLabel;
  final PitTone stateTone;
  final bool failed;
  final String? failedReason;
  final VoidCallback? onOpenItem;
  final VoidCallback? onRetry;
}

class SyncJobGroupData {
  const SyncJobGroupData({
    required this.vehicle,
    required this.plate,
    required this.countLabel,
    required this.operations,
  });

  final String vehicle;
  final String plate;
  final String countLabel;
  final List<SyncOperationRowData> operations;
}

/// Presentational Pit Lane sync outbox screen.
class SyncView extends StatelessWidget {
  const SyncView({
    required this.title,
    required this.subtitle,
    required this.backTooltip,
    required this.onBack,
    required this.loading,
    required this.hasError,
    required this.errorTitle,
    required this.errorBody,
    required this.retryLabel,
    required this.onRetryLoad,
    required this.totalCount,
    required this.waitingLabel,
    required this.oldestLabel,
    required this.syncStatusLabel,
    required this.syncStatusTone,
    required this.syncNowLabel,
    required this.canSync,
    required this.syncing,
    required this.onSyncNow,
    required this.conflictsCount,
    required this.conflictsMessage,
    required this.reviewLabel,
    required this.onReviewConflicts,
    required this.groups,
    required this.allClearMessage,
    required this.backLabel,
    required this.openItemLabel,
    required this.retryItemLabel,
    this.offlineMessage,
    super.key,
  });

  static const double maxWidth = 760;

  final String title;
  final String subtitle;
  final String backTooltip;
  final VoidCallback onBack;

  final bool loading;
  final bool hasError;
  final String errorTitle;
  final String errorBody;
  final String retryLabel;
  final VoidCallback onRetryLoad;

  final int totalCount;
  final String waitingLabel;
  final String? oldestLabel;
  final String syncStatusLabel;
  final PitTone syncStatusTone;
  final String syncNowLabel;
  final bool canSync;
  final bool syncing;
  final VoidCallback onSyncNow;

  final int conflictsCount;
  final String conflictsMessage;
  final String reviewLabel;
  final VoidCallback? onReviewConflicts;

  final List<SyncJobGroupData> groups;
  final String allClearMessage;
  final String backLabel;
  final String openItemLabel;
  final String retryItemLabel;
  final String? offlineMessage;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final topBar = PitTopBar(
      title: title,
      subtitle: subtitle,
      leading: PitIconButton(
        key: const Key('sync-back'),
        icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
        tooltip: backTooltip,
        onPressed: onBack,
      ),
    );

    if (loading) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              topBar,
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsetsDirectional.all(pit.space.s16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: maxWidth),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const PitSkeleton(height: 160),
                          SizedBox(height: pit.space.s16),
                          const PitSkeleton(height: 64),
                          SizedBox(height: pit.space.s8),
                          const PitSkeleton(height: 64),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (hasError && groups.isEmpty) {
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              topBar,
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: PitError(
                      title: errorTitle,
                      body: errorBody,
                      retryLabel: retryLabel,
                      onRetry: onRetryLoad,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsetsDirectional.fromSTEB(
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s16,
                  pit.space.s24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasError) ...[
                          PitNote(
                            key: const Key('sync-error-banner'),
                            tone: PitTone.danger,
                            icon: Icons.error_outline,
                            message: errorBody,
                            action: PitButton(
                              label: retryLabel,
                              variant: PitButtonVariant.tonal,
                              onPressed: onRetryLoad,
                            ),
                          ),
                          SizedBox(height: pit.space.s12),
                        ],
                        if (offlineMessage != null) ...[
                          PitNote(
                            key: const Key('sync-offline-banner'),
                            tone: PitTone.warning,
                            icon: Icons.cloud_off_outlined,
                            message: offlineMessage!,
                          ),
                          SizedBox(height: pit.space.s12),
                        ],
                        if (totalCount == 0 && conflictsCount == 0) ...[
                          PitNote(
                            key: const Key('sync-all-clear'),
                            tone: PitTone.success,
                            icon: Icons.check_circle_outline,
                            message: allClearMessage,
                          ),
                          SizedBox(height: pit.space.s20),
                          PitButton(
                            key: const Key('sync-all-clear-back'),
                            label: backLabel,
                            variant: PitButtonVariant.tonal,
                            expand: true,
                            onPressed: onBack,
                          ),
                        ] else ...[
                          _OutboxHeroCard(
                            totalCount: totalCount,
                            waitingLabel: waitingLabel,
                            oldestLabel: oldestLabel,
                            syncStatusLabel: syncStatusLabel,
                            syncStatusTone: syncStatusTone,
                            syncNowLabel: syncNowLabel,
                            canSync: canSync,
                            syncing: syncing,
                            onSyncNow: onSyncNow,
                            offlineMessage: offlineMessage,
                          ),
                          if (conflictsCount > 0) ...[
                            SizedBox(height: pit.space.s16),
                            PitNote(
                              key: const Key('sync-conflicts-banner'),
                              tone: PitTone.warning,
                              icon: Icons.sync_problem_outlined,
                              message: conflictsMessage,
                              action: onReviewConflicts == null
                                  ? null
                                  : PitButton(
                                      key: const Key('sync-conflicts-review'),
                                      label: reviewLabel,
                                      variant: PitButtonVariant.tonal,
                                      onPressed: onReviewConflicts,
                                    ),
                            ),
                          ],
                          for (final group in groups) ...[
                            SizedBox(height: pit.space.s20),
                            _GroupHeader(group: group),
                            SizedBox(height: pit.space.s8),
                            PitList(
                              children: [
                                for (final op in group.operations)
                                  _OperationRow(
                                    op: op,
                                    openItemLabel: openItemLabel,
                                    retryItemLabel: retryItemLabel,
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutboxHeroCard extends StatelessWidget {
  const _OutboxHeroCard({
    required this.totalCount,
    required this.waitingLabel,
    required this.oldestLabel,
    required this.syncStatusLabel,
    required this.syncStatusTone,
    required this.syncNowLabel,
    required this.canSync,
    required this.syncing,
    required this.onSyncNow,
    required this.offlineMessage,
  });

  final int totalCount;
  final String waitingLabel;
  final String? oldestLabel;
  final String syncStatusLabel;
  final PitTone syncStatusTone;
  final String syncNowLabel;
  final bool canSync;
  final bool syncing;
  final VoidCallback onSyncNow;
  final String? offlineMessage;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitCard(
      key: const Key('sync-hero-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(waitingLabel, style: pit.type.eyebrow),
              ),
              PitStatus(label: syncStatusLabel, tone: syncStatusTone),
            ],
          ),
          SizedBox(height: pit.space.s8),
          Wrap(
            spacing: pit.space.s12,
            runSpacing: pit.space.s4,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '$totalCount',
                  style: const TextStyle(
                    fontSize: 48,
                    height: 56 / 48,
                    fontWeight: FontWeight.w800,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ).copyWith(color: pit.colors.ink),
                ),
              ),
              if (oldestLabel != null)
                Padding(
                  padding: EdgeInsets.only(bottom: pit.space.s8),
                  child: Text(
                    oldestLabel!,
                    style: pit.type.meta.copyWith(color: pit.colors.ink2),
                  ),
                ),
            ],
          ),
          SizedBox(height: pit.space.s16),
          PitButton(
            key: const Key('sync-now-button'),
            label: syncNowLabel,
            icon: Icons.sync_rounded,
            expand: true,
            loading: syncing,
            onPressed: canSync ? onSyncNow : null,
          ),
          if (offlineMessage != null) ...[
            SizedBox(height: pit.space.s8),
            Text(
              offlineMessage!,
              style: pit.type.meta.copyWith(color: pit.colors.ink2),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final SyncJobGroupData group;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: pit.space.s8,
            runSpacing: pit.space.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(group.vehicle, style: pit.type.section),
              ),
              if (group.plate.isNotEmpty) PitPlate(plate: group.plate, dense: true),
            ],
          ),
        ),
        SizedBox(width: pit.space.s8),
        Text(
          group.countLabel,
          style: pit.type.meta.copyWith(color: pit.colors.ink2),
        ),
      ],
    );
  }
}

class _OperationRow extends StatelessWidget {
  const _OperationRow({
    required this.op,
    required this.openItemLabel,
    required this.retryItemLabel,
  });

  final SyncOperationRowData op;
  final String openItemLabel;
  final String retryItemLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PitRow(
          minHeight: 64,
          leading: Icon(op.icon, size: pit.space.s20, color: pit.colors.ink2),
          title: Text(
            op.typeLabel,
            style: pit.type.title.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Wrap(
            spacing: pit.space.s8,
            runSpacing: pit.space.s4,
            children: [
              if (op.itemLabel != null && op.itemLabel!.trim().isNotEmpty)
                Text(
                  op.itemLabel!,
                  style: pit.type.meta.copyWith(color: pit.colors.ink2),
                ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  op.timeLabel,
                  style: pit.type.meta.copyWith(color: pit.colors.ink2),
                ),
              ),
            ],
          ),
          trailing: PitStatus(label: op.stateLabel, tone: op.stateTone),
        ),
        if (op.failed) ...[
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              pit.space.s16 + pit.space.s20 + pit.space.s12,
              0,
              pit.space.s16,
              pit.space.s12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (op.failedReason != null)
                  Text(
                    op.failedReason!,
                    style: pit.type.bodySm.copyWith(
                      color: pit.tones.pair(PitTone.danger).$1,
                    ),
                  ),
                SizedBox(height: pit.space.s8),
                Wrap(
                  spacing: pit.space.s8,
                  runSpacing: pit.space.s8,
                  children: [
                    if (op.onOpenItem != null)
                      PitButton(
                        key: ValueKey<String>('sync-open-${op.id}'),
                        label: openItemLabel,
                        variant: PitButtonVariant.tonal,
                        onPressed: op.onOpenItem,
                      ),
                    if (op.onRetry != null)
                      PitButton(
                        key: ValueKey<String>('sync-retry-${op.id}'),
                        label: retryItemLabel,
                        variant: PitButtonVariant.ghost,
                        onPressed: op.onRetry,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
