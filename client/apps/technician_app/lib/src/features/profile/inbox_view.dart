import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

class InboxItemData {
  const InboxItemData({
    required this.id,
    required this.icon,
    required this.title,
    required this.body,
    required this.timeLabel,
    required this.unread,
    required this.onTap,
    this.onMarkRead,
  });

  final String id;
  final IconData icon;
  final String title;
  final String body;
  final String timeLabel;
  final bool unread;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;
}

/// Presentational Pit Lane notification inbox screen.
class InboxView extends StatelessWidget {
  const InboxView({
    required this.title,
    required this.backTooltip,
    required this.onBack,
    required this.loading,
    required this.hasError,
    required this.errorTitle,
    required this.errorBody,
    required this.retryLabel,
    required this.onRetry,
    required this.emptyTitle,
    required this.backLabel,
    required this.markReadLabel,
    required this.items,
    required this.onRefresh,
    this.hasMore = false,
    this.loadingMore = false,
    this.loadMoreLabel,
    this.onLoadMore,
    this.subtitle,
    this.offlineMessage,
    super.key,
  });

  static const double maxWidth = 760;

  final String title;
  final String? subtitle;
  final String backTooltip;
  final VoidCallback onBack;

  final bool loading;
  final bool hasError;
  final String errorTitle;
  final String errorBody;
  final String retryLabel;
  final VoidCallback onRetry;

  final String emptyTitle;
  final String backLabel;
  final String markReadLabel;
  final String? offlineMessage;

  final List<InboxItemData> items;
  final Future<void> Function() onRefresh;
  final bool hasMore;
  final bool loadingMore;
  final String? loadMoreLabel;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final topBar = PitTopBar(
      title: title,
      subtitle: subtitle,
      leading: PitIconButton(
        key: const Key('inbox-back'),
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
                          const PitSkeleton(height: 76),
                          SizedBox(height: pit.space.s8),
                          const PitSkeleton(height: 76),
                          SizedBox(height: pit.space.s8),
                          const PitSkeleton(height: 76),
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

    if (hasError && items.isEmpty) {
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
                      onRetry: onRetry,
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
              child: RefreshIndicator(
                onRefresh: onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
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
                          if (offlineMessage != null) ...[
                            PitNote(
                              key: const Key('inbox-offline-note'),
                              tone: PitTone.warning,
                              icon: Icons.cloud_off_rounded,
                              message: offlineMessage!,
                            ),
                            SizedBox(height: pit.space.s12),
                          ],
                          if (items.isEmpty)
                            PitEmpty(
                              key: const Key('inbox-empty'),
                              title: emptyTitle,
                              body: '',
                              action: PitButton(
                                key: const Key('inbox-empty-back'),
                                label: backLabel,
                                variant: PitButtonVariant.tonal,
                                onPressed: onBack,
                              ),
                            )
                          else ...[
                            PitList(
                              children: [
                                for (final item in items)
                                  _InboxRow(
                                    item: item,
                                    markReadLabel: markReadLabel,
                                  ),
                              ],
                            ),
                            if (hasMore && loadMoreLabel != null) ...[
                              SizedBox(height: pit.space.s12),
                              PitButton(
                                key: const Key('inbox-load-more'),
                                label: loadMoreLabel!,
                                variant: PitButtonVariant.tonal,
                                expand: true,
                                loading: loadingMore,
                                onPressed: loadingMore ? null : onLoadMore,
                              ),
                            ],
                          ],
                        ],
                      ),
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

class _InboxRow extends StatelessWidget {
  const _InboxRow({required this.item, required this.markReadLabel});

  final InboxItemData item;
  final String markReadLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitRow(
      key: Key('inbox-row-${item.id}'),
      minHeight: 72,
      onTap: item.onTap,
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            item.icon,
            color: item.unread ? pit.colors.ink : pit.colors.ink3,
          ),
          if (item.unread)
            PositionedDirectional(
              end: -2,
              top: -2,
              child: Container(
                key: Key('inbox-unread-dot-${item.id}'),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pit.colors.accent,
                ),
              ),
            ),
        ],
      ),
      title: Text(
        item.title,
        style: TextStyle(
          fontSize: 15,
          height: 20 / 15,
          fontWeight: item.unread ? FontWeight.w700 : FontWeight.w500,
          color: item.unread ? pit.colors.ink : pit.colors.ink2,
        ),
      ),
      subtitle: item.body.isEmpty
          ? null
          : Text(
              item.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 17 / 12.5,
                color: pit.colors.ink2,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.timeLabel.isNotEmpty)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                item.timeLabel,
                style: pit.type.meta.copyWith(color: pit.colors.ink3),
              ),
            ),
          if (item.unread && item.onMarkRead != null) ...[
            SizedBox(width: pit.space.s4),
            PitIconButton(
              key: Key('inbox-mark-read-${item.id}'),
              icon: Icons.done_rounded,
              tooltip: markReadLabel,
              onPressed: item.onMarkRead,
            ),
          ],
        ],
      ),
    );
  }
}
