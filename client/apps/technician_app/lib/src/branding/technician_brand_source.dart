import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The organisation slug for [organisationId] in this session, if served.
///
/// `/auth/me` carries it on the org membership (`OrganisationDto.slug`); old
/// payloads may omit it, in which case the public source is skipped and the
/// cached/default brand stays.
String? activeOrganisationSlug(Session? session, String organisationId) {
  for (final organisation
      in session?.organisations ?? const <OrganisationMembership>[]) {
    if (organisation.id == organisationId) {
      final slug = organisation.slug?.trim();
      return (slug == null || slug.isEmpty) ? null : slug;
    }
  }
  return null;
}

/// Any signed-in session with an active organisation may read the public
/// brand: `GET /api/v1/public/branding?slug=` needs no role (§F).
bool canReadPublicBranding(Session session) =>
    session.activeOrganisationId != null;

/// The technician's brand source: the public endpoint by the session's
/// organisation slug.
///
/// Technicians are WORKSHOP scope and get 403 on `GET /org/branding` (§L);
/// the public endpoint is the technician path (§F). Pre-login there is no
/// organisation and no slug, so sign-in keeps the platform default - the
/// subdomain pre-login resolution is M4-04, blocked on the M6-01 proxy/TLS
/// infrastructure (Q86).
Future<OrgBrand?> Function(String organisationId) technicianOrgBrandFetcher(
  Ref ref,
) {
  final api = ref.watch(apiClientProvider);
  final endpoints = ref.watch(apiEndpointsProvider);
  return (String organisationId) async {
    final slug = activeOrganisationSlug(
      ref.read(authControllerProvider).value,
      organisationId,
    );
    if (slug == null) return null;
    final data = await api.getDynamic(endpoints.publicBranding(slug));
    return data is Map<String, dynamic> ? OrgBrand.fromJson(data) : null;
  };
}
