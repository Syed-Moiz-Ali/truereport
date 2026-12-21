import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/tenant_switcher.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/tenant_switch.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// ORG-scope landing (M1-06): the session has an organisation but no active
/// branch, so branch screens would 403 (M1 spec §G.2).
///
/// REC-04 (INT-01): the chooser lists the server branch directory
/// (`GET /api/v1/org/branches` via [transferBranchesProvider]) instead of the
/// session memberships. The server scopes the list by role: ORG_OWNER /
/// ORG_ADMIN see every active branch, AREA_MANAGER only the assigned subset.
/// Memberships are only a fallback when the directory cannot be loaded
/// (offline / API failure), shown under a retry banner, so the chooser is
/// never blank. Choosing a branch keeps the M1-06 protocol:
/// [TenantSwitch.switchWorkshop] calls the select-workshop endpoint and the
/// persisted session becomes the single source of truth for the tenant key.
class BranchSelectionPage extends ConsumerWidget {
  const BranchSelectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final session = ref.watch(authControllerProvider).value;
    final directory = ref.watch(transferBranchesProvider);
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
                directory.when(
                  loading: () => const WsSkeleton(
                    key: Key('branch-selection-loading'),
                    lines: 3,
                  ),
                  data: (branches) => branches.isEmpty
                      ? _empty(ref, t)
                      : _list(context, ref, t, session, branches),
                  error: (_, _) => _failure(context, ref, t, session),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Offline / API failure: keep the memberships the session already carries
  /// (never blank), above a retry banner that re-runs the directory call.
  Widget _failure(
    BuildContext context,
    WidgetRef ref,
    UiStrings t,
    Session? session,
  ) {
    final fallback =
        branchesForOrganisation(session, session?.activeOrganisationId)
            .map(
              (membership) => TransferBranch(
                id: membership.workshopId,
                name: membership.workshopName,
              ),
            )
            .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WsError(
          key: const Key('branch-selection-error'),
          message: t(WorkshopAdminKeys.genericError),
          retryLabel: t(WorkshopAdminKeys.retry),
          onRetry: () => ref.invalidate(transferBranchesProvider),
        ),
        const SizedBox(height: 12),
        if (fallback.isEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: WsButton(
              label: t(WorkshopAdminKeys.signOut),
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
              variant: WsButtonVariant.tonal,
            ),
          )
        else
          _list(context, ref, t, session, fallback),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    UiStrings t,
    Session? session,
    List<TransferBranch> branches,
  ) {
    return WsSurface(
      key: const Key('branch-selection-list'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < branches.length; i++)
            _tile(
              context,
              ref,
              t,
              session,
              branches[i],
              showDivider: i < branches.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    WidgetRef ref,
    UiStrings t,
    Session? session,
    TransferBranch branch, {
    required bool showDivider,
  }) {
    final roleLabel = _roleLabel(t, session, branch.id);
    return WsRowTile(
      key: Key('branch-option-${branch.id}'),
      title: Text(branch.name),
      subtitle: roleLabel == null ? null : Text(roleLabel),
      leadingIcon: Icons.storefront_outlined,
      trailing: const Icon(Icons.chevron_right, color: WsPalette.muted),
      showDivider: showDivider,
      onTap: () => _select(context, ref, branch.id),
    );
  }

  Widget _empty(WidgetRef ref, UiStrings t) {
    return WsEmpty(
      key: const Key('branch-selection-empty'),
      title: t(WorkshopAdminKeys.error),
      body: t(WorkshopAdminKeys.signInSubtitle),
      icon: Icons.storefront_outlined,
      action: WsButton(
        label: t(WorkshopAdminKeys.signOut),
        onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
        variant: WsButtonVariant.tonal,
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

/// The role shown under a directory branch: its own membership when the
/// session has one, otherwise the active organisation role that grants the
/// access (a server branch may have no membership at all - INT-01).
String? _roleLabel(UiStrings t, Session? session, String workshopId) {
  if (session == null) {
    return null;
  }
  for (final membership in session.memberships) {
    if (membership.workshopId == workshopId) {
      return workshopRoleLabel(t, membership.role);
    }
  }
  final activeOrganisation = session.activeOrganisationId;
  for (final organisation in session.organisations) {
    if (activeOrganisation == null || organisation.id == activeOrganisation) {
      return workshopRoleLabel(t, organisation.role);
    }
  }
  return null;
}
