import 'package:domain/domain.dart';

/// Owner-only route prefixes (M2-04, §J matrix).
///
/// MASTER_WRITE / GOVERNANCE_WRITE / TRANSLATION_WRITE are OWNER-only and
/// platform-admin management is an ORG_MANAGE write; BILLING and SUPPORT_RO
/// never reach these screens. Hiding is defence in depth: the server
/// matchers remain the real gate.
const List<String> ownerOnlyRoutePrefixes = <String>[
  '/checklist',
  '/reports',
  '/configuration',
  '/profile/admins',
  '/profile/languages',
];

/// Whether [location] is reachable for [subRole].
///
/// A null sub-role (unreadable token) gets the same read-only view as
/// SUPPORT_RO: least privilege, never OWNER by default.
bool platformLocationAllowed(String location, PlatformSubRole? subRole) {
  if (subRole != null && subRole.canWritePlatform) return true;
  if (location == '/workshops/new') return false;
  if (RegExp(r'^/workshops/[^/]+/edit$').hasMatch(location)) return false;
  return !ownerOnlyRoutePrefixes.any(
    (prefix) => location == prefix || location.startsWith('$prefix/'),
  );
}

/// Pure route guard for the platform app (M1-01, closes P-G1), mirroring
/// the technician app's `technicianRedirect` shape so the three audited
/// cases can be pinned without booting the router. M2-04 adds the sub-role
/// route gate.
String? platformRedirect({
  required bool loading,
  required Session? session,
  required String location,
  PlatformSubRole? subRole,
}) {
  if (loading) {
    return null;
  }
  if (session == null) {
    return location == '/signin' ? null : '/signin';
  }
  if (session.role != Role.platformAdmin) {
    return location == '/unauthorized' ? null : '/unauthorized';
  }
  if (!platformLocationAllowed(location, subRole)) {
    return '/dashboard';
  }
  return location == '/signin' ? '/dashboard' : null;
}
