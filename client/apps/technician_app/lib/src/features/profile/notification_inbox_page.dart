import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/inbox_format.dart';
import 'package:technician_app/src/features/profile/inbox_header.dart';
import 'package:technician_app/src/features/profile/inbox_row.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque notification inbox for `/inbox` (T7): served rows as typed
/// view models, tap-to-mark-read, mark-all-read (confirmed above
/// three unread), pull-to-refresh, and scroll load-more with a
/// skeleton footer / error retry row.
class NotificationInboxPage extends ConsumerStatefulWidget {
  const NotificationInboxPage({super.key});

  @override
  ConsumerState<NotificationInboxPage> createState() =>
      _NotificationInboxPageState();
}

class _NotificationInboxPageState extends ConsumerState<NotificationInboxPage> {
  final ScrollController _scrollController = ScrollController();
  bool _loadMoreFailed = false;
  bool _loadMoreRequested = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
      _loadMore();
    }
  }

  Future<void> _markRead(String id) async {
    final t = UiStrings.of(context);
    try {
      await ref.read(technicianInboxProvider.notifier).markRead(id);
    } on Object {
      if (mounted) {
        showAppSnackBar(context, message: t(TechnicianKeys.genericError));
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadMoreRequested) {
      return;
    }
    final current = ref.read(technicianInboxProvider).asData?.value;
    if (current == null || current.loadingMore || !current.hasMore) {
      return;
    }
    final online = ref.read(connectivityProvider).value ?? true;
    if (!online) {
      return;
    }
    _loadMoreRequested = true;
    try {
      await ref.read(technicianInboxProvider.notifier).loadMore();
      if (mounted) {
        setState(() => _loadMoreFailed = false);
      }
    } on Object {
      if (mounted) {
        setState(() => _loadMoreFailed = true);
      }
    } finally {
      _loadMoreRequested = false;
    }
  }

  Future<void> _markAllRead(int unreadCount) async {
    final t = UiStrings.of(context);
    if (unreadCount > 3) {
      final confirmed = await _showMarkAllConfirm();
      if (!confirmed || !mounted) {
        return;
      }
    }
    final controller = ref.read(technicianInboxProvider.notifier);
    try {
      // Load every page first so "all" really means all, then mark
      // each loaded unread row read (markRead keeps state exact).
      var current = ref.read(technicianInboxProvider).asData?.value;
      while (current != null && current.hasMore) {
        await controller.loadMore();
        current = ref.read(technicianInboxProvider).asData?.value;
      }
      if (current == null) {
        return;
      }
      for (final row in current.items) {
        if (row['readAt'] == null) {
          await controller.markRead((row['id'] ?? '').toString());
        }
      }
    } on Object {
      if (mounted) {
        showAppSnackBar(context, message: t(TechnicianKeys.genericError));
      }
    }
  }

  Future<bool> _showMarkAllConfirm() async {
    final t = UiStrings.of(context);
    final confirmed = await showTorqueModal<bool>(
      context: context,
      builder: (sheetContext) {
        final type = sheetContext.torque.type;
        return Padding(
          padding: const EdgeInsets.all(TorqueTokens.s20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t(TechnicianKeys.technicianInboxMarkRead),
                style: type.section,
              ),
              const SizedBox(height: TorqueTokens.s8),
              Text(
                t(TechnicianKeys.technicianMarkAllReadConfirm),
                style: type.body.copyWith(color: TorquePalette.muted),
              ),
              const SizedBox(height: TorqueTokens.s20),
              Row(
                children: [
                  Expanded(
                    child: TorqueButton(
                      key: const Key('inbox-mark-all-cancel'),
                      label: MaterialLocalizations.of(sheetContext)
                          .cancelButtonLabel,
                      variant: TorqueButtonVariant.ghost,
                      expand: true,
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                    ),
                  ),
                  const SizedBox(width: TorqueTokens.s12),
                  Expanded(
                    child: TorqueButton(
                      key: const Key('inbox-mark-all-confirm'),
                      label: t(TechnicianKeys.technicianInboxMarkRead),
                      expand: true,
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final inboxAsync = ref.watch(technicianInboxProvider);
    final online = ref.watch(connectivityProvider).value ?? true;

    final inboxState = inboxAsync.asData?.value;
    final unreadCount = inboxState?.unread ?? 0;
    final items = <InboxItemViewModel>[
      if (inboxState != null)
        for (final row in inboxState.items) inboxViewModelOf(row, t, locale),
    ];
    final loading = inboxAsync.isLoading && !inboxAsync.hasValue;
    final hasError = inboxAsync.hasError && !inboxAsync.hasValue;

    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    final Widget body;
    if (loading) {
      body = ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          hPad,
          TorqueTokens.s16,
          hPad,
          TorqueTokens.s24,
        ),
        children: const [
          TorqueSkeleton(height: 80),
          SizedBox(height: TorqueTokens.s8),
          TorqueSkeleton(height: 80),
          SizedBox(height: TorqueTokens.s8),
          TorqueSkeleton(height: 80),
        ],
      );
    } else if (hasError) {
      body = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TorqueError(
            message: t(TechnicianKeys.genericError),
            retryLabel: t(TechnicianKeys.retryAction),
            onRetry: () => ref.invalidate(technicianInboxProvider),
          ),
        ),
      );
    } else if (items.isEmpty) {
      body = Center(
        child: TorqueEmpty(
          title: t(TechnicianKeys.technicianInboxEmpty),
          icon: Icons.notifications_none_outlined,
          action: TorqueButton(
            key: const Key('inbox-empty-back'),
            label: t(TechnicianKeys.commonBack),
            variant: TorqueButtonVariant.tonal,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    } else {
      body = RefreshIndicator(
        color: TorquePalette.accent,
        onRefresh: () async {
          try {
            await ref.read(technicianInboxProvider.notifier).refresh();
          } on Object {
            /* Async error is rendered by provider state. */
          }
        },
        child: ListView.builder(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            TorqueTokens.s16,
            hPad,
            TorqueTokens.s24,
          ),
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            if (index == items.length) {
              return _footer(context, inboxState);
            }
            final item = items[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == items.length - 1 ? 0 : TorqueTokens.s8,
              ),
              child: TorqueSurface(
                padding: EdgeInsets.zero,
                child: InboxRow(
                  item: item,
                  onTap: () {
                    if (item.unread && item.id.isNotEmpty) {
                      _markRead(item.id);
                    }
                  },
                ),
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: Column(
        children: [
          InboxHeader(
            title: t(TechnicianKeys.jobsNotificationsTab),
            backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onBack: () => Navigator.of(context).maybePop(),
            markAllLabel: t(TechnicianKeys.technicianInboxMarkRead),
            markAllEnabled: unreadCount > 0,
            onMarkAll: () => _markAllRead(unreadCount),
          ),
          if (!online)
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                TorqueTokens.s12,
                hPad,
                0,
              ),
              child: TorqueBanner(
                key: const Key('inbox-offline-note'),
                message: t(TechnicianKeys.technicianInboxOffline),
                tone: TorqueBannerTone.signal,
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, NotificationInboxState? state) {
    final t = UiStrings.of(context);
    if (state == null) {
      return const SizedBox.shrink();
    }
    if (state.loadingMore) {
      return const Padding(
        key: Key('inbox-loading-more'),
        padding: EdgeInsets.only(top: TorqueTokens.s8),
        child: TorqueSkeleton(height: 80),
      );
    }
    if (_loadMoreFailed && state.hasMore) {
      return Padding(
        key: const Key('inbox-load-more-error'),
        padding: const EdgeInsets.only(top: TorqueTokens.s8),
        child: TorqueSurface(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () {
              setState(() => _loadMoreFailed = false);
              _loadMore();
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: TorqueTokens.s16,
                vertical: TorqueTokens.s8,
              ),
              alignment: Alignment.center,
              child: Text(
                '${t(TechnicianKeys.technicianInboxLoadMore)} · '
                '${t(TechnicianKeys.retryAction)}',
                style: context.torque.type.body.copyWith(
                  color: TorquePalette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (!state.hasMore) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: TorqueTokens.s8),
      child: TorqueButton(
        key: const Key('inbox-load-more'),
        label: t(TechnicianKeys.technicianInboxLoadMore),
        variant: TorqueButtonVariant.tonal,
        expand: true,
        onPressed: _loadMore,
      ),
    );
  }
}
