import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';

/// Identity of the branch scope that cached provider data belongs to
/// (M1-06, W-G5/R-1).
///
/// Every branch-scoped provider watches [tenantKeyProvider], so a tenant
/// switch is a dependency change: Riverpod reloads the provider under the
/// new key instead of serving the previous branch's values. Records give
/// the key structural equality for free.
typedef TenantKey = ({String? organisationId, String? workshopId});

TenantKey tenantKeyOf(Session? session) => (
  organisationId: session?.activeOrganisationId,
  workshopId: session?.activeWorkshopId,
);

/// Single source of truth for the active tenant: the session provider.
/// Nothing else may cache the active (oid,wid) pair.
final tenantKeyProvider = Provider<TenantKey>((ref) {
  final session = ref.watch(authControllerProvider).value;
  return tenantKeyOf(session);
});

/// Roles the workshop app admits (M1-06 widens M1-01's workshop-admin-only
/// guard to the management roles that navigate branches).
bool isWorkshopAppRole(Role role) => switch (role) {
  Role.workshopAdmin ||
  Role.orgOwner ||
  Role.orgAdmin ||
  Role.areaManager => true,
  Role.technician || Role.platformAdmin => false,
};

/// Whether this session may see the organisation billing console
/// (M3-06, mirroring the server's M2-02 BILLING_VIEW): ORG_OWNER and
/// ORG_ADMIN only - AREA_MANAGER, branch roles and platform admins never
/// (spec M3-billing §J, decision D6).
bool canViewBilling(Session? session) {
  if (session == null) {
    return false;
  }
  final activeOrg = session.activeOrganisationId;
  for (final organisation in session.organisations) {
    if (activeOrg != null && organisation.id != activeOrg) {
      continue;
    }
    if (organisation.role == Role.orgOwner ||
        organisation.role == Role.orgAdmin) {
      return true;
    }
  }
  return session.role == Role.orgOwner || session.role == Role.orgAdmin;
}

/// The branch membership the shell displays: the active branch, falling back
/// to the first membership for old sessions without active ids.
Membership? activeMembership(Session? session) {
  if (session == null || session.memberships.isEmpty) {
    return null;
  }
  final activeId = session.workshopId;
  for (final membership in session.memberships) {
    if (membership.workshopId == activeId) {
      return membership;
    }
  }
  return session.memberships.first;
}

String activeWorkshopName(Session? session) {
  final name = activeMembership(session)?.workshopName.trim() ?? '';
  return name;
}

/// M0-05: the active branch's IANA timezone when the server serves it.
String activeWorkshopTimezone(Session? session) {
  return activeMembership(session)?.timezone?.trim() ?? '';
}

String activeOrganisationName(Session? session) {
  final activeId = session?.activeOrganisationId;
  if (activeId == null) {
    return '';
  }
  for (final organisation in session!.organisations) {
    if (organisation.id == activeId) {
      return organisation.name.trim();
    }
  }
  return activeMembership(session)?.organisationName?.trim() ?? '';
}

/// Branches the API says this session may use inside [organisationId].
///
/// The server already filters by assignment (area managers see only their
/// branches), so the client lists exactly what was served and never invents
/// entries. A null organisation (old payloads) keeps every membership.
List<Membership> branchesForOrganisation(
  Session? session,
  String? organisationId,
) {
  final memberships = session?.memberships ?? const <Membership>[];
  if (organisationId == null) {
    return memberships;
  }
  return memberships
      .where(
        (membership) =>
            membership.organisationId == null ||
            membership.organisationId == organisationId,
      )
      .toList(growable: false);
}

/// Organisations served to this session (the switcher's org list).
List<OrganisationMembership> switchableOrganisations(Session? session) =>
    session?.organisations ?? const <OrganisationMembership>[];

/// Management navigation only: ORG_OWNER/ORG_ADMIN/AREA_MANAGER may switch.
/// Workshop admins and technicians never get a switcher (technician
/// assignment is management-controlled, 2026-12-16 founder decision).
bool canSwitchTenant(Session? session) {
  return switchableOrganisations(session).any(
    (organisation) =>
        organisation.role == Role.orgOwner ||
        organisation.role == Role.orgAdmin ||
        organisation.role == Role.areaManager,
  );
}

/// Whether the switcher has anything to render (multi-org or multi-branch).
/// Callers use this to avoid reserving space for an empty switcher.
bool tenantSwitcherVisible(Session? session) {
  if (!canSwitchTenant(session)) {
    return false;
  }
  final organisations = switchableOrganisations(session);
  final branches = branchesForOrganisation(
    session,
    session?.activeOrganisationId,
  );
  return organisations.length > 1 || branches.length > 1;
}

/// Localized label for the active-scope role.
///
/// Branch roles resolve from the workshop_admin catalog (the app's own
/// bundled namespace); org roles only exist in the common catalog.
String workshopRoleLabel(UiStrings t, Role role) => switch (role) {
  Role.technician => t(WorkshopAdminKeys.roleTechnician),
  Role.workshopAdmin => t(WorkshopAdminKeys.roleWorkshopAdmin),
  Role.areaManager => t(CommonKeys.roleAreaManager),
  Role.orgAdmin => t(CommonKeys.roleOrgAdmin),
  Role.orgOwner => t(CommonKeys.roleOrgOwner),
  Role.platformAdmin => t(WorkshopAdminKeys.rolePlatformAdmin),
};
