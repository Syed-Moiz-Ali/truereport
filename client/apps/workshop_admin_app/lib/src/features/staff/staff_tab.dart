import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/staff/staff_create_form_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_dossier_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_helpers.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Workshop Admin Staff Roster ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/staff`.
class StaffTab extends ConsumerStatefulWidget {
  const StaffTab({this.initialQuery = '', this.initialRole = '', super.key});

  final String initialQuery;
  final String initialRole;

  @override
  ConsumerState<StaffTab> createState() => _StaffTabState();
}

class _StaffTabState extends ConsumerState<StaffTab> {
  late final TextEditingController _search = TextEditingController(
    text: widget.initialQuery,
  );
  late String _role = widget.initialRole;

  @override
  void didUpdateWidget(StaffTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery &&
        _search.text != widget.initialQuery) {
      _search.text = widget.initialQuery;
    }
    if (oldWidget.initialRole != widget.initialRole) {
      _role = widget.initialRole;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _syncUrl() {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final qp = <String, String>{};
    final q = _search.text.trim();
    if (q.isNotEmpty) qp['q'] = q;
    if (_role.isNotEmpty) qp['role'] = _role;
    router.replace(
      Uri(
        path: '/workshop/staff',
        queryParameters: qp.isEmpty ? null : qp,
      ).toString(),
    );
  }

  void _openCreate() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/staff/new');
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(
          backgroundColor: WsPalette.page,
          body: StaffCreateFormPage(),
        ),
      ),
    );
  }

  void _openMember(StaffMember member) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/staff/${member.userId}');
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: WsPalette.page,
          body: StaffDossierPage(memberId: member.userId),
        ),
      ),
    );
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _role = '';
    });
    _syncUrl();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final staffAsync = ref.watch(staffProvider);
    final roles =
        ref.watch(enumsProvider('role')).value ?? const <ReferenceRecord>[];
    final loaded = staffAsync.asData?.value;

    final subtitle = loaded == null
        ? null
        : t(WorkshopAdminKeys.staffCountSummary)
              .replaceAll('{count}', wsLtr('${loaded.length}'))
              .replaceAll(
                '{active}',
                wsLtr('${loaded.where((m) => m.status == 'ACTIVE').length}'),
              );

    final counts = loaded == null
        ? null
        : <String, int>{
            '': loaded.length,
            for (final r in roles)
              if (r.selectable)
                r.code: loaded.where((m) => m.role == r.code).length,
          };

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.gutter.add(
            const EdgeInsetsDirectional.symmetric(vertical: 24),
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t(WorkshopAdminKeys.staffTitle),
                            style: type.page.copyWith(color: WsPalette.ink),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 4),
                            WsLiveCounter(
                              key: const Key('staff-count-summary'),
                              label: subtitle,
                              value: '',
                              child: Text(
                                subtitle,
                                style: type.meta.copyWith(
                                  color: WsPalette.muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    WsButton(
                      key: const Key('staff-add-button'),
                      label: t(WorkshopAdminKeys.staffAdd),
                      variant: WsButtonVariant.primary,
                      onPressed: _openCreate,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                WsField(
                  key: const Key('staff-search'),
                  label: t(WorkshopAdminKeys.search),
                  hintText: t(WorkshopAdminKeys.search),
                  controller: _search,
                  onChanged: (_) {
                    setState(() {});
                    _syncUrl();
                  },
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _RoleChip(
                        key: const Key('staff-role-all'),
                        label: t(WorkshopAdminKeys.filterAll),
                        count: counts?[''],
                        selected: _role.isEmpty,
                        onTap: () {
                          setState(() => _role = '');
                          _syncUrl();
                        },
                      ),
                      for (final record in roles)
                        if (record.selectable) ...[
                          const SizedBox(width: 8),
                          _RoleChip(
                            key: Key('staff-role-${record.code}'),
                            label:
                                referenceLabelFor(record, strings: t) ??
                                humanizeReferenceCode(record.code),
                            count: counts?[record.code],
                            selected: _role == record.code,
                            onTap: () {
                              setState(() => _role = record.code);
                              _syncUrl();
                            },
                          ),
                        ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                staffAsync.when(
                  loading: () =>
                      const WsSkeleton(key: Key('staff-loading'), lines: 5),
                  error: (_, _) => WsError(
                    key: const Key('staff-error'),
                    message: t(WorkshopAdminKeys.commonLoadFailed),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () => ref.invalidate(staffProvider),
                  ),
                  data: (members) {
                    if (members.isEmpty) {
                      return WsEmpty(
                        key: const Key('staff-empty'),
                        title: t(WorkshopAdminKeys.noTechnicians),
                        action: WsButton(
                          label: t(WorkshopAdminKeys.staffAdd),
                          variant: WsButtonVariant.tonal,
                          onPressed: _openCreate,
                        ),
                      );
                    }
                    final q = _search.text.trim().toLowerCase();
                    final visible = members
                        .where((m) {
                          if (_role.isNotEmpty && m.role != _role) return false;
                          if (q.isEmpty) return true;
                          return m.displayName.toLowerCase().contains(q) ||
                              m.emailMasked.toLowerCase().contains(q);
                        })
                        .toList(growable: false);

                    if (visible.isEmpty) {
                      return WsEmpty(
                        key: const Key('staff-no-results'),
                        title: t(WorkshopAdminKeys.staffNoResults),
                        action: WsButton(
                          key: const Key('staff-clear-filters'),
                          label: t(WorkshopAdminKeys.jobsClearFilters),
                          variant: WsButtonVariant.tonal,
                          onPressed: _clearFilters,
                        ),
                      );
                    }

                    return WsSurface(
                      key: const Key('staff-roster-surface'),
                      padding: EdgeInsets.zero,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < visible.length; i++) ...[
                            if (i > 0)
                              const Divider(height: 1, color: WsPalette.border),
                            _RosterRow(
                              member: visible[i],
                              onTap: () => _openMember(visible[i]),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final text = count == null ? label : '$label ${wsLtr('$count')}';
    return WsLiveCounter(
      button: true,
      selected: selected,
      label: label,
      value: count == null ? '' : '$count',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(WsShape.pill),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? WsPalette.accent : WsPalette.card,
              borderRadius: BorderRadius.circular(WsShape.pill),
              border: Border.all(
                color: selected ? WsPalette.accent : WsPalette.border,
              ),
            ),
            child: Text(
              text,
              style: type.meta.copyWith(
                color: selected ? WsPalette.onAccent : WsPalette.ink,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RosterRow extends ConsumerWidget {
  const _RosterRow({required this.member, required this.onTap});

  final StaffMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final roleLabel = staffRoleLabel(ref, t, member.role);
    final badge = staffStatusBadge(ref, t, member.status);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('staff-row-${member.userId}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              StaffAvatarTile(name: member.displayName, size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      member.displayName,
                      style: type.cardTitle.copyWith(color: WsPalette.ink),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        WsLtrText(
                          member.emailMasked,
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                        Text(
                          '· $roleLabel',
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              WsPill(label: badge.label, tone: badge.tone),
            ],
          ),
        ),
      ),
    );
  }
}
