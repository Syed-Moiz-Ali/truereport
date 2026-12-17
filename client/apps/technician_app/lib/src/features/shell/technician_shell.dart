import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'shell_sync_status.dart';

/// Torque shell: two tabs (Bay, Profile) in an IndexedStack, signal-amber
/// active state, and a persistent sync status slot fed by the real queue
/// providers (queued / syncing / conflict / offline). No page-level
/// spinner: each tab renders its own state instantly.
class TechnicianShell extends ConsumerWidget {
  const TechnicianShell({required this.index, this.now, super.key});

  /// 0 = Bay (/jobs), 1 = Profile (/profile).
  final int index;

  /// Clock override forwarded to the Bay tab (tests pin this; production
  /// leaves it null so the page reads the wall clock itself).
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final body = IndexedStack(
      index: index,
      children: [
        TechnicianBayPage(now: now),
        const TechnicianProfilePage(),
      ],
    );

    final status = ShellSyncStatus.fromRef(ref);
    final wide = MediaQuery.sizeOf(context).width >= TorqueTokens.bpExpanded;
    if (wide) {
      return Scaffold(
        backgroundColor: TorquePalette.canvas,
        body: Row(
          children: [
            _TorqueRail(index: index, status: status),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: body,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!status.isEmpty) ShellSyncStatusStrip(status: status),
          _TorqueDock(index: index),
        ],
      ),
    );
  }
}

/// Exactly two destinations (Bay, Profile); the sync readout lives in the
/// strip above the dock, never inside it.
class _TorqueDock extends StatelessWidget {
  const _TorqueDock({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: TorqueTokens.dockHeight,
        child: Row(
          children: [
            Expanded(
              child: _DockItem(
                tabKey: const Key('shell-tab-bay'),
                icon: Icons.garage_outlined,
                activeIcon: Icons.garage,
                label: t(TechnicianKeys.technicianBayTitle),
                selected: index == 0,
                onTap: () {
                  if (index != 0) context.go('/jobs');
                },
              ),
            ),
            Expanded(
              child: _DockItem(
                tabKey: const Key('shell-tab-profile'),
                icon: Icons.person_outline,
                activeIcon: Icons.person,
                label: t(TechnicianKeys.technicianProfileTitle),
                selected: index == 1,
                onTap: () {
                  if (index != 1) context.go('/profile');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.tabKey,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tabKey;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final accent = Theme.of(context).colorScheme.primary;
    final fg = selected ? accent : TorquePalette.muted;
    return Semantics(
      key: tabKey,
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: TorquePalette.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: TorqueTokens.dockHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? activeIcon : icon, size: 24, color: fg),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: type.eyebrow.copyWith(color: fg),
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Container(
                  width: 28,
                  height: 3,
                  decoration: BoxDecoration(
                    color: selected ? accent : TorquePalette.transparent,
                    borderRadius: BorderRadius.circular(
                      TorqueTokens.radiusPill,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TorqueRail extends StatelessWidget {
  const _TorqueRail({required this.index, required this.status});

  final int index;
  final ShellSyncStatus status;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Container(
      width: 96,
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: BorderDirectional(end: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: TorqueTokens.s16),
            _RailItem(
              tabKey: const Key('shell-tab-bay'),
              icon: Icons.garage_outlined,
              activeIcon: Icons.garage,
              label: t(TechnicianKeys.technicianBayTitle),
              selected: index == 0,
              onTap: () {
                if (index != 0) context.go('/jobs');
              },
            ),
            const SizedBox(height: TorqueTokens.s8),
            _RailItem(
              tabKey: const Key('shell-tab-profile'),
              icon: Icons.person_outline,
              activeIcon: Icons.person,
              label: t(TechnicianKeys.technicianProfileTitle),
              selected: index == 1,
              onTap: () {
                if (index != 1) context.go('/profile');
              },
            ),
            const Spacer(),
            if (!status.isEmpty)
              Padding(
                padding: const EdgeInsets.all(TorqueTokens.s8),
                child: ShellSyncStatusPill(status: status),
              ),
            const SizedBox(height: TorqueTokens.s16),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.tabKey,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tabKey;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final accent = Theme.of(context).colorScheme.primary;
    final fg = selected ? accent : TorquePalette.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TorqueTokens.s8),
      child: Semantics(
        key: tabKey,
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: selected
              ? TorquePalette.accentSoft
              : TorquePalette.transparent,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
            child: SizedBox(
              height: 72,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(selected ? activeIcon : icon, size: 24, color: fg),
                  const SizedBox(height: TorqueTokens.s4),
                  Text(
                    label,
                    style: type.eyebrow.copyWith(color: fg),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
