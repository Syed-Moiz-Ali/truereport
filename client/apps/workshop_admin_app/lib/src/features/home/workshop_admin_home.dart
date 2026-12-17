import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/jobs/jobs_tab.dart';
import 'package:workshop_admin_app/src/features/overview/overview_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/tenant_switcher.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_shell.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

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

  /// Resolves the active section from a `/workshop/...` path prefix.
  /// Returns `null` for routes outside the 5 main tabs (e.g. `/workshop/notifications`).
  static WorkshopSection? fromLocation(String location) {
    for (final section in values) {
      if (location == section.location ||
          location.startsWith('${section.location}/')) {
        return section;
      }
    }
    return null;
  }
}

/// Workshop Admin shell host for all `/workshop/*` routes wrapped in `ShellRoute`.
class WorkshopAdminShell extends ConsumerWidget {
  const WorkshopAdminShell({
    required this.location,
    required this.child,
    super.key,
  });

  final String location;
  final Widget child;

  void _open(BuildContext context, WorkshopSection next) {
    if (location == next.location) return;
    context.go(next.location);
  }

  void _openNotifications(BuildContext context) {
    context.go('/workshop/notifications');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final session = ref.watch(authControllerProvider).value;
    final displayName = session?.user.displayName.trim() ?? '';
    final email = session?.user.email.trim() ?? '';
    // Active branch, never the first membership (M1-06 tenant key).
    final workshopName = activeWorkshopName(session).isEmpty
        ? t(WorkshopAdminKeys.workshopAdminTitle)
        : activeWorkshopName(session);
    final roleLabel = session == null
        ? t(CommonKeys.roleWorkshopAdmin)
        : workshopRoleLabel(t, session.role);
    final accountName = displayName.isEmpty ? roleLabel : displayName;
    final activeSection = WorkshopSection.fromLocation(location);
    final brand = ref.watch(orgBrandProvider);

    final destinations = <WsShellDestination>[
      WsShellDestination(
        label: t(WorkshopAdminKeys.dashboardTab),
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        key: const Key('workshop-tab-overview'),
      ),
      WsShellDestination(
        label: t(WorkshopAdminKeys.jobsTab),
        icon: Icons.work_outline,
        selectedIcon: Icons.work,
        key: const Key('workshop-tab-jobs'),
      ),
      WsShellDestination(
        label: t(WorkshopAdminKeys.staffTab),
        icon: Icons.groups_outlined,
        selectedIcon: Icons.groups,
        key: const Key('workshop-tab-staff'),
      ),
      WsShellDestination(
        label: t(WorkshopAdminKeys.templatesTab),
        icon: Icons.dashboard_customize_outlined,
        selectedIcon: Icons.dashboard_customize,
        key: const Key('workshop-tab-templates'),
      ),
      WsShellDestination(
        label: t(WorkshopAdminKeys.settings),
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        key: const Key('workshop-tab-settings'),
      ),
    ];

    final unreadCount =
        ref
            .watch(notificationsProvider(false))
            .asData
            ?.value
            .where((n) => !n.isRead)
            .length ??
        0;

    return WsShell(
      workshopName: workshopName,
      brandName: brand?.brandName ?? platformBrandName,
      identitySwitcher: tenantSwitcherVisible(session)
          ? const TenantSwitcher()
          : null,
      selectedIndex: activeSection?.index,
      onSelected: (index) => _open(context, WorkshopSection.values[index]),
      destinations: destinations,
      accountInitials: _initials(accountName),
      accountName: accountName,
      accountEmail: email,
      onSettings: () => _open(context, WorkshopSection.settings),
      onSignOut: () => ref.read(authControllerProvider.notifier).signOut(),
      onToggleLanguage: () {
        // L4-01: cycle only the organisation subset.
        final scope = ref.read(bundledLanguageScopeProvider);
        final languages = bundledLanguagesFor(scope.allowedCodes);
        final active = bundledEffectiveCode(
          ref.read(workshopBundledLocaleProvider),
          allowedCodes: scope.allowedCodes,
          defaultCode: scope.defaultCode,
        );
        final currentIndex = languages.indexWhere((l) => l.code == active);
        final next = languages[(currentIndex + 1) % languages.length];
        ref.read(workshopBundledLocaleProvider.notifier).setLanguage(next.code);
      },
      languageLabel: () {
        final scope = ref.watch(bundledLanguageScopeProvider);
        final active = bundledEffectiveCode(
          ref.watch(workshopBundledLocaleProvider),
          allowedCodes: scope.allowedCodes,
          defaultCode: scope.defaultCode,
        );
        return bundledLanguagesFor(scope.allowedCodes)
                .where((language) => language.code == active)
                .firstOrNull
                ?.nativeName ??
            t(WorkshopAdminKeys.languageEnglish);
      }(),
      navigationLabel: t(WorkshopAdminKeys.navMain),
      searchLabel: t(WorkshopAdminKeys.search),
      signOutLabel: t(WorkshopAdminKeys.signOut),
      settingsLabel: t(WorkshopAdminKeys.settings),
      notificationsAction: Stack(
        clipBehavior: Clip.none,
        children: [
          WsIconButton(
            key: const Key('workshop-notifications'),
            icon: Icons.notifications_none,
            semanticLabel: t(WorkshopAdminKeys.jobsNotificationsTab),
            onPressed: () => _openNotifications(context),
          ),
          if (unreadCount > 0)
            PositionedDirectional(
              top: 6,
              end: 6,
              child: IgnorePointer(
                child: Container(
                  key: const Key('workshop-notifications-badge'),
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: WsPalette.danger,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
      child: child,
    );
  }
}

/// Standalone section host used by widget/golden tests that pump a single tab
/// inside [WorkshopAdminShell] without mounting `GoRouter`.
class WorkshopAdminHomePage extends StatelessWidget {
  const WorkshopAdminHomePage({
    required this.section,
    this.jobsStatus = '',
    this.jobsQuery = '',
    this.jobsPage = 0,
    super.key,
  });

  final WorkshopSection section;
  final String jobsStatus;
  final String jobsQuery;
  final int jobsPage;

  @override
  Widget build(BuildContext context) {
    final child = switch (section) {
      WorkshopSection.overview => OverviewPage(
        onOpenJobs: () =>
            GoRouter.maybeOf(context)?.go(WorkshopSection.jobs.location),
        onOpenJobsStatus: (status) => GoRouter.maybeOf(context)?.go(
          Uri(
            path: WorkshopSection.jobs.location,
            queryParameters: {'status': status},
          ).toString(),
        ),
        onOpenStaff: () =>
            GoRouter.maybeOf(context)?.go(WorkshopSection.staff.location),
        onOpenTemplates: () =>
            GoRouter.maybeOf(context)?.go(WorkshopSection.templates.location),
      ),
      WorkshopSection.jobs => JobsTab(
        initialStatus: jobsStatus,
        initialQuery: jobsQuery,
        initialPage: jobsPage,
      ),
      WorkshopSection.staff => const StaffTab(),
      WorkshopSection.templates => const TemplatesTab(),
      WorkshopSection.settings => const WorkshopSettingsPage(),
    };

    return WorkshopAdminShell(location: section.location, child: child);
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
