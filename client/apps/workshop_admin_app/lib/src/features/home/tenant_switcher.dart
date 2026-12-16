import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/tenant_switch.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Management navigation switcher (M1-06).
///
/// Org selector when the session knows more than one organisation, branch
/// selector when the active org has more than one branch. Renders nothing
/// for workshop admins/technicians (assignment is management-controlled) and
/// lists exactly the branches the API served (area managers see only their
/// assigned ones).
class TenantSwitcher extends ConsumerWidget {
  const TenantSwitcher({
    this.showOrganisation = true,
    this.showBranch = true,
    super.key,
  });

  final bool showOrganisation;
  final bool showBranch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).value;
    if (!canSwitchTenant(session)) {
      return const SizedBox.shrink();
    }
    final organisations = switchableOrganisations(session);
    final branches = branchesForOrganisation(
      session,
      session?.activeOrganisationId,
    );
    final activeOrgName = activeOrganisationName(session);
    final activeBranchName = activeWorkshopName(session);

    final pills = <Widget>[
      if (showOrganisation && organisations.length > 1)
        _ScopeMenu(
          key: const Key('tenant-org-switcher'),
          entryKeyPrefix: 'tenant-org',
          icon: Icons.apartment,
          label: activeOrgName.isEmpty
              ? organisations.first.name
              : activeOrgName,
          entries: <_ScopeEntry>[
            for (final organisation in organisations)
              _ScopeEntry(id: organisation.id, label: organisation.name),
          ],
          onSelected: (id) => _switchOrganisation(context, ref, id),
        ),
      if (showBranch && branches.length > 1)
        _ScopeMenu(
          key: const Key('tenant-branch-switcher'),
          entryKeyPrefix: 'tenant-branch',
          icon: Icons.storefront_outlined,
          label: activeBranchName.isEmpty
              ? branches.first.workshopName
              : activeBranchName,
          entries: <_ScopeEntry>[
            for (final branch in branches)
              _ScopeEntry(id: branch.workshopId, label: branch.workshopName),
          ],
          onSelected: (id) => _switchBranch(context, ref, id),
        ),
    ];
    if (pills.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8),
      child: Wrap(spacing: 6, runSpacing: 6, children: pills),
    );
  }

  Future<void> _switchOrganisation(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    try {
      await ref.read(tenantSwitchProvider).switchOrganisation(id);
    } on Object {
      if (context.mounted) {
        _showSwitchFailed(context);
      }
    }
  }

  Future<void> _switchBranch(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    try {
      await ref.read(tenantSwitchProvider).switchWorkshop(id);
    } on Object {
      if (context.mounted) {
        _showSwitchFailed(context);
      }
    }
  }
}

void _showSwitchFailed(BuildContext context) {
  final t = UiStrings.of(context);
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(t(WorkshopAdminKeys.genericError))));
}

class _ScopeEntry {
  const _ScopeEntry({required this.id, required this.label});

  final String id;
  final String label;
}

class _ScopeMenu extends StatelessWidget {
  const _ScopeMenu({
    required this.entryKeyPrefix,
    required this.icon,
    required this.label,
    required this.entries,
    required this.onSelected,
    super.key,
  });

  final String entryKeyPrefix;
  final IconData icon;
  final String label;
  final List<_ScopeEntry> entries;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onSelected,
      color: WsPalette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(WsShape.control),
        side: const BorderSide(color: WsPalette.border),
      ),
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        for (final entry in entries)
          PopupMenuItem<String>(
            key: Key('$entryKeyPrefix-${entry.id}'),
            value: entry.id,
            child: Text(
              entry.label,
              style: type.body.copyWith(color: WsPalette.ink),
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: WsPalette.card,
          borderRadius: BorderRadius.circular(WsShape.pill),
          border: Border.all(color: WsPalette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: WsPalette.muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.meta.copyWith(color: WsPalette.ink),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 16, color: WsPalette.muted),
          ],
        ),
      ),
    );
  }
}
