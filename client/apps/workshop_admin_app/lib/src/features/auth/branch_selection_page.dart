import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/home/tenant_switcher.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/tenant_switch.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// ORG-scope landing (M1-06): the session has an organisation but no active
/// branch, so branch screens would 403 (M1 spec §G.2). Lists exactly the
/// branches the API served for the active organisation.
class BranchSelectionPage extends ConsumerWidget {
  const BranchSelectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final session = ref.watch(authControllerProvider).value;
    final branches = branchesForOrganisation(
      session,
      session?.activeOrganisationId,
    );
    final organisationName = activeOrganisationName(session);

    return Scaffold(
      backgroundColor: WsPalette.page,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsetsDirectional.all(24),
              children: [
                Text(
                  organisationName.isEmpty
                      ? t(WorkshopAdminKeys.workshopAdminTitle)
                      : organisationName,
                  style: type.page.copyWith(color: WsPalette.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  t(WorkshopAdminKeys.wsBranch),
                  style: type.body.copyWith(color: WsPalette.muted),
                ),
                const SizedBox(height: 16),
                // Org selector only: the branch list below is the choice.
                const TenantSwitcher(showBranch: false),
                const SizedBox(height: 16),
                if (branches.isEmpty)
                  WsEmpty(
                    key: const Key('branch-selection-empty'),
                    title: t(WorkshopAdminKeys.error),
                    body: t(WorkshopAdminKeys.signInSubtitle),
                    icon: Icons.storefront_outlined,
                    action: WsButton(
                      label: t(WorkshopAdminKeys.signOut),
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).signOut(),
                      variant: WsButtonVariant.tonal,
                    ),
                  )
                else
                  WsSurface(
                    key: const Key('branch-selection-list'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final branch in branches)
                          WsRowTile(
                            key: Key('branch-option-${branch.workshopId}'),
                            title: Text(branch.workshopName),
                            subtitle: Text(workshopRoleLabel(t, branch.role)),
                            leadingIcon: Icons.storefront_outlined,
                            trailing: const Icon(
                              Icons.chevron_right,
                              color: WsPalette.muted,
                            ),
                            showDivider: branch != branches.last,
                            onTap: () =>
                                _select(context, ref, branch.workshopId),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    String workshopId,
  ) async {
    try {
      await ref.read(tenantSwitchProvider).switchWorkshop(workshopId);
    } on Object {
      if (!context.mounted) {
        return;
      }
      final t = UiStrings.of(context);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.genericError))),
      );
    }
  }
}
