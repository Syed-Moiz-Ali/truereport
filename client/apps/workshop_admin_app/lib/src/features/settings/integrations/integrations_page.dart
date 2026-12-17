import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/api_keys_section.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/webhooks_section.dart';
import 'package:workshop_admin_app/src/features/settings/settings_sections.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

enum _IntegrationsTab { apiKeys, webhooks }

/// M5-03 Integrations: organisation API keys (M5-02 contract) and the
/// webhooks slot M5-04 fills. Organisation-scope screen - reachable from the
/// Organisation section of Settings for ORG_OWNER/ORG_ADMIN only (§J
/// API_KEYS_MANAGE); any other role that lands on the route gets a locked
/// state, never a write control the server would refuse.
class IntegrationsPage extends ConsumerStatefulWidget {
  const IntegrationsPage({this.onBack, super.key});

  /// Router-provided back navigation; null hides the affordance (direct
  /// widget tests).
  final VoidCallback? onBack;

  @override
  ConsumerState<IntegrationsPage> createState() => _IntegrationsPageState();
}

class _IntegrationsPageState extends ConsumerState<IntegrationsPage> {
  _IntegrationsTab _tab = _IntegrationsTab.apiKeys;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final session = ref.watch(authControllerProvider).value;
    final organisationName = activeOrganisationName(session);
    final allowed = canEditOrgSettings(session);

    return Material(
      type: MaterialType.transparency,
      child: CustomScrollView(
        key: const Key('integrations-screen'),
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
                    children: [
                      if (widget.onBack != null) ...[
                        WsIconButton(
                          key: const Key('integrations-back'),
                          icon: Icons.arrow_back,
                          semanticLabel: t(CommonKeys.buttonBack),
                          onPressed: widget.onBack,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                t(WorkshopAdminKeys.staffCredentials),
                                style: type
                                    .pageFor(width)
                                    .copyWith(color: WsPalette.ink),
                              ),
                            ),
                            if (organisationName.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                organisationName,
                                style: type.body.copyWith(
                                  color: WsPalette.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (!allowed)
                    WsEmpty(
                      key: const Key('integrations-locked'),
                      title: t(CommonKeys.statusBlocked),
                      body: t(WorkshopAdminKeys.notAvailable),
                      icon: Icons.lock_outline,
                    )
                  else ...[
                    WsSegmented<_IntegrationsTab>(
                      key: const Key('integrations-tabs'),
                      value: _tab,
                      onChanged: (value) => setState(() => _tab = value),
                      options: [
                        WsSegmentOption(
                          value: _IntegrationsTab.apiKeys,
                          label: t(WorkshopAdminKeys.jobsPublicToken),
                        ),
                        WsSegmentOption(
                          value: _IntegrationsTab.webhooks,
                          label: t(WorkshopAdminKeys.delivery),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    switch (_tab) {
                      _IntegrationsTab.apiKeys => const ApiKeysSection(),
                      _IntegrationsTab.webhooks => const WebhooksSection(),
                    },
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
