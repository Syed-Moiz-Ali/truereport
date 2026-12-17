import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// M3-06 Settings entry to the customer billing console. Visible only for
/// ORG_OWNER/ORG_ADMIN (M2-02 BILLING_VIEW mirror); everyone else gets no
/// widget at all - not a disabled row.
class SettingsBillingCard extends ConsumerWidget {
  const SettingsBillingCard({super.key});

  static const String location = '/workshop/settings/billing';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).value;
    if (!canViewBilling(session)) {
      return const SizedBox.shrink();
    }
    final t = UiStrings.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('settings-billing-card'),
        padding: EdgeInsets.zero,
        child: WsRowTile(
          key: const Key('settings-billing-entry'),
          leadingIcon: Icons.receipt_long_outlined,
          title: Text(t(WorkshopAdminKeys.wsCapacity)),
          trailing: const Icon(Icons.chevron_right, color: WsPalette.muted),
          onTap: () => GoRouter.maybeOf(context)?.go(location),
        ),
      ),
    );
  }
}
