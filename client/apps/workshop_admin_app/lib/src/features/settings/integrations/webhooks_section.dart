import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// M5-03 webhooks scaffold: the M5-04 outbound webhook endpoints
/// (`/org/webhooks` CRUD + test ping, delivery log) do not exist on this
/// branch base yet, so the section is honest about it instead of inventing
/// a local contract. When M5-04 lands, this widget is replaced by the
/// subscription list/create/edit/delete + delivery log.
class WebhooksSection extends StatelessWidget {
  const WebhooksSection({super.key});

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsEmpty(
      key: const Key('integrations-webhooks-empty'),
      title: t(CommonKeys.emptyTitle),
      body: t(WorkshopAdminKeys.notAvailable),
      icon: Icons.webhook_outlined,
    );
  }
}
