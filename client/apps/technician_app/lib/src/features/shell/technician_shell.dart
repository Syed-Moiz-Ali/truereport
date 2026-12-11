import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// The technician app shell: two real tabs (Bay and Profile) held alive in an
/// [IndexedStack], with a middle Sync action that pushes `/sync` and shows a
/// live queue badge.
class TechnicianShell extends ConsumerWidget {
  const TechnicianShell({required this.index, this.now, super.key});

  /// 0 = Bay (/jobs), 1 = Profile (/profile).
  final int index;

  /// Clock override forwarded to the Bay tab (tests pin this; production
  /// leaves it null so the page reads the wall clock itself).
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final sync = ref.watch(syncQueueStatusProvider).asData?.value;
    final conflictsOrFailed = (sync?.conflicts ?? 0) + (sync?.failed ?? 0);
    final totalBadge = (sync?.pending ?? 0) + conflictsOrFailed;
    final badgeTone = conflictsOrFailed > 0 ? PitTone.danger : PitTone.warning;

    final items = <PitNavItem>[
      PitNavItem(
        label: t(TechnicianKeys.technicianBayTitle),
        icon: Icons.garage_outlined,
        activeIcon: Icons.garage,
        selected: index == 0,
        onTap: () {
          if (index != 0) context.go('/jobs');
        },
      ),
      PitNavItem(
        label: t(TechnicianKeys.technicianSyncTitle),
        icon: Icons.sync,
        badgeCount: totalBadge,
        badgeTone: badgeTone,
        onTap: () => context.push('/sync'),
      ),
      PitNavItem(
        label: t(TechnicianKeys.technicianProfileTitle),
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        selected: index == 1,
        onTap: () {
          if (index != 1) context.go('/profile');
        },
      ),
    ];

    final body = IndexedStack(
      index: index,
      children: [
        TechnicianBayPage(now: now),
        const TechnicianProfilePage(),
      ],
    );

    final wide = MediaQuery.sizeOf(context).width >= PitTokens.bpExpanded;
    if (wide) {
      return Scaffold(
        backgroundColor: PitTokens.canvas,
        body: Row(
          children: [
            PitRail(items: items),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: PitTokens.canvas,
      body: body,
      bottomNavigationBar: PitDock(items: items),
    );
  }
}
