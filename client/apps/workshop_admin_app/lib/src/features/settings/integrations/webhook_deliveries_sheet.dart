import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Delivery log of one subscription (M5-04 §F): newest first, with the
/// retry state each attempt left behind. Read-only - the server retries on
/// its own schedule; a manual test ping lives on the subscription row.
Future<void> showWebhookDeliveriesSheet(
  BuildContext context,
  OrgWebhook webhook,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _WebhookDeliveriesSheet(webhook: webhook),
  );
}

class _WebhookDeliveriesSheet extends ConsumerWidget {
  const _WebhookDeliveriesSheet({required this.webhook});

  final OrgWebhook webhook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final deliveries = ref.watch(webhookDeliveriesProvider(webhook.id));

    return WsSheet(
      title: t(WorkshopAdminKeys.deliveryHistory),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsLtrText(webhook.url),
          const SizedBox(height: 12),
          deliveries.when(
            loading: () => const WsSkeleton(lines: 3),
            error: (_, _) => WsError(
              key: const Key('webhook-deliveries-error'),
              message: t(WorkshopAdminKeys.commonLoadFailed),
              retryLabel: t(WorkshopAdminKeys.retry),
              onRetry: () =>
                  ref.invalidate(webhookDeliveriesProvider(webhook.id)),
            ),
            data: (page) => page.items.isEmpty
                ? WsEmpty(
                    key: const Key('webhook-deliveries-empty'),
                    title: t(CommonKeys.emptyTitle),
                    icon: Icons.history,
                  )
                : Column(
                    key: const Key('webhook-deliveries-list'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < page.items.length; i++)
                        _DeliveryRow(
                          delivery: page.items[i],
                          showDivider: i < page.items.length - 1,
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Text(
            t(WorkshopAdminKeys.deliveryAttempts),
            style: type.micro.copyWith(color: WsPalette.muted),
          ),
        ],
      ),
      actions: WsButton(
        key: const Key('webhook-deliveries-close'),
        label: t(CommonKeys.buttonClose),
        variant: WsButtonVariant.tonal,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  const _DeliveryRow({required this.delivery, required this.showDivider});

  final WebhookDelivery delivery;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final (statusLabel, tone) = _status(t, delivery.status);
    final meta = <String>[
      '${t(WorkshopAdminKeys.deliveryAttempts)}: ${delivery.attempts}',
      if (delivery.responseStatus != null) 'HTTP ${delivery.responseStatus}',
    ];
    return WsRowTile(
      key: Key('webhook-delivery-row-${delivery.id}'),
      showDivider: showDivider,
      leadingIcon: delivery.isSent
          ? Icons.check_circle_outline
          : delivery.isPending
          ? Icons.schedule
          : Icons.error_outline,
      title: Row(
        children: [
          Flexible(child: WsLtrText(delivery.eventType)),
          const SizedBox(width: 8),
          WsPill(label: statusLabel, tone: tone, showDot: false),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 4),
          Text(
            meta.join(' · '),
            style: type.micro.copyWith(color: WsPalette.muted),
          ),
          if (delivery.nextRetryAt != null) ...[
            const SizedBox(height: 2),
            Text(
              '${t(WorkshopAdminKeys.deliveryNextAttempt)}: '
              '${wsYmmmDate(context, delivery.nextRetryAt)}',
              style: type.micro.copyWith(color: WsPalette.muted),
            ),
          ],
          if (delivery.lastError != null && delivery.lastError!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '${t(WorkshopAdminKeys.deliveryError)}: ${delivery.lastError}',
              style: type.micro.copyWith(color: wsToneColors(WsTone.danger).fg),
            ),
          ],
        ],
      ),
    );
  }
}

(String, WsTone) _status(UiStrings t, String code) {
  return switch (code) {
    'SENT' => (t(WorkshopAdminKeys.deliveryStatusSent), WsTone.success),
    'FAILED' => (t(WorkshopAdminKeys.deliveryStatusFailed), WsTone.danger),
    'DEAD' => (t(WorkshopAdminKeys.deliveryStatusDeadLetter), WsTone.danger),
    'PENDING' => (t(WorkshopAdminKeys.deliveryStatusQueued), WsTone.warning),
    _ => (code, WsTone.neutral),
  };
}
