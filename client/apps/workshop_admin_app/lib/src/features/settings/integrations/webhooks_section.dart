import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/create_webhook_sheet.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/secret_once_sheet.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/webhook_deliveries_sheet.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// M5-04 outbound webhook management (M5-enterprise §F/§I/§J): subscription
/// list with event chips and status, create with a secret-once sheet, test
/// ping, delivery log and deactivation. Only ORG_OWNER/ORG_ADMIN reach it -
/// the entry is gated and the server enforces WEBHOOKS_MANAGE.
class WebhooksSection extends ConsumerWidget {
  const WebhooksSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showCreateWebhookSheet(context);
    if (created == null) return;
    ref.invalidate(webhooksProvider);
    if (!context.mounted) return;
    await showSecretOnceSheet(
      context,
      keyPrefix: 'webhook-secret',
      name: created.webhook.url,
      secret: created.secret,
      valueLabel: WorkshopAdminKeys.jobsPublicToken,
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    OrgWebhook webhook,
  ) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final confirmed = await _confirmDelete(context, webhook);
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(adminApiProvider).deleteWebhook(webhook.id);
      ref.invalidate(webhooksProvider);
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.linkRevoked))),
      );
    } on Object {
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.actionFailed))),
      );
    }
  }

  Future<void> _test(
    BuildContext context,
    WidgetRef ref,
    OrgWebhook webhook,
  ) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final result = await ref.read(adminApiProvider).testWebhook(webhook.id);
      ref.invalidate(webhookDeliveriesProvider(webhook.id));
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            result.delivered
                ? t(WorkshopAdminKeys.deliverySent)
                : t(WorkshopAdminKeys.deliveryStatusFailed),
          ),
        ),
      );
    } on Object {
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.actionFailed))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final webhooks = ref.watch(webhooksProvider);
    final listIsEmpty = webhooks.hasValue && webhooks.value!.isEmpty;
    final create = WsButton(
      key: const Key('integrations-webhooks-create'),
      label: t(WorkshopAdminKeys.create),
      icon: Icons.add,
      onPressed: () => _create(context, ref),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final header = WsSectionHeader(
              title: t(WorkshopAdminKeys.delivery),
            );
            if (listIsEmpty) return header;
            if (constraints.maxWidth < 420) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [header, const SizedBox(height: 10), create],
              );
            }
            return Row(
              children: [
                Expanded(child: header),
                const SizedBox(width: 12),
                create,
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        webhooks.when(
          loading: () => const WsSkeleton(lines: 4),
          error: (_, _) => WsError(
            key: const Key('integrations-webhooks-error'),
            message: t(WorkshopAdminKeys.commonLoadFailed),
            retryLabel: t(WorkshopAdminKeys.retry),
            onRetry: () => ref.invalidate(webhooksProvider),
          ),
          data: (items) => items.isEmpty
              ? WsEmpty(
                  key: const Key('integrations-webhooks-empty'),
                  title: t(CommonKeys.emptyTitle),
                  icon: Icons.webhook_outlined,
                  action: create,
                )
              : WsSurface(
                  key: const Key('integrations-webhooks-card'),
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < items.length; i++)
                        _WebhookRow(
                          webhook: items[i],
                          showDivider: i < items.length - 1,
                          onTest: () => _test(context, ref, items[i]),
                          onHistory: () =>
                              showWebhookDeliveriesSheet(context, items[i]),
                          onDelete: items[i].active
                              ? () => _delete(context, ref, items[i])
                              : null,
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _WebhookRow extends StatelessWidget {
  const _WebhookRow({
    required this.webhook,
    required this.showDivider,
    required this.onTest,
    required this.onHistory,
    required this.onDelete,
  });

  final OrgWebhook webhook;
  final bool showDivider;
  final VoidCallback onTest;
  final VoidCallback onHistory;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return WsRowTile(
      key: Key('webhook-row-${webhook.id}'),
      showDivider: showDivider,
      leadingIcon: Icons.webhook_outlined,
      title: Row(
        children: [
          Expanded(child: WsLtrText(webhook.url)),
          const SizedBox(width: 8),
          WsPill(
            label: t(
              webhook.active
                  ? CommonKeys.statusActive
                  : CommonKeys.statusInactive,
            ),
            tone: webhook.active ? WsTone.success : WsTone.neutral,
            showDot: false,
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final event in webhook.events)
                WsPill(label: event, showDot: false),
            ],
          ),
          if (webhook.createdAt != null) ...[
            const SizedBox(height: 6),
            Text(
              wsRelativeTime(
                webhook.createdAt,
                minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                hours: t(WorkshopAdminKeys.dashAgoHours),
                days: t(WorkshopAdminKeys.dashAgoDays),
              ),
              style: type.micro.copyWith(color: WsPalette.muted),
            ),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WsIconButton(
            key: Key('webhook-history-${webhook.id}'),
            icon: Icons.history,
            semanticLabel: t(WorkshopAdminKeys.deliveryHistory),
            onPressed: onHistory,
          ),
          if (webhook.active)
            WsIconButton(
              key: Key('webhook-test-${webhook.id}'),
              icon: Icons.send_outlined,
              semanticLabel: t(WorkshopAdminKeys.deliverySent),
              onPressed: onTest,
            ),
          if (onDelete != null)
            WsIconButton(
              key: Key('webhook-delete-${webhook.id}'),
              icon: Icons.delete_outline,
              semanticLabel: t(WorkshopAdminKeys.delete),
              onPressed: onDelete,
            ),
        ],
      ),
    );
  }
}

/// Delete confirmation: the endpoint identity plus the two actions.
Future<bool?> _confirmDelete(BuildContext context, OrgWebhook webhook) {
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final t = UiStrings.of(sheetContext);
      return WsSheet(
        title: t(WorkshopAdminKeys.delete),
        body: WsRowTile(
          leadingIcon: Icons.webhook_outlined,
          title: WsLtrText(webhook.url),
          subtitle: Text(webhook.events.join(', ')),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(CommonKeys.buttonCancel),
                variant: WsButtonVariant.tonal,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('webhook-delete-confirm'),
                label: t(WorkshopAdminKeys.delete),
                variant: WsButtonVariant.danger,
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
            ),
          ],
        ),
      );
    },
  );
}
