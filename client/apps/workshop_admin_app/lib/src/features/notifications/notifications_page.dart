import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Parsed notification payload fields — never exposes raw JSON.
class ParsedNotificationPayload {
  const ParsedNotificationPayload({
    this.jobId,
    this.reference,
    this.reason,
  });

  final String? jobId;
  final String? reference;
  final String? reason;

  static ParsedNotificationPayload parse(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return const ParsedNotificationPayload();
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) {
        final jobId = (decoded['jobId'] as String?)?.trim();
        final ref = (decoded['reference'] as String?)?.trim();
        final reason = (decoded['reason'] as String?)?.trim();
        return ParsedNotificationPayload(
          jobId: (jobId != null && jobId.isNotEmpty) ? jobId : null,
          reference: (ref != null && ref.isNotEmpty) ? ref : null,
          reason: (reason != null && reason.isNotEmpty) ? reason : null,
        );
      }
    } on Object {
      // Malformed payload JSON is intentionally ignored so raw JSON never leaks.
    }
    return const ParsedNotificationPayload();
  }
}

/// Resolves a human-readable notification title from backend [type].
String notificationTitleFor(UiStrings t, String type) {
  final normalized = type.trim().toUpperCase();
  if (normalized.startsWith('JOB_VEHICLE_PHOTO_')) {
    return t(WorkshopAdminKeys.notifJobVehiclePhoto);
  }
  final key = switch (normalized) {
    'JOB_COMPLETED' => WorkshopAdminKeys.notifJobCompleted,
    'JOB_ACCEPTED' => WorkshopAdminKeys.notifJobAccepted,
    'JOB_DECLINED' => WorkshopAdminKeys.notifJobDeclined,
    'JOB_ASSIGNED' => WorkshopAdminKeys.notifJobAssigned,
    'JOB_REASSIGNED' => WorkshopAdminKeys.notifJobReassigned,
    'JOB_RESCHEDULED' => WorkshopAdminKeys.notifJobRescheduled,
    'JOB_CANCELLED' => WorkshopAdminKeys.notifJobCancelled,
    'JOB_APPROVED' => WorkshopAdminKeys.notifJobApproved,
    'JOB_REJECTED' => WorkshopAdminKeys.notifJobRejected,
    'JOB_PUBLISHED' => WorkshopAdminKeys.notifJobPublished,
    'JOB_UNPUBLISHED' => WorkshopAdminKeys.notifJobUnpublished,
    'JOB_REOPENED' => WorkshopAdminKeys.notifJobReopened,
    'JOB_CLOSED' => WorkshopAdminKeys.notifJobClosed,
    'JOB_SIGNED' => WorkshopAdminKeys.notifJobSigned,
    'JOB_RESULT_PROJECTED' => WorkshopAdminKeys.notifJobResultProjected,
    'JOB_UPDATED' => WorkshopAdminKeys.notifJobUpdated,
    'JOB_EVIDENCE_DELETED' => WorkshopAdminKeys.notifJobEvidenceDeleted,
    _ => null,
  };
  return key != null ? t(key) : humanizeReferenceCode(type);
}

/// Single Notification Center surface inside [WorkshopAdminShell] at
/// `/workshop/notifications`.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  bool _unreadOnly = false;
  final Set<String> _marking = <String>{};

  Future<void> _refresh() async {
    ref.invalidate(notificationsProvider(false));
    ref.invalidate(notificationsProvider(true));
  }

  Future<void> _markRead(
    WorkshopNotification item, {
    bool showFeedback = true,
  }) async {
    if (item.isRead || _marking.contains(item.id)) return;
    final t = UiStrings.of(context);
    setState(() => _marking.add(item.id));
    try {
      await ref.read(adminApiProvider).readNotification(item.id);
      ref.invalidate(notificationsProvider(false));
      ref.invalidate(notificationsProvider(true));
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(t(WorkshopAdminKeys.jobsNotificationsMarkedRead)),
              behavior: SnackBarBehavior.floating,
              backgroundColor: WsPalette.ink,
            ),
          );
      }
    } on Object {
      if (mounted && showFeedback) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(t(WorkshopAdminKeys.commonActionFailed)),
              behavior: SnackBarBehavior.floating,
              backgroundColor: WsPalette.ink,
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _marking.remove(item.id));
      }
    }
  }

  Future<void> _onTapItem(
    WorkshopNotification item,
    ParsedNotificationPayload payload,
  ) async {
    if (!item.isRead) {
      await _markRead(item, showFeedback: false);
    }
    if (!mounted) return;
    final jobId = payload.jobId;
    if (jobId != null) {
      GoRouter.maybeOf(context)?.go('/workshop/jobs/$jobId');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final notificationsAsync = ref.watch(notificationsProvider(_unreadOnly));

    return Material(
      type: MaterialType.transparency,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          key: const Key('notifications-screen'),
          slivers: [
            SliverPadding(
              padding: context.gutter.add(
                const EdgeInsetsDirectional.symmetric(vertical: 24),
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(
                              t(WorkshopAdminKeys.jobsNotificationsTitle),
                              style: type
                                  .pageFor(width)
                                  .copyWith(color: WsPalette.ink),
                            ),
                          ),
                        ),
                        WsIconButton(
                          key: const Key('notifications-refresh'),
                          icon: Icons.refresh_rounded,
                          semanticLabel: t(WorkshopAdminKeys.refresh),
                          onPressed: _refresh,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: WsSegmented<bool>(
                        key: const Key('notifications-filter'),
                        value: _unreadOnly,
                        options: [
                          WsSegmentOption(
                            value: false,
                            label: t(WorkshopAdminKeys.filterAll),
                          ),
                          WsSegmentOption(
                            value: true,
                            label: t(
                              WorkshopAdminKeys.jobsNotificationsUnreadOnly,
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _unreadOnly = v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    notificationsAsync.when(
                      loading: () => const Column(
                        key: Key('notifications-loading'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          WsSkeleton(lines: 3),
                          SizedBox(height: 12),
                          WsSkeleton(lines: 3),
                        ],
                      ),
                      error: (_, _) => WsError(
                        key: const Key('notifications-error'),
                        message: t(WorkshopAdminKeys.commonLoadFailed),
                        retryLabel: t(WorkshopAdminKeys.retryAction),
                        onRetry: () =>
                            ref.invalidate(notificationsProvider(_unreadOnly)),
                      ),
                      data: (items) {
                        if (items.isEmpty) {
                          return WsEmpty(
                            key: Key(
                              _unreadOnly
                                  ? 'notifications-empty-unread'
                                  : 'notifications-empty',
                            ),
                            icon: Icons.notifications_none_rounded,
                            title: _unreadOnly
                                ? t(WorkshopAdminKeys.notificationsEmptyUnread)
                                : t(WorkshopAdminKeys.jobsNotificationsEmpty),
                          );
                        }
                        return WsSurface(
                          key: const Key('notifications-list'),
                          padding: EdgeInsets.zero,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < items.length; i++)
                                _NotificationTile(
                                  item: items[i],
                                  showDivider: i > 0,
                                  marking: _marking.contains(items[i].id),
                                  onTap: (payload) =>
                                      _onTapItem(items[i], payload),
                                  onMarkRead: () => _markRead(items[i]),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.showDivider,
    required this.marking,
    required this.onTap,
    required this.onMarkRead,
  });

  final WorkshopNotification item;
  final bool showDivider;
  final bool marking;
  final ValueChanged<ParsedNotificationPayload> onTap;
  final VoidCallback onMarkRead;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final unread = !item.isRead;
    final payload = ParsedNotificationPayload.parse(item.payloadJson);
    final title = notificationTitleFor(t, item.type);
    final relTime = item.createdAt == null
        ? ''
        : wsRelativeTime(
            WorkshopClock.wallTime(item.createdAt),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );

    final detailParts = <String>[
      if (payload.reference != null) wsLtr(payload.reference!),
      if (payload.reason != null) payload.reason!,
      if (relTime.isNotEmpty) relTime,
    ];

    return Container(
      decoration: BoxDecoration(
        color: unread ? WsPalette.accentSoft.withValues(alpha: 0.28) : null,
        border: showDivider
            ? const Border(top: BorderSide(color: WsPalette.border))
            : null,
      ),
      child: InkWell(
        key: Key('notification-${item.id}'),
        onTap: () => onTap(payload),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 14, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: unread ? WsPalette.accent : Colors.transparent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: type.cardTitle.copyWith(
                        color: WsPalette.ink,
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    if (detailParts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        detailParts.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ],
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 8),
                WsButton(
                  key: Key('notification-mark-read-${item.id}'),
                  label: t(WorkshopAdminKeys.jobsNotificationsMarkRead),
                  variant: WsButtonVariant.tonal,
                  loading: marking,
                  onPressed: marking ? null : onMarkRead,
                ),
              ] else if (payload.jobId != null) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: WsPalette.muted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
