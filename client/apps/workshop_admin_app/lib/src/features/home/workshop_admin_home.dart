import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/dashboard/dashboard_tab.dart';
import 'package:workshop_admin_app/src/features/jobs/jobs_tab.dart';
import 'package:workshop_admin_app/src/features/jobs/workshop_notifications_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';

/// The shell's destinations.
///
/// Each one is a real route, not an index inside widget state: the address
/// bar, browser Back/Forward and a cold reload all resolve to the same tab,
/// and switching tabs cannot be swallowed by a stale in-place stack.
enum WorkshopSection {
  overview('overview'),
  jobs('jobs'),
  staff('staff'),
  templates('templates'),
  settings('settings');

  const WorkshopSection(this.slug);

  /// Path segment under `/workshop`.
  final String slug;

  /// Canonical location for this tab.
  String get location => '/workshop/$slug';

  static WorkshopSection fromSlug(String? slug) {
    for (final section in values) {
      if (section.slug == slug) return section;
    }
    return WorkshopSection.overview;
  }
}

/// Workshop Admin shell host for one routed section.
class WorkshopAdminHomePage extends ConsumerWidget {
  const WorkshopAdminHomePage({required this.section, super.key});

  final WorkshopSection section;

  void _open(BuildContext context, WorkshopSection next) {
    if (next == section) return;
    context.go(next.location);
  }

  void _openNotifications(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const WorkshopNotificationsPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final session = ref.watch(authControllerProvider).value;
    final displayName = session?.user.displayName.trim() ?? '';
    final email = session?.user.email.trim() ?? '';
    final workshopName = session != null && session.memberships.isNotEmpty
        ? session.memberships.first.workshopName
        : t(WorkshopAdminKeys.workshopAdminTitle);
    final accountName = displayName.isEmpty
        ? t(WorkshopAdminKeys.roleWorkshopAdmin)
        : displayName;

    final destinations = <WorkshopNavDestination>[
      WorkshopNavDestination(
        label: t(WorkshopAdminKeys.dashboardTab),
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        key: const Key('workshop-tab-overview'),
      ),
      WorkshopNavDestination(
        label: t(WorkshopAdminKeys.jobsTab),
        icon: Icons.work_outline,
        selectedIcon: Icons.work,
        key: const Key('workshop-tab-jobs'),
      ),
      WorkshopNavDestination(
        label: t(WorkshopAdminKeys.staffTab),
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups,
        key: const Key('workshop-tab-staff'),
      ),
      WorkshopNavDestination(
        label: t(WorkshopAdminKeys.templatesTab),
        icon: Icons.dashboard_customize_outlined,
        selectedIcon: Icons.dashboard_customize,
        key: const Key('workshop-tab-templates'),
      ),
      WorkshopNavDestination(
        label: t(WorkshopAdminKeys.settings),
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        key: const Key('workshop-tab-settings'),
      ),
    ];

    return WorkshopAppShell(
      workshopName: workshopName,
      sectionLabel: destinations[section.index].label,
      selectedIndex: section.index,
      onSelected: (index) => _open(context, WorkshopSection.values[index]),
      destinations: destinations,
      accountInitials: _initials(accountName),
      accountName: accountName,
      accountEmail: email,
      onSettings: () => _open(context, WorkshopSection.settings),
      onSignOut: () => ref.read(authControllerProvider.notifier).signOut(),
      onToggleLanguage: () {
        final selection = ref.read(
          languageSelectionProvider(UiMessageClients.workshopAdmin),
        );
        final languages =
            selection.manifest?.languages ?? const <UiMessageLanguage>[];
        if (languages.length < 2) return;
        final currentIndex = languages.indexWhere(
          (l) => l.code == selection.activeLanguage,
        );
        final next = languages[(currentIndex + 1) % languages.length];
        ref
            .read(
              languageSelectionProvider(UiMessageClients.workshopAdmin)
                  .notifier,
            )
            .useLanguage(next.code);
      },
      languageLabel: () {
        final selection = ref.watch(
          languageSelectionProvider(UiMessageClients.workshopAdmin),
        );
        return selection.manifest
                ?.languageFor(selection.activeLanguage)
                ?.displayName ??
            t(WorkshopAdminKeys.languageEnglish);
      }(),
      moreLabel: t(WorkshopAdminKeys.navMore),
      navigationLabel: t(WorkshopAdminKeys.navMain),
      signOutLabel: t(WorkshopAdminKeys.signOut),
      settingsLabel: t(WorkshopAdminKeys.settings),
      notificationsAction: WorkshopIconButton(
        key: const Key('workshop-notifications'),
        icon: Icons.notifications_none,
        semanticLabel: t(WorkshopAdminKeys.jobsNotificationsTab),
        onPressed: () => _openNotifications(context),
      ),
      child: _section(context),
    );
  }

  /// Only the routed section is mounted. There is no IndexedStack/Offstage
  /// host keeping hidden tabs alive, so the visible screen always matches the
  /// URL after a resume, a Back/Forward hop or a reload.
  Widget _section(BuildContext context) {
    return switch (section) {
      WorkshopSection.overview => DashboardTab(
        onOpenQueue: () => _open(context, WorkshopSection.jobs),
        onOpenStaff: () => _open(context, WorkshopSection.staff),
      ),
      WorkshopSection.jobs => const JobsTab(),
      WorkshopSection.staff => const StaffTab(),
      WorkshopSection.templates => const TemplatesTab(),
      WorkshopSection.settings => const WorkshopSettingsPage(),
    };
  }
}

String _initials(String displayName) {
  final parts = displayName
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  if (parts.isEmpty) {
    return '';
  }
  if (parts.length == 1) {
    return parts.first.characters.first.toUpperCase();
  }
  return (parts.first.characters.first + parts[1].characters.first)
      .toUpperCase();
}
