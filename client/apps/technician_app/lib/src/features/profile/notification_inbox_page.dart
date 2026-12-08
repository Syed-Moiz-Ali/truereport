import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/inbox_format.dart';
import 'package:technician_app/src/features/profile/inbox_view.dart';
import 'package:technician_app/src/technician_providers.dart';

/// Pit Lane notification inbox for `/inbox`.
class NotificationInboxPage extends ConsumerWidget {
  const NotificationInboxPage({super.key});

  Future<void> _markRead(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final t = UiStrings.of(context);
    try {
      await ref.read(technicianInboxProvider.notifier).markRead(id);
    } on Object {
      if (context.mounted) {
        showAppSnackBar(context, message: t(TechnicianKeys.genericError));
      }
    }
  }

  Future<void> _loadMore(BuildContext context, WidgetRef ref) async {
    final t = UiStrings.of(context);
    try {
      await ref.read(technicianInboxProvider.notifier).loadMore();
    } on Object {
      if (context.mounted) {
        showAppSnackBar(context, message: t(TechnicianKeys.genericError));
      }
    }
  }

  Future<void> _openItem(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> row,
    Map<String, dynamic> payload,
  ) async {
    final id = (row['id'] ?? '').toString();
    if (row['readAt'] == null && id.isNotEmpty) {
      await _markRead(context, ref, id);
    }
    final jobId = inboxJobId(row, payload);
    if (jobId != null && context.mounted) {
      await context.push('/jobs/${Uri.encodeComponent(jobId)}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final inboxAsync = ref.watch(technicianInboxProvider);
    final online = ref.watch(connectivityProvider).value ?? true;

    final inboxState = inboxAsync.asData?.value;
    final rows = inboxState?.items ?? const <Map<String, dynamic>>[];
    final unreadCount = inboxState?.unread ?? 0;

    final items = rows.map((row) {
      final id = (row['id'] ?? '').toString();
      final payload = inboxPayload(row);
      final unread = row['readAt'] == null;
      return InboxItemData(
        id: id,
        icon: inboxTypeIcon(row['type']?.toString()),
        title: inboxTypeLabel(t, row['type']?.toString()),
        body: inboxBodyText(payload),
        timeLabel: inboxTimeLabel(t, row['createdAt']?.toString(), locale),
        unread: unread,
        onTap: () => _openItem(context, ref, row, payload),
        onMarkRead: unread ? () => _markRead(context, ref, id) : null,
      );
    }).toList(growable: false);

    return InboxView(
      title: t(TechnicianKeys.technicianInboxTitle),
      subtitle: unreadCount > 0
          ? t(TechnicianKeys.technicianInboxUnread, {'count': unreadCount})
          : null,
      backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onBack: () => Navigator.of(context).maybePop(),
      loading: inboxAsync.isLoading && !inboxAsync.hasValue,
      hasError: inboxAsync.hasError,
      errorTitle: t(TechnicianKeys.error),
      errorBody: t(TechnicianKeys.genericError),
      retryLabel: t(TechnicianKeys.retryAction),
      onRetry: () => ref.invalidate(technicianInboxProvider),
      emptyTitle: t(TechnicianKeys.technicianInboxEmpty),
      backLabel: t(TechnicianKeys.commonBack),
      markReadLabel: t(TechnicianKeys.technicianInboxMarkRead),
      offlineMessage: online ? null : t(TechnicianKeys.technicianInboxOffline),
      items: items,
      hasMore: inboxState?.hasMore ?? false,
      loadingMore: inboxState?.loadingMore ?? false,
      loadMoreLabel: t(TechnicianKeys.technicianInboxLoadMore),
      onLoadMore: online ? () => _loadMore(context, ref) : null,
      onRefresh: () async {
        try {
          await ref.read(technicianInboxProvider.notifier).refresh();
        } on Object {
          /* Async error is rendered by provider state. */
        }
      },
    );
  }
}
