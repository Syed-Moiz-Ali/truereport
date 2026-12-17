import 'package:domain/domain.dart';

import 'components/platform_nav.dart';

/// One gated console surface: where it lives and which nav predicate owns it.
///
/// The route guard and the rail/dock visibility read the SAME predicates
/// (M2 §J matrix), so a sub-role can never see a destination it cannot
/// reach, or reach one it cannot see.
class PlatformRouteRule {
  const PlatformRouteRule({
    this.prefixes = const <String>[],
    this.pattern,
    required this.visible,
  });

  /// Locations equal to a prefix or nested under it.
  final List<String> prefixes;

  /// Extra location shape (e.g. `/:id/edit`) that a prefix cannot express.
  final RegExp? pattern;

  final PlatformNavVisible visible;

  bool matches(String location) {
    if (pattern?.hasMatch(location) ?? false) return true;
    return prefixes.any(
      (prefix) => location == prefix || location.startsWith('$prefix/'),
    );
  }
}

/// Gated platform surfaces, first match wins.
///
/// MASTER_WRITE / GOVERNANCE_WRITE / TRANSLATION_WRITE are OWNER-only and
/// platform-admin management plus organisation writes are ORG_MANAGE;
/// BILLING and SUPPORT_RO never reach these screens. Hiding is defence in
/// depth: the server matchers remain the real gate.
final List<PlatformRouteRule> platformRouteRules = <PlatformRouteRule>[
  const PlatformRouteRule(
    prefixes: <String>['/checklist', '/reports', '/configuration'],
    visible: platformWriteVisible,
  ),
  // M3-07 billing console: OWNER+BILLING, exactly the server matcher.
  const PlatformRouteRule(
    prefixes: <String>['/billing'],
    visible: platformBillingVisible,
  ),
  const PlatformRouteRule(
    prefixes: <String>[
      '/profile/admins',
      '/profile/languages',
      '/workshops/new',
    ],
    visible: platformOrganisationWriteVisible,
  ),
  PlatformRouteRule(
    pattern: RegExp(r'^/workshops/[^/]+/edit$'),
    visible: platformOrganisationWriteVisible,
  ),
];

/// Whether [location] is reachable for [subRole].
///
/// A null sub-role (unreadable token) gets the same read-only view as
/// SUPPORT_RO: least privilege, never OWNER by default.
bool platformLocationAllowed(String location, PlatformSubRole? subRole) {
  for (final rule in platformRouteRules) {
    if (rule.matches(location)) return rule.visible(subRole);
  }
  return true;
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
