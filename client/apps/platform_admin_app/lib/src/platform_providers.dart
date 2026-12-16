import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import 'platform_api.dart';
import 'platform_catalogue_models.dart';
import 'platform_config_api.dart';
import 'platform_config_models.dart';
import 'platform_dashboard_models.dart';
import 'platform_models.dart';

final platformApiProvider = Provider<PlatformAdminApi>((ref) {
  return HttpPlatformAdminApi(
    ref.watch(apiClientProvider),
    ref.watch(apiEndpointsProvider),
  );
});

/// Platform sub-role of the signed-in operator (M2-04).
///
/// Read from the access-token `role` claim (PLATFORM_OWNER/BILLING/
/// SUPPORT_RO, legacy PLATFORM_ADMIN = OWNER). Null means the client cannot
/// prove a sub-role: callers treat it as least privilege, never as OWNER.
final platformSubRoleProvider = Provider<PlatformSubRole?>((ref) {
  return ref.watch(authControllerProvider).value?.platformSubRole;
});

final platformConfigApiProvider = Provider<PlatformConfigApi>((ref) {
  return PlatformConfigApi(
    ref.watch(apiClientProvider),
    ref.watch(apiEndpointsProvider),
  );
});

/// The platform app's bundled language selection (L2-01): seeded from the
/// persisted preference in `main()`, persisted on every switch, and synced
/// best-effort via `setMeLanguage` (see [platformAppScope]).
final platformBundledLocaleProvider = bundledLocaleProvider(
  UiMessageClients.platformAdmin,
);

/// Keeps the shared [ApiClient] aligned with the app's active language.
final apiLanguageSyncProvider = Provider<void>((ref) {
  final api = ref.watch(apiClientProvider);
  api.clientName = UiMessageClients.platformAdmin;
  api.acceptLanguage = ref.watch(platformBundledLocaleProvider);
});

/// App scope for [PlatformAdminApp] (L2-01): reference taxonomy uses the
/// same authenticated client as the app, and bundled language switches sync
/// best-effort to `/i18n/me`. No UI-message store/fetcher overrides exist
/// any more — the platform app never fetches a remote bundle.
ProviderScope platformAppScope({
  required Widget child,
  String initialLocaleCode = 'en',
}) {
  return ProviderScope(
    overrides: [
      platformBundledLocaleProvider.overrideWith(
        () => BundledLocaleController(
          UiMessageClients.platformAdmin,
          initialCode: initialLocaleCode,
        ),
      ),
      bundledLanguageSyncProvider.overrideWith((ref) {
        final api = ref.read(platformConfigApiProvider);
        return (String code) async {
          try {
            await api.setMeLanguage(code);
          } catch (_) {
            // Best-effort preference sync: the local switch already applied
            // and persisted; the server copy retries on a later switch.
          }
        };
      }),
      // L4-01: read the org language subset from the existing /i18n/me.
      // Failure keeps every bundled language (never lock users out).
      bundledLanguageScopeFetcherProvider.overrideWith((ref) {
        final api = ref.read(platformConfigApiProvider);
        return () async {
          final me = await api.meLanguage();
          return BundledLanguageScope(
            allowedCodes: me.allowedLanguages.isEmpty
                ? null
                : me.allowedLanguages,
            defaultCode: me.defaultLanguage,
          );
        };
      }),
      referenceApiProvider.overrideWith((ref) => ref.watch(apiClientProvider)),
    ],
    child: child,
  );
}

/// Compat providers for frozen screens/tests that still read the remote
/// selection shape. Bundled strings are synchronous, so the platform app
/// is always ready; the manifest is the bundled constant's view.
final platformUiReadyProvider = Provider<bool>((ref) => true);

final platformUiManifestProvider = Provider<UiMessageManifest?>((ref) {
  return bundledUiManifest();
});

final platformUiDefaultLanguageProvider = Provider<String>((ref) => 'en');

const UiMessageKey _platformAppTitleKey = PlatformAdminKeys.headerTitle;

const String _platformAppIdTitle = 'truereport';

final platformAppTitleProvider = Provider<String>((ref) {
  final resolved = ref.watch(uiStringsProvider)(_platformAppTitleKey);
  if (resolved.isEmpty || resolved == _platformAppTitleKey.qualified) {
    return _platformAppIdTitle;
  }
  return resolved;
});

/// Bundled-ARB strings for the active bundled locale (L2-01): synchronous
/// typed-getter bridge over common + platform_admin, English fallback built
/// into the generated classes and the bridge alike.
final uiStringsProvider = Provider<UiStrings>((ref) {
  final locale = bundledLocaleForCode(ref.watch(platformBundledLocaleProvider));
  final common = lookupCommonLocalizations(locale);
  final platform = lookupPlatformAdminLocalizations(locale);
  final isEnglish = locale.languageCode == 'en';
  return platformBundledUiStrings(
    common,
    platform,
    englishCommon: isEnglish
        ? common
        : lookupCommonLocalizations(const Locale('en')),
    englishPlatform: isEnglish
        ? platform
        : lookupPlatformAdminLocalizations(const Locale('en')),
  );
});

final hierarchyStateProvider = FutureProvider.autoDispose<HierarchyResponse>(
  (ref) => ref.watch(platformApiProvider).hierarchy(),
);

/// Served IANA zone catalog for the workshop form (M0-05).
final timezonesProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(platformApiProvider).timezones(),
);

final platformAdminsProvider =
    FutureProvider.autoDispose<List<PlatformAccount>>(
      (ref) => ref.watch(platformApiProvider).platformAdmins(),
    );

// --------------------------------------------------------------------------
// Platform configuration providers
// --------------------------------------------------------------------------

@immutable
class ItemQuery {
  const ItemQuery({this.search = '', this.categoryId = '', this.status = ''});

  final String search;
  final String categoryId;
  final String status;

  @override
  bool operator ==(Object other) =>
      other is ItemQuery &&
      other.search == search &&
      other.categoryId == categoryId &&
      other.status == status;

  @override
  int get hashCode => Object.hash(search, categoryId, status);
}

@immutable
class ItemVersionKey {
  const ItemVersionKey(this.itemId, this.versionId);

  final String itemId;
  final String versionId;

  @override
  bool operator ==(Object other) =>
      other is ItemVersionKey &&
      other.itemId == itemId &&
      other.versionId == versionId;

  @override
  int get hashCode => Object.hash(itemId, versionId);
}

@immutable
class ImpactKey {
  const ImpactKey(this.entityType, this.entityId);

  final String entityType;
  final String entityId;

  @override
  bool operator ==(Object other) =>
      other is ImpactKey &&
      other.entityType == entityType &&
      other.entityId == entityId;

  @override
  int get hashCode => Object.hash(entityType, entityId);
}

final categoriesProvider = FutureProvider.autoDispose<List<PlatformCategory>>(
  (ref) => ref.watch(platformConfigApiProvider).categories(),
);

final itemsProvider = FutureProvider.autoDispose
    .family<List<PlatformItem>, ItemQuery>(
      (ref, query) => ref
          .watch(platformConfigApiProvider)
          .items(
            search: query.search,
            categoryId: query.categoryId,
            status: query.status,
          ),
    );

final itemDetailProvider = FutureProvider.autoDispose
    .family<PlatformItemDetail, String>(
      (ref, itemId) => ref.watch(platformConfigApiProvider).itemDetail(itemId),
    );

final itemConfigProvider = FutureProvider.autoDispose
    .family<ItemConfig, ItemVersionKey>(
      (ref, key) => ref
          .watch(platformConfigApiProvider)
          .itemConfig(key.itemId, key.versionId),
    );

final optionSetsProvider = FutureProvider.autoDispose<List<OptionSet>>(
  (ref) => ref.watch(platformConfigApiProvider).optionSets(),
);

/// Per-set values, used when the catalogue summary omits the value rows.
final optionSetValuesProvider = FutureProvider.autoDispose
    .family<List<OptionValue>, String>(
      (ref, setId) =>
          ref.watch(platformConfigApiProvider).optionSetValues(setId),
    );

/// ACTIVE measurement units from the `UNIT` option set.
final measurementUnitsProvider = FutureProvider.autoDispose<List<OptionValue>>((
  ref,
) async {
  final sets = await ref.watch(optionSetsProvider.future);
  final unitSet = sets
      .where((s) => s.code.trim().toUpperCase() == 'UNIT')
      .firstOrNull;
  if (unitSet == null) return const <OptionValue>[];
  final values = unitSet.values.isNotEmpty
      ? unitSet.values
      : await ref.watch(optionSetValuesProvider(unitSet.id).future);
  return values
      .where((v) => v.status.trim().toUpperCase() == 'ACTIVE')
      .toList(growable: false)
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
});

/// ACTIVE equipment / sensor tools from `/platform/master/equipment`.
final equipmentProvider = FutureProvider.autoDispose<List<PlatformEquipment>>((
  ref,
) async {
  final list = await ref.watch(platformConfigApiProvider).equipment();
  return list
      .where((e) => e.status.trim().toUpperCase() == 'ACTIVE')
      .toList(growable: false)
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
});

final documentTypesProvider =
    FutureProvider.autoDispose<List<ReportDocumentType>>(
      (ref) => ref.watch(platformConfigApiProvider).documentTypes(),
    );

final platformLanguagesProvider =
    FutureProvider.autoDispose<List<PlatformLanguage>>(
      (ref) => ref.watch(platformConfigApiProvider).platformLanguages(),
    );

/// The closed list of addable languages (code, name, native name, direction).
final languageCatalogProvider =
    FutureProvider.autoDispose<List<LanguageCatalogEntry>>(
      (ref) => ref.watch(platformConfigApiProvider).languageCatalog(),
    );

/// Interface-text coverage per app namespace for one language.
final appCoverageProvider = FutureProvider.autoDispose
    .family<List<AppCoverageRow>, String>(
      (ref, code) => ref.watch(platformConfigApiProvider).appCoverage(code),
    );

final translationCoverageProvider =
    FutureProvider.autoDispose<TranslationCoverage>(
      (ref) => ref.watch(platformConfigApiProvider).translationCoverage(),
    );

/// Per-language publish readiness (UI text + dynamic content + blockers).
final readinessProvider = FutureProvider.autoDispose
    .family<LanguageReadiness, String>(
      (ref, code) => ref.watch(platformConfigApiProvider).readiness(code),
    );

final configHealthProvider = FutureProvider.autoDispose<ConfigHealth>(
  (ref) => ref.watch(platformConfigApiProvider).configHealth(),
);

final configReleasesProvider = FutureProvider.autoDispose<List<ConfigRelease>>(
  (ref) => ref.watch(platformConfigApiProvider).releases(),
);

final masterTemplatesProvider =
    FutureProvider.autoDispose<List<PlatformTemplateSummary>>(
      (ref) => ref.watch(platformConfigApiProvider).masterTemplates(),
    );

/// Templates filtered server-side by version status (FIX.4/IMP-09 inbox:
/// `masterTemplatesByStatusProvider('PENDING_APPROVAL')`).
final masterTemplatesByStatusProvider = FutureProvider.autoDispose
    .family<List<PlatformTemplateSummary>, String>(
      (ref, status) =>
          ref.watch(platformConfigApiProvider).masterTemplates(status: status),
    );

final masterTemplateDetailProvider = FutureProvider.autoDispose
    .family<PlatformTemplateSummary, String>(
      (ref, id) => ref.watch(platformConfigApiProvider).masterTemplate(id),
    );

typedef MasterTemplateVersionKey = ({String templateId, String versionId});

final masterTemplateVersionProvider = FutureProvider.autoDispose
    .family<PlatformTemplateVersion, MasterTemplateVersionKey>(
      (ref, key) => ref
          .watch(platformConfigApiProvider)
          .masterTemplateVersion(key.templateId, key.versionId),
    );

final impactProvider = FutureProvider.autoDispose
    .family<ImpactAnalysis, ImpactKey>(
      (ref, key) => ref
          .watch(platformConfigApiProvider)
          .impact(key.entityType, key.entityId),
    );

class PlatformConfigActions {
  PlatformConfigActions(this._ref);

  final Ref _ref;

  PlatformConfigApi get _api => _ref.read(platformConfigApiProvider);

  void _invalidateAll() {
    _ref.invalidate(categoriesProvider);
    _ref.invalidate(itemsProvider);
    _ref.invalidate(itemDetailProvider);
    _ref.invalidate(itemConfigProvider);
    _ref.invalidate(optionSetsProvider);
    _ref.invalidate(optionSetValuesProvider);
    _ref.invalidate(documentTypesProvider);
    _ref.invalidate(platformLanguagesProvider);
    _ref.invalidate(translationCoverageProvider);
    _ref.invalidate(readinessProvider);
    _ref.invalidate(configHealthProvider);
    _ref.invalidate(configReleasesProvider);
    _ref.invalidate(impactProvider);
    _ref.invalidate(masterTemplatesProvider);
    _ref.invalidate(masterTemplateDetailProvider);
    _ref.invalidate(masterTemplateVersionProvider);
    _ref.invalidate(overviewProvider);
  }

  /// Registry + coverage + readiness after a language registry write.
  ///
  /// The UI-message manifest is file-backed and cannot gain a language here,
  /// so the list must be refreshed from the registry, not the manifest.
  void _invalidateLanguages() {
    _ref.invalidate(platformLanguagesProvider);
    _ref.invalidate(translationCoverageProvider);
    _ref.invalidate(readinessProvider);
    _ref.invalidate(overviewProvider);
  }

  Future<PlatformLanguage> createLanguage({
    required String code,
    required String nativeName,
    required String direction,
  }) async {
    final result = await _api.createLanguage(
      code: code,
      nativeName: nativeName,
      direction: direction,
    );
    _invalidateLanguages();
    return result;
  }

  Future<PlatformLanguage> retireLanguage(String code) async {
    final result = await _api.retireLanguage(code);
    _invalidateLanguages();
    return result;
  }

  Future<SeedResult> seed() async {
    final result = await _api.seedDefaultChecklist();
    _invalidateAll();
    return result;
  }

  Future<PlatformCategory> saveCategory({
    String? id,
    required String code,
    required String name,
    required int sortOrder,
    bool active = true,
    Map<String, Map<String, String>> translations = const {},
  }) async {
    final body = <String, dynamic>{
      'code': code,
      'name': name,
      'sortOrder': sortOrder,
      'active': active,
      if (translations.isNotEmpty) 'translations': translations,
    };
    final result = id == null
        ? await _api.createCategory(body)
        : await _api.updateCategory(id, body);
    _invalidateAll();
    return result;
  }

  Future<void> retireCategory(String id) async {
    await _api.retireCategory(id);
    _invalidateAll();
  }

  Future<void> reorderCategories(List<String> ids) async {
    await _api.reorderCategories(ids);
    _invalidateAll();
  }

  Future<PlatformItemDetail> createItem(Map<String, dynamic> body) async {
    final result = await _api.createItem(body);
    _invalidateAll();
    return result;
  }

  Future<PlatformItemDetail> createDraft(String itemId) async {
    final result = await _api.createItemDraft(itemId);
    _invalidateAll();
    return result;
  }

  Future<ItemMetadata> saveMetadata(
    String itemId,
    ItemMetadata metadata,
  ) async {
    final result = await _api.updateItemMetadata(itemId, metadata);
    _invalidateAll();
    return result;
  }

  Future<void> saveSourceContent(
    String itemId,
    String versionId, {
    required String label,
    required String instruction,
  }) async {
    await _api.updateTranslation(
      itemId,
      versionId,
      'en',
      label: label,
      instruction: instruction,
    );
    _invalidateAll();
  }

  Future<void> saveConfig({
    required String itemId,
    required String versionId,
    List<EvidenceRule>? evidenceRules,
    List<IssueField>? issueFields,
    List<MeasurementBand>? measurementBands,
  }) async {
    if (evidenceRules != null) {
      await _api.replaceEvidenceRules(itemId, versionId, evidenceRules);
    }
    if (issueFields != null) {
      await _api.replaceIssueFields(itemId, versionId, issueFields);
    }
    if (measurementBands != null) {
      await _api.replaceMeasurementBands(itemId, versionId, measurementBands);
    }
    _invalidateAll();
  }

  Future<PlatformItemVersion> publishItem(
    String itemId,
    String versionId,
  ) async {
    final result = await _api.publishItemVersion(itemId, versionId);
    _invalidateAll();
    return result;
  }

  Future<void> retireItem(String itemId) async {
    await _api.retireItem(itemId);
    _invalidateAll();
  }

  Future<void> reorderItems(List<String> ids) async {
    await _api.reorderItems(ids);
    _invalidateAll();
  }

  Future<OptionSet> createOptionSet(Map<String, dynamic> body) async {
    final result = await _api.createOptionSet(body);
    _invalidateAll();
    return result;
  }

  Future<OptionSet> updateOptionSet(
    String id,
    Map<String, dynamic> body,
  ) async {
    final result = await _api.updateOptionSet(id, body);
    _invalidateAll();
    return result;
  }

  Future<void> retireOptionSet(String id) async {
    await _api.retireOptionSet(id);
    _invalidateAll();
  }

  Future<OptionValue> addOptionValue(
    String setId,
    Map<String, dynamic> body,
  ) async {
    final result = await _api.addOptionValue(setId, body);
    _invalidateAll();
    return result;
  }

  Future<OptionValue> updateOptionValue(
    String setId,
    String valueId,
    Map<String, dynamic> body,
  ) async {
    final result = await _api.updateOptionValue(setId, valueId, body);
    _invalidateAll();
    return result;
  }

  Future<OptionValue> retireOptionValue(
    String setId,
    String valueId, {
    String? replacementCode,
  }) async {
    final result = await _api.retireOptionValue(
      setId,
      valueId,
      replacementCode: replacementCode,
    );
    _invalidateAll();
    return result;
  }

  Future<ReportDocumentType> saveDocumentType({
    String? id,
    required String code,
    required String name,
    required bool required,
    required int sortOrder,
    bool? active,
  }) async {
    final body = <String, dynamic>{
      'code': code,
      'name': name,
      'required': required,
      'sortOrder': sortOrder,
      'active': ?active,
    };
    final result = id == null
        ? await _api.createDocumentType(body)
        : await _api.updateDocumentType(id, body);
    _invalidateAll();
    return result;
  }

  Future<void> retireDocumentType(String id) async {
    await _api.retireDocumentType(id);
    _invalidateAll();
  }

  Future<ConfigRelease> createRelease(Map<String, dynamic> body) async {
    final result = await _api.createRelease(body);
    _invalidateAll();
    return result;
  }

  Future<ConfigRelease> transitionRelease(String id, String action) async {
    final result = await _api.transitionRelease(id, action);
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> createMasterTemplate({
    required String code,
    required String name,
    String? description,
  }) async {
    final result = await _api.createMasterTemplate(
      code: code,
      name: name,
      description: description,
    );
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> updateMasterTemplate(
    String id, {
    required String name,
    String? description,
    Map<String, Map<String, String>> translations = const {},
  }) async {
    final result = await _api.updateMasterTemplate(
      id,
      name: name,
      description: description,
      translations: translations,
    );
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> createMasterTemplateDraft(String id) async {
    final result = await _api.createMasterTemplateDraft(id);
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateVersion> replaceMasterTemplateCategories(
    String templateId,
    String versionId,
    List<Map<String, dynamic>> categories,
  ) async {
    final result = await _api.replaceMasterTemplateCategories(
      templateId,
      versionId,
      categories,
    );
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateVersion> replaceMasterTemplateItems(
    String templateId,
    String versionId,
    List<Map<String, dynamic>> items,
  ) async {
    final result = await _api.replaceMasterTemplateItems(
      templateId,
      versionId,
      items,
    );
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> publishMasterTemplate(
    String templateId,
    String versionId,
  ) async {
    final result = await _api.publishMasterTemplate(templateId, versionId);
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> approveMasterTemplate(
    String templateId,
    String versionId,
  ) async {
    final result = await _api.approveMasterTemplate(templateId, versionId);
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> rejectMasterTemplate(
    String templateId,
    String versionId, {
    String? reason,
  }) async {
    final result = await _api.rejectMasterTemplate(
      templateId,
      versionId,
      reason: reason,
    );
    _invalidateAll();
    return result;
  }

  Future<PlatformTemplateSummary> retireMasterTemplate(
    String templateId,
  ) async {
    final result = await _api.retireMasterTemplate(templateId);
    _invalidateAll();
    return result;
  }
}

final platformConfigActionsProvider = Provider<PlatformConfigActions>(
  (ref) => PlatformConfigActions(ref),
);

final auditEventsProvider =
    FutureProvider.autoDispose<List<PlatformAuditEvent>>(
      (ref) => ref.watch(platformConfigApiProvider).auditEvents(),
    );

@immutable
class AuditQuery {
  const AuditQuery({
    this.action = '',
    this.entityType = '',
    this.actor = '',
    this.dateFrom = '',
    this.dateTo = '',
    this.search = '',
    this.sort = 'occurredAt,desc',
    this.page = 0,
    this.size = 25,
  });

  final String action;
  final String entityType;
  final String actor;
  final String dateFrom;
  final String dateTo;
  final String search;
  final String sort;
  final int page;
  final int size;

  AuditQuery copyWith({
    String? action,
    String? entityType,
    String? actor,
    String? dateFrom,
    String? dateTo,
    String? search,
    String? sort,
    int? page,
    int? size,
  }) => AuditQuery(
    action: action ?? this.action,
    entityType: entityType ?? this.entityType,
    actor: actor ?? this.actor,
    dateFrom: dateFrom ?? this.dateFrom,
    dateTo: dateTo ?? this.dateTo,
    search: search ?? this.search,
    sort: sort ?? this.sort,
    page: page ?? this.page,
    size: size ?? this.size,
  );

  @override
  bool operator ==(Object other) =>
      other is AuditQuery &&
      other.action == action &&
      other.entityType == entityType &&
      other.actor == actor &&
      other.dateFrom == dateFrom &&
      other.dateTo == dateTo &&
      other.search == search &&
      other.sort == sort &&
      other.page == page &&
      other.size == size;

  @override
  int get hashCode => Object.hash(
    action,
    entityType,
    actor,
    dateFrom,
    dateTo,
    search,
    sort,
    page,
    size,
  );
}

final auditEventsPageProvider = FutureProvider.autoDispose
    .family<AuditEventPage, AuditQuery>(
      (ref, query) => ref
          .watch(platformConfigApiProvider)
          .auditEventsPage(
            action: query.action,
            entityType: query.entityType,
            actor: query.actor,
            dateFrom: query.dateFrom,
            dateTo: query.dateTo,
            search: query.search,
            sort: query.sort,
            page: query.page,
            size: query.size,
          ),
    );

/// Distinct filter values served by one unfiltered audit page, in
/// first-seen (newest-first) order. Derived once from the unfiltered page
/// and cached by the provider, so options never shrink as filters apply.
@immutable
class AuditFilterOptions {
  const AuditFilterOptions({
    required this.actions,
    required this.entityTypes,
    required this.actorRoles,
  });

  final List<String> actions;
  final List<String> entityTypes;
  final List<String> actorRoles;
}

final auditFilterOptionsProvider =
    FutureProvider.autoDispose<AuditFilterOptions>((ref) async {
      final page = await ref
          .watch(platformConfigApiProvider)
          .auditEventsPage(page: 0, size: 100, sort: 'occurredAt,desc');
      List<String> distinct(String Function(PlatformAuditEvent) pick) {
        final seen = <String>{};
        final out = <String>[];
        for (final item in page.items) {
          final value = pick(item).trim();
          if (value.isNotEmpty && seen.add(value)) out.add(value);
        }
        return List<String>.unmodifiable(out);
      }

      return AuditFilterOptions(
        actions: distinct((item) => item.action),
        entityTypes: distinct((item) => item.entityType),
        actorRoles: distinct((item) => item.actorRole),
      );
    });
final overviewProvider = FutureProvider.autoDispose<OverviewSummary>(
  (ref) => ref.watch(platformConfigApiProvider).overview(),
);

final platformDashboardProvider = FutureProvider.autoDispose
    .family<PlatformDashboard, int>((ref, days) {
      return ref.watch(platformConfigApiProvider).dashboard(days: days);
    });
