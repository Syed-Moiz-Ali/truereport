import 'dart:async';
import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth_controller.dart';

/// Returns the active organisation's effective brand, or null when this app
/// has no source for it.
///
/// The default is a null source. The workshop app overrides this with the
/// authenticated `GET /api/v1/org/branding` (M4-02); the technician app uses
/// the public `GET /api/v1/public/branding?slug=` (M4-07, §L); the platform
/// app never reads branding at all (platform surfaces keep TrueReport, §G.7).
final orgBrandFetcherProvider =
    Provider<Future<OrgBrand?> Function(String organisationId)>((ref) {
      return (String organisationId) async => null;
    });

/// Whether this session may read a brand through [orgBrandFetcherProvider].
///
/// Defaults to the M4-02 `BRANDING_VIEW` matrix: the authenticated
/// `GET /api/v1/org/branding` is org-role gated (§F), so branch roles and
/// technicians never call it (§L). The technician app overrides this for the
/// public source: `GET /api/v1/public/branding?slug=` is open to any session
/// that knows its organisation slug (the public endpoint is the technician
/// path, §L).
final orgBrandAccessProvider = Provider<bool Function(Session session)>((ref) {
  return canReadOrgBranding;
});

/// Tenant-keyed brand cache, preloaded in `main()` so the first paint can
/// resolve the last fetched brand synchronously (no network on shift start).
final orgBrandCacheProvider = Provider<OrgBrandCache>((ref) {
  return OrgBrandCache();
});

/// The effective brand for the active organisation.
///
/// Reads the cache synchronously and is re-keyed by the session's active
/// organisation (the M1-06 tenant-key pattern at its source), so a tenant
/// switch can never serve the previous organisation's brand.
/// [orgBrandSeedProvider] refreshes it from the network.
final orgBrandProvider = NotifierProvider<OrgBrandController, OrgBrand?>(
  OrgBrandController.new,
);

class OrgBrandController extends Notifier<OrgBrand?> {
  @override
  OrgBrand? build() {
    final organisationId = ref.watch(
      authControllerProvider.select(
        (state) => state.value?.activeOrganisationId,
      ),
    );
    if (organisationId == null) return null;
    return ref.watch(orgBrandCacheProvider).read(organisationId);
  }

  /// Stores a fetched brand, but only for the organisation that is still
  /// active: a slow response from the previous tenant must never repaint the
  /// new one.
  void apply(String organisationId, OrgBrand brand) {
    final active = ref.read(authControllerProvider).value?.activeOrganisationId;
    if (active != organisationId) return;
    ref.read(orgBrandCacheProvider).remember(organisationId, brand);
    state = brand;
  }
}

/// Fetches the active organisation's brand once and stores it in the cache.
///
/// Failures are swallowed on purpose: offline, a 403 for branch roles, or no
/// configured source all keep the cached brand (or the kit default) applied.
final orgBrandSeedProvider = FutureProvider<void>((ref) async {
  final session = ref.watch(authControllerProvider).value;
  final organisationId = session?.activeOrganisationId;
  if (session == null ||
      organisationId == null ||
      !ref.watch(orgBrandAccessProvider)(session)) {
    return;
  }
  try {
    final brand = await ref.watch(orgBrandFetcherProvider)(organisationId);
    if (brand != null) {
      ref.read(orgBrandProvider.notifier).apply(organisationId, brand);
    }
  } catch (_) {
    // Keep the cached/default brand; the next session or start retries.
  }
});

const Set<Role> _orgBrandReaders = <Role>{
  Role.orgOwner,
  Role.orgAdmin,
  Role.areaManager,
};

/// Whether this session may read the organisation brand profile.
///
/// Mirrors the M4-02 `BRANDING_VIEW` matrix (§F): ORG_OWNER/ORG_ADMIN/
/// AREA_MANAGER read; branch roles and technicians get 403 (§L), so the
/// client must not even ask for them.
bool canReadOrgBranding(Session? session) {
  if (session == null) return false;
  final activeOrganisationId = session.activeOrganisationId;
  for (final organisation in session.organisations) {
    if (activeOrganisationId != null &&
        organisation.id != activeOrganisationId) {
      continue;
    }
    if (_orgBrandReaders.contains(organisation.role)) return true;
  }
  return false;
}

/// SharedPreferences-backed brand cache keyed by organisation id.
///
/// `main()` awaits [load] once, then the provider reads synchronously, so a
/// cold offline start paints the last fetched brand without waiting on the
/// network. Switching organisations reads a different key (nothing to
/// invalidate); a fetched brand is only written for its own organisation.
class OrgBrandCache {
  OrgBrandCache([this._preferences]) : _memory = <String, OrgBrand>{};

  /// In-memory cache for tests and apps without a persisted store.
  OrgBrandCache.memory([Map<String, OrgBrand>? seed])
    : _preferences = null,
      _memory = seed ?? <String, OrgBrand>{};

  static const String _keyPrefix = 'org_brand:';

  final SharedPreferences? _preferences;
  final Map<String, OrgBrand> _memory;

  /// Loads persisted branding before the first frame (`main()`).
  static Future<OrgBrandCache> load() async {
    return OrgBrandCache(await SharedPreferences.getInstance());
  }

  OrgBrand? read(String organisationId) {
    final cached = _memory[organisationId];
    if (cached != null) return cached;
    final raw = _preferences?.getString(_key(organisationId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final brand = OrgBrand.fromJson(decoded);
      if (brand != null) _memory[organisationId] = brand;
      return brand;
    } on FormatException {
      // Corrupt cache entry: treat it as absent, the next fetch rewrites it.
      return null;
    }
  }

  void remember(String organisationId, OrgBrand brand) {
    _memory[organisationId] = brand;
    final persisted = _preferences?.setString(
      _key(organisationId),
      jsonEncode(brand.toJson()),
    );
    if (persisted != null) unawaited(persisted);
  }

  static String _key(String organisationId) => '$_keyPrefix$organisationId';
}
