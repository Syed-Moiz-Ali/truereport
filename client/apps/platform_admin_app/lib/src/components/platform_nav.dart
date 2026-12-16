import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

/// Visibility predicate over the signed-in platform session (P-G4).
///
/// Entries carry a predicate instead of inline id checks, so the rail, the
/// dock and the route guard all read the same rule for a sub-role (M2 §J
/// matrix). The server matchers remain the real gate; this only hides what
/// the server would reject.
typedef PlatformNavVisible = bool Function(PlatformSubRole? subRole);

/// Read destinations: every sub-role, and an unreadable token (null), may
/// see them. Null is least privilege, never OWNER by default.
bool platformReadVisible(PlatformSubRole? subRole) => true;

/// MASTER_WRITE / GOVERNANCE_WRITE / TRANSLATION_WRITE (OWNER only).
bool platformWriteVisible(PlatformSubRole? subRole) =>
    subRole?.canWritePlatform ?? false;

/// ORG_MANAGE: create/transfer/disable platform-managed accounts and
/// create or edit organisations and branches.
bool platformOrganisationWriteVisible(PlatformSubRole? subRole) =>
    subRole?.canManageOrganisations ?? false;

/// Suspend/reactivate an organisation or branch: OWNER + BILLING
/// (billing endpoints themselves are M3).
bool platformBillingVisible(PlatformSubRole? subRole) =>
    subRole?.canSuspendOrganisation ?? false;

class PlatformNavEntry {
  const PlatformNavEntry({
    required this.id,
    required this.route,
    required this.icon,
    required this.labelKey,
    required this.visible,
    this.isConfiguration = false,
  });

  final String id;
  final String route;
  final IconData icon;
  final UiMessageKey labelKey;

  /// Whether this destination is shown for a sub-role (P-G4).
  final PlatformNavVisible visible;

  final bool isConfiguration;

  bool isVisibleFor(PlatformSubRole? subRole) => visible(subRole);

  bool isActive(String currentRoute) {
    if (id == 'dashboard') {
      return currentRoute == '/dashboard' ||
          currentRoute.startsWith('/dashboard');
    }
    if (id == 'workshops') {
      return currentRoute == '/workshops' ||
          currentRoute.startsWith('/workshops');
    }
    // The Checklist tab is the landing route for every checklist tab page.
    if (id == 'checklist') {
      return currentRoute.startsWith('/checklist');
    }
    // The Reports tab covers every reports page.
    if (id == 'reports') {
      return currentRoute.startsWith('/reports');
    }
    // The Profile tab covers the account screen, the language workspace,
    // the configuration pages reached from the ledger, and the audit log,
    // which lives inside the profile ledger (MONITOR group) rather than as
    // its own dock destination. The route stays /profile so deep links
    // and bookmarks keep working; only the visible name changed.
    if (id == 'settings') {
      return currentRoute.startsWith('/profile') ||
          currentRoute.startsWith('/configuration') ||
          currentRoute == '/audit-log';
    }
    return currentRoute.startsWith(route);
  }
}

/// Centralized navigation definition: exactly 5 primary dock items.
/// Audit log is not a dock destination; it lives inside the profile ledger.
class PlatformNavData {
  const PlatformNavData._();

  /// Primary navigation items, in rail / dock order, each carrying the
  /// sub-role predicate that decides whether it is shown (P-G4).
  static const primaryItems = <PlatformNavEntry>[
    PlatformNavEntry(
      id: 'dashboard',
      route: '/dashboard',
      icon: Icons.dashboard_outlined,
      labelKey: PlatformAdminKeys.navDashboard,
      visible: platformReadVisible,
    ),
    PlatformNavEntry(
      id: 'workshops',
      route: '/workshops',
      icon: Icons.apartment_rounded,
      labelKey: PlatformAdminKeys.navWorkshops,
      visible: platformReadVisible,
    ),
    PlatformNavEntry(
      id: 'checklist',
      route: '/checklist/items',
      icon: Icons.menu_book_rounded,
      labelKey: PlatformAdminKeys.navChecklist,
      visible: platformWriteVisible,
    ),
    PlatformNavEntry(
      id: 'reports',
      route: '/reports/document-types',
      icon: Icons.description_outlined,
      labelKey: PlatformAdminKeys.navReports,
      visible: platformWriteVisible,
    ),
    PlatformNavEntry(
      id: 'settings',
      route: '/profile',
      icon: Icons.settings_outlined,
      labelKey: PlatformAdminKeys.pageProfileTitle,
      visible: platformReadVisible,
    ),
  ];

  static List<PlatformNavEntry> get allItems => [...primaryItems];

  /// Destinations visible to [subRole] (M2-04, §J matrix).
  ///
  /// Non-owners keep the read destinations (dashboard, workshops, profile);
  /// the master-data and governance tabs are OWNER-only because their screens
  /// are write surfaces. Unknown sub-roles get the same narrow view: the
  /// server remains the real gate.
  static List<PlatformNavEntry> visibleItems(PlatformSubRole? subRole) {
    return primaryItems
        .where((entry) => navEntryVisible(entry, subRole))
        .toList(growable: false);
  }
}

/// Whether [entry] is shown for [subRole] (OWNER sees everything).
bool navEntryVisible(PlatformNavEntry entry, PlatformSubRole? subRole) {
  return entry.isVisibleFor(subRole);
}
