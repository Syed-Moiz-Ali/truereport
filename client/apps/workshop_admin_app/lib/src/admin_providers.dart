import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/features/onboarding/onboarding_checklist_store.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';

final adminApiProvider = Provider<AdminApi>((ref) {
  return HttpAdminApi(
    ref.watch(apiClientProvider),
    ref.watch(apiEndpointsProvider),
  );
});

/// The workshop client slice for bundled language persistence keys.
const String adminUiMessageClient = UiMessageClients.workshopAdmin;

/// The workshop app's bundled language selection (L2-02): seeded from the
/// persisted preference in `main()`, persisted on every switch, and synced
/// best-effort via `setMeLanguage` (see [workshopAppScope]).
final workshopBundledLocaleProvider = bundledLocaleProvider(
  adminUiMessageClient,
);

/// App scope for the workshop app (L2-02): bundled ARB strings, so no
/// UI-message store/fetcher exists any more — the app never fetches a
/// remote bundle at startup. Language switches sync best-effort to
/// `/i18n/me` through the admin API; reference taxonomy uses the same
/// authenticated client as the app.
///
/// [brandCache] is the M4-03 organisation brand cache preloaded in `main()`
/// (SharedPreferences). The app is the only consumer with a brand source
/// today: the authenticated `GET /api/v1/org/branding` (M4-02).
ProviderScope workshopAppScope({
  required Widget child,
  String initialLocaleCode = 'en',
  OrgBrandCache? brandCache,
}) {
  return ProviderScope(
    overrides: [
      if (brandCache != null)
        orgBrandCacheProvider.overrideWithValue(brandCache),
      // M4-03: org brand from the M4-02 endpoint (org-scoped session).
      orgBrandFetcherProvider.overrideWith((ref) {
        final api = ref.watch(apiClientProvider);
        final endpoints = ref.watch(apiEndpointsProvider);
        return (String organisationId) async {
          final data = await api.getDynamic(endpoints.orgBranding);
          return data is Map<String, dynamic> ? OrgBrand.fromJson(data) : null;
        };
      }),
      workshopBundledLocaleProvider.overrideWith(
        () => BundledLocaleController(
          adminUiMessageClient,
          initialCode: initialLocaleCode,
        ),
      ),
      bundledLanguageSyncProvider.overrideWith((ref) {
        final api = ref.read(adminApiProvider);
        return (String code) async {
          try {
            await api.setMeLanguage(code);
          } catch (_) {
            // Best-effort preference sync: the local switch already applied
            // and persisted; the server copy retries on a later switch.
          }
        };
      }),
      // L4-01: read the org language subset from the existing /i18n/me with
      // the app's authenticated client (no new endpoint, no API interface
      // growth). Failure keeps every bundled language.
      bundledLanguageScopeFetcherProvider.overrideWith((ref) {
        final api = ref.watch(apiClientProvider);
        final endpoints = ref.watch(apiEndpointsProvider);
        return () async {
          final data = await api.getDynamic(endpoints.i18nMe);
          return BundledLanguageScope.fromMeJson(
            data is Map<String, dynamic> ? data : const <String, dynamic>{},
          );
        };
      }),
      referenceApiProvider.overrideWith((ref) => ref.watch(apiClientProvider)),
      // M7-03: the first-run checklist dismissal survives restarts in the app
      // (tests keep the in-memory default).
      onboardingChecklistStoreProvider.overrideWithValue(
        SharedPreferencesOnboardingChecklistStore(),
      ),
      // M1-10/W-G8: persist the taxonomy cache like the technician app, so
      // statuses/enums survive a restart and stay readable offline. The
      // server is still the source of truth on every refresh.
      referenceStoreProvider.overrideWithValue(
        SharedPreferencesReferenceStore(),
      ),
    ],
    child: child,
  );
}

/// Bundled-ARB strings for the active bundled locale (L2-02): synchronous
/// typed-getter bridge over common + workshop_admin, English fallback
/// built into the generated classes and the bridge alike.
final uiStringsProvider = Provider<UiStrings>((ref) {
  final locale = bundledLocaleForCode(ref.watch(workshopBundledLocaleProvider));
  final common = lookupCommonLocalizations(locale);
  final workshop = lookupWorkshopAdminLocalizations(locale);
  final isEnglish = locale.languageCode == 'en';
  return workshopBundledUiStrings(
    common,
    workshop,
    englishCommon: isEnglish
        ? common
        : lookupCommonLocalizations(const Locale('en')),
    englishWorkshop: isEnglish
        ? workshop
        : lookupWorkshopAdminLocalizations(const Locale('en')),
  );
});

/// Release guard (Step 2a): the Figma showcase views under `screens/f3a`
/// and `screens/f3b` still carry fixture copy and unwired actions. They
/// render only when this is true: debug/test builds, or release builds
/// started with `--dart-define=ADMIN_FIGMA_SHOWCASE=true` (used by the
/// fidelity capture tests). The default release build renders
/// provider-driven states instead, so no sample-data screen is reachable
/// in release. Each per-screen step removes its own guard row.
final adminShowcaseProvider = Provider<bool>((ref) {
  var debug = false;
  assert(() {
    debug = true;
    return true;
  }());
  if (debug) {
    return true;
  }
  return const bool.fromEnvironment('ADMIN_FIGMA_SHOWCASE');
});

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.watch(adminApiProvider).categories();
});

final itemsProvider = FutureProvider.autoDispose
    .family<List<ItemSummary>, String>((ref, key) {
      final parts = key.split('\u0001');
      return ref
          .watch(adminApiProvider)
          .items(
            search: parts.isEmpty ? '' : parts[0],
            categoryId: parts.length > 1 ? parts[1] : '',
            status: parts.length > 2 ? parts[2] : '',
          );
    });

final itemDetailProvider = FutureProvider.autoDispose
    .family<ItemDetail, String>((ref, id) {
      return ref.watch(adminApiProvider).itemDetail(id);
    });

final reasonsProvider = FutureProvider.autoDispose<List<Reason>>((ref) {
  return ref.watch(adminApiProvider).reasons();
});

final equipmentProvider = FutureProvider.autoDispose<List<Equipment>>((ref) {
  return ref.watch(adminApiProvider).equipment();
});

final guideImagesProvider = FutureProvider.autoDispose<List<GuideImage>>((ref) {
  return ref.watch(adminApiProvider).guideImages();
});

final staffProvider = FutureProvider.autoDispose<List<StaffMember>>((ref) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).staff();
});

/// JC-04: branch technician-creation switch. Also read by the staff dossier
/// override card so "inherit" can show the branch value it follows.
final workshopSettingsProvider = FutureProvider.autoDispose<WorkshopSettings>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).workshopSettings();
});

/// M2-06 transfer cockpit: destination branches (server-scoped by role) and
/// the outstanding-work review of one staff member. Tenant-keyed like every
/// other branch-scoped provider so a switch cannot show the old branch.
/// REC-04 reuses the same directory call for the select-branch chooser
/// (`GET /api/v1/org/branches`), so both surfaces list one server truth.
final transferBranchesProvider =
    FutureProvider.autoDispose<List<TransferBranch>>((ref) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).transferBranches();
    });

final transferSummaryProvider = FutureProvider.autoDispose
    .family<TransferSummary, String>((ref, userId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).transferSummary(userId);
    });

final workshopCategoriesProvider = FutureProvider.autoDispose<List<Category>>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).workshopCategories();
});

/// M3-06 customer billing console (read-only). Tenant-keyed like every other
/// branch-scoped provider so a tenant switch cannot serve the previous org's
/// numbers.
final billingSummaryProvider = FutureProvider.autoDispose<BillingSummary>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).billingSummary();
});

/// M3-06 invoice list (first page; the customer console is view-only).
final billingInvoicesProvider = FutureProvider.autoDispose<BillingInvoicePage>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).billingInvoices();
});

/// M5-03 organisation API keys: tenant-keyed so a tenant switch never serves
/// the previous organisation's keys. Only ORG_OWNER/ORG_ADMIN may read them
/// (API_KEYS_MANAGE); the server answers 403 for everyone else.
final apiKeysProvider = FutureProvider.autoDispose<List<OrgApiKey>>((ref) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).apiKeys();
});

/// M5-04 organisation webhook subscriptions: tenant-keyed like the API keys,
/// readable only with WEBHOOKS_MANAGE (server-enforced).
final webhooksProvider = FutureProvider.autoDispose<List<OrgWebhook>>((ref) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).webhooks();
});

/// M5-04 delivery log of one subscription (0-based page).
final webhookDeliveriesProvider = FutureProvider.autoDispose
    .family<WebhookDeliveryPage, String>((ref, subscriptionId) {
      ref.watch(tenantKeyProvider);
      return ref
          .watch(adminApiProvider)
          .webhookDeliveries(subscriptionId, page: 0, size: 20);
    });

final publishedItemsProvider = FutureProvider.autoDispose
    .family<List<PublishedItem>, String>((ref, key) {
      ref.watch(tenantKeyProvider);
      final parts = key.split('\u0001');
      return ref
          .watch(adminApiProvider)
          .publishedItems(
            search: parts.isEmpty ? '' : parts[0],
            categoryId: parts.length > 1 ? parts[1] : '',
          );
    });

final templatesProvider = FutureProvider.autoDispose<List<TemplateSummary>>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).templates();
});

final templateDetailProvider = FutureProvider.autoDispose
    .family<TemplateDetail, String>((ref, id) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).templateDetail(id);
    });

final templateVersionOptionsProvider =
    FutureProvider.autoDispose<List<TemplateVersionOption>>((ref) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).templateVersionOptions();
    });

final templateVersionProvider = FutureProvider.autoDispose
    .family<TemplateVersionView, String>((ref, key) {
      ref.watch(tenantKeyProvider);
      final parts = key.split('\u0001');
      return ref
          .watch(adminApiProvider)
          .templateVersion(parts[0], parts.length > 1 ? parts[1] : '');
    });

final reportProvider = FutureProvider.autoDispose.family<ReportAdmin, String>((
  ref,
  jobId,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).report(jobId);
});

final reportDeliveriesProvider = FutureProvider.autoDispose
    .family<List<ReportDelivery>, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).deliveries(jobId);
    });

/// Customer delivery channels the server can actually deliver on.
///
/// The sheet must never offer a channel the backend cannot send (WhatsApp/SMS
/// dead-letter without a provider). Failure/loading falls back to EMAIL only.
final deliveryChannelsProvider = FutureProvider<List<DeliveryChannelOption>>((
  ref,
) {
  return ref.watch(adminApiProvider).deliveryChannels();
});

/// FIX.4/IMP-47 readiness for Settings (no job verdicts).
final deliveryReadinessProvider = FutureProvider<DeliveryReadiness>((ref) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).deliveryReadiness();
});

/// FIX.4/IMP-47 readiness scoped to one job's recorded recipients.
final deliveryJobReadinessProvider = FutureProvider.autoDispose
    .family<DeliveryReadiness, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).deliveryReadiness(jobId: jobId);
    });

/// LIVE content languages from the registry, used for customer delivery.
///
/// The UI-message manifest only lists languages with a static catalog file;
/// delivery language must follow the registry so a newly live language works
/// before its UI catalog exists.
final workshopLanguagesProvider = FutureProvider<List<WorkshopLanguage>>((
  ref,
) async {
  final languages = await ref.watch(adminApiProvider).i18nLanguages();
  return languages
      .where((language) => language.active && language.isLive)
      .toList(growable: false);
});
