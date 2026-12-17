import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';

/// The two settings scopes of the workshop app (W-G10, M4-06).
///
/// Organisation settings belong to the organisation the session is active in;
/// branch settings belong to the active branch (workshop). Account, language
/// and session settings are personal and sit outside the split.
enum SettingsSection { organisation, branch }

/// The organisation role of the active organisation membership, or null for
/// branch-only sessions (a workshop admin has no organisation membership).
///
/// When the session has no active organisation id (old payloads) the first
/// membership counts, the same rule [canReadOrgBranding] and
/// [canViewBilling] use.
Role? activeOrgRole(Session? session) {
  final organisations =
      session?.organisations ?? const <OrganisationMembership>[];
  final activeId = session?.activeOrganisationId;
  for (final organisation in organisations) {
    if (activeId == null || organisation.id == activeId) {
      return organisation.role;
    }
  }
  return null;
}

/// Whether the Organisation section renders.
///
/// Mirrors the M4-02 BRANDING_VIEW matrix (§F): ORG_OWNER/ORG_ADMIN/
/// AREA_MANAGER read the organisation profile; branch roles never see it.
bool canViewOrgSettings(Session? session) => canReadOrgBranding(session);

/// Whether the session may change organisation settings.
///
/// Mirrors BRANDING_MANAGE (§F) and BILLING_VIEW (M2-02): ORG_OWNER/ORG_ADMIN
/// only. The section itself stays read-only for AREA_MANAGER.
bool canEditOrgSettings(Session? session) {
  final role = activeOrgRole(session);
  return role == Role.orgOwner || role == Role.orgAdmin;
}

/// Whether the Branch section renders: every role the workshop app admits.
bool canViewBranchSettings(Session? session) =>
    session != null && isWorkshopAppRole(session.role);

/// Whether the branch-scoped settings controls (creation switch, delivery
/// readiness) render.
///
/// Branch writes stay with the branch role the server authorises
/// (`@PreAuthorize("hasRole('WORKSHOP_ADMIN')")` on `/api/v1/workshop/**`).
/// A session with organisation authority never gets branch write controls,
/// so the split can never offer a cross-level write.
bool canEditBranchSettings(Session? session) =>
    session?.role == Role.workshopAdmin && !canViewOrgSettings(session);
