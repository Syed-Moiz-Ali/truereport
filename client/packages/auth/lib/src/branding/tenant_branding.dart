import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth_controller.dart';
import 'org_brand_providers.dart';
import 'tenant_host.dart';

/// Apex domain of this deployment, set with `--dart-define=APEX_DOMAIN=...`.
///
/// Empty means "not configured": [parseTenantSlug] falls back to its label
/// heuristic, which is right for local/dev hosts. In production an unknown
/// slug resolves to the platform defaults, never to an error page.
const String configuredApexDomain = String.fromEnvironment('APEX_DOMAIN');

/// The host this app was served from. Empty off web (mobile, desktop, tests).
final appHostProvider = Provider<String>((ref) => Uri.base.host);

/// The organisation slug this host encodes, or null for the platform host.
final tenantSlugProvider = Provider<String?>((ref) {
  return parseTenantSlug(
    ref.watch(appHostProvider),
    apexDomain: configuredApexDomain,
  );
});

/// Public branding source for a slug: `GET /api/v1/public/branding?slug=`.
///
/// The endpoint is open and always answers 200 - unknown slugs come back as
/// the platform defaults (M4-05) - so pre-login can never be blocked by
/// tenancy or roles.
final tenantBrandFetcherProvider =
    Provider<Future<OrgBrand?> Function(String slug)>((ref) {
      final api = ref.watch(apiClientProvider);
      final endpoints = ref.watch(apiEndpointsProvider);
      return (String slug) async {
        final data = await api.getDynamic(endpoints.publicBranding(slug));
        return data is Map<String, dynamic> ? OrgBrand.fromJson(data) : null;
      };
    });

/// Cache key of a tenant brand. It shares [OrgBrandCache] with the
/// post-login brand but never its namespace (organisation ids are UUIDs).
String tenantBrandCacheKey(String slug) => 'tenant:$slug';

/// The pre-login brand of the host's tenant, cache-first: the cached value
/// paints the first frame, [tenantBrandSeedProvider] refreshes it.
final tenantBrandProvider =
    NotifierProvider<TenantBrandingController, OrgBrand?>(
      TenantBrandingController.new,
    );

class TenantBrandingController extends Notifier<OrgBrand?> {
  @override
  OrgBrand? build() {
    final slug = ref.watch(tenantSlugProvider);
    if (slug == null) return null;
    return ref.watch(orgBrandCacheProvider).read(tenantBrandCacheKey(slug));
  }

  /// Stores a fetched brand, but only while its slug is still the host's:
  /// a slow response must never repaint another tenant's page.
  void apply(String slug, OrgBrand brand) {
    if (ref.read(tenantSlugProvider) != slug) return;
    ref.read(orgBrandCacheProvider).remember(tenantBrandCacheKey(slug), brand);
    state = brand;
  }
}

/// Fetches the host tenant's brand once.
///
/// Failures are swallowed on purpose: offline, a timeout or a bad payload
/// keeps the cached brand or the platform default. Sign-in must render
/// either way (never blank, never an error page).
final tenantBrandSeedProvider = FutureProvider<void>((ref) async {
  final slug = ref.watch(tenantSlugProvider);
  if (slug == null) return;
  try {
    final brand = await ref.watch(tenantBrandFetcherProvider)(slug);
    if (brand != null) {
      ref.read(tenantBrandProvider.notifier).apply(slug, brand);
    }
  } catch (_) {
    // Keep the cached/default brand; the next load retries.
  }
});

/// Brand for pre-auth surfaces: the signed-in organisation wins (§J: the
/// token governs), otherwise the host tenant, otherwise nothing (the
/// platform default look applies).
final surfaceBrandProvider = Provider<OrgBrand?>((ref) {
  return ref.watch(orgBrandProvider) ?? ref.watch(tenantBrandProvider);
});
