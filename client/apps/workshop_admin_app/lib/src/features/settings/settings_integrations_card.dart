import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/settings_sections.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// M5-03 Settings entry to the Integrations screen (API keys + webhooks).
///
/// Visible only for ORG_OWNER/ORG_ADMIN - the same roles as API_KEYS_MANAGE
/// (§J); area managers keep their read-only organisation section and branch
/// roles never see it, so the row can never open a screen the server refuses.
class SettingsIntegrationsCard extends ConsumerWidget {
  const SettingsIntegrationsCard({super.key});

  static const String location = '/workshop/settings/integrations';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).value;
    if (!canEditOrgSettings(session)) {
      return const SizedBox.shrink();
    }
    final t = UiStrings.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('settings-integrations-card'),
        padding: EdgeInsets.zero,
        child: WsRowTile(
          key: const Key('settings-integrations-entry'),
          leadingIcon: Icons.vpn_key_outlined,
          title: Text(t(WorkshopAdminKeys.staffCredentials)),
          trailing: const Icon(Icons.chevron_right, color: WsPalette.muted),
          onTap: () => GoRouter.maybeOf(context)?.go(location),
        ),
      ),
    );
  }
}
