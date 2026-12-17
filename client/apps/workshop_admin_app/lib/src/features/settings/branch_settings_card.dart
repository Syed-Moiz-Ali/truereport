import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// Read-only branch identity for roles that cannot write branch settings.
///
/// The server authorises branch settings (`/api/v1/workshop/settings`,
/// delivery readiness) for WORKSHOP_ADMIN only, so organisation roles and
/// area managers see which branch is active and nothing they could not save.
class BranchSettingsCard extends ConsumerWidget {
  const BranchSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final session = ref.watch(authControllerProvider).value;
    final branchName = activeWorkshopName(session);
    if (branchName.isEmpty) {
      return const SizedBox.shrink();
    }
    final role = activeMembership(session)?.role ?? session?.role;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 12),
      child: WsSurface(
        key: const Key('settings-branch-card'),
        padding: EdgeInsets.zero,
        child: WsRowTile(
          key: const Key('settings-branch-identity'),
          leadingIcon: Icons.storefront_outlined,
          title: Text(branchName),
          subtitle: role == null ? null : Text(workshopRoleLabel(t, role)),
        ),
      ),
    );
  }
}
