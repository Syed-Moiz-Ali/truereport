import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';

/// Auto-slugs an authored label/name into an uppercase `A-Z0-9_` option code.
String slugOptionCode(String raw) {
  final upper = raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '_');
  final collapsed = upper.replaceAll(RegExp(r'_+'), '_');
  return collapsed.replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Kind filter of the Inspection Options listing.
///
/// BUSINESS and CHECKLIST rows both read as "Checklist": they are the
/// admin-managed business families and the UI never shows raw `set_kind`.
enum OptionSetKindFilter { all, checklist, statuses, enums }

/// Status filter of the Inspection Options listing.
enum OptionSetStatusFilter { all, active, draft, retired }

/// O5-01 ownership filter: platform-global sets vs tenant-owned ones.
///
/// Only offered when the loaded listing actually mixes scopes (the page
/// decides) - a filter that can never split a list is noise.
enum OptionSetScopeFilter { all, global, tenant }

/// Sort orders the listing can honour from today's DTO.
///
/// Usage and updated-date sorts need server fields the DTO does not carry
/// (reported as data gaps), so only the name order is offered.
enum OptionSetSort { nameAsc, nameDesc }

bool _matchesKind(OptionSet set, OptionSetKindFilter filter) =>
    switch (filter) {
      OptionSetKindFilter.all => true,
      OptionSetKindFilter.checklist => set.kind == OptionSetKind.checklist,
      OptionSetKindFilter.statuses => set.kind == OptionSetKind.status,
      OptionSetKindFilter.enums => set.kind == OptionSetKind.enumeration,
    };

bool _matchesStatus(
  OptionSet set,
  OptionSetStatusFilter filter,
) => switch (filter) {
  OptionSetStatusFilter.all => true,
  OptionSetStatusFilter.active => set.status.trim().toUpperCase() == 'ACTIVE',
  OptionSetStatusFilter.draft => set.status.trim().toUpperCase() == 'DRAFT',
  OptionSetStatusFilter.retired => set.status.trim().toUpperCase() == 'RETIRED',
};

bool _matchesScope(OptionSet set, OptionSetScopeFilter filter) =>
    switch (filter) {
      OptionSetScopeFilter.all => true,
      OptionSetScopeFilter.global => !set.isTenantOwned,
      OptionSetScopeFilter.tenant => set.isTenantOwned,
    };

/// Search across set identity and embedded values.
bool _matchesQuery(OptionSet set, String needle) {
  if (needle.isEmpty) return true;
  bool has(String value) => value.toLowerCase().contains(needle);
  return has(set.nameEn) ||
      has(set.code) ||
      has(set.domainKey) ||
      set.values.any((v) => has(v.code) || has(v.labelEn));
}

/// Filters then sorts the listing. Pure so widget tests pin every branch.
List<OptionSet> selectOptionSets(
  Iterable<OptionSet> sets, {
  String query = '',
  OptionSetKindFilter kind = OptionSetKindFilter.all,
  OptionSetStatusFilter status = OptionSetStatusFilter.all,
  OptionSetScopeFilter scope = OptionSetScopeFilter.all,
  OptionSetSort sort = OptionSetSort.nameAsc,
}) {
  final needle = query.trim().toLowerCase();
  final result = <OptionSet>[
    for (final set in sets)
      if (_matchesKind(set, kind) &&
          _matchesStatus(set, status) &&
          _matchesScope(set, scope) &&
          _matchesQuery(set, needle))
        set,
  ];
  int byName(OptionSet a, OptionSet b) {
    final compared = a.nameEn.toLowerCase().compareTo(b.nameEn.toLowerCase());
    return compared != 0 ? compared : a.code.compareTo(b.code);
  }

  result.sort(sort == OptionSetSort.nameDesc ? (a, b) => byName(b, a) : byName);
  return result;
}

/// Localized label of a set's taxonomy family (the kind badge copy).
String optionSetKindLabel(
  UiStrings strings,
  OptionSetKind kind,
) => switch (kind) {
  OptionSetKind.checklist => strings(PlatformAdminKeys.tabOptionSetsChecklist),
  OptionSetKind.status => strings(PlatformAdminKeys.tabOptionSetsStatuses),
  OptionSetKind.enumeration => strings(PlatformAdminKeys.tabOptionSetsEnums),
};

/// Frozen-key label of a scope filter value.
///
/// The honest short labels do not exist in the frozen ARB universe yet, so
/// this reuses the closest existing ones; needed at the next re-freeze:
/// `optionSets.scope.all` ("All scopes"), `optionSets.scope.global`
/// ("Global"), `optionSets.scope.organisation` ("Organisation").
String optionSetScopeLabel(UiStrings strings, OptionSetScopeFilter value) =>
    switch (value) {
      OptionSetScopeFilter.all => strings(CommonKeys.filterAll),
      OptionSetScopeFilter.global => strings(
        PlatformAdminKeys.pageLanguagesAppCommon,
      ),
      OptionSetScopeFilter.tenant => strings(
        PlatformAdminKeys.activityEntityWorkshop,
      ),
    };

/// Localized display name with the served English source as fallback.
String optionSetTitle(OptionSet set, String languageCode) {
  final localized = set.nameFor(languageCode).trim();
  if (localized.isNotEmpty) return localized;
  return set.nameEn.trim().isNotEmpty ? set.nameEn.trim() : set.code;
}

/// Non-source languages that carry a name translation, over the bundled UI
/// languages (the only language list the client owns).
int optionSetTranslatedLanguages(OptionSet set) {
  final names = set.translations['name'] ?? const <String, String>{};
  return bundledSupportedLanguageCodes
      .where((code) => code != 'en')
      .where((code) => (names[code] ?? '').trim().isNotEmpty)
      .length;
}

/// Total non-source languages a complete name translation would cover.
int get optionSetTranslationTargets =>
    bundledSupportedLanguageCodes.where((code) => code != 'en').length;

/// True when the server reports a backend-owned set.
///
/// A read-only role alone does not make a set system-defined, so
/// READ_ONLY_ROLE is deliberately not a system signal.
bool isSystemOptionSet(OptionSet set) =>
    set.codeLocked ||
    set.capabilities.lockedReason == 'BACKEND_DEFINED' ||
    set.capabilities.lockedReason == 'CODES_LOCKED';

/// First free copy code for a duplicate: `BASE_COPY`, then `BASE_COPY_2`...
String mintCopyCode(String base, Iterable<String> existingCodes) {
  final taken = existingCodes.map((c) => c.trim().toUpperCase()).toSet();
  final stem = slugOptionCode('${base}_COPY');
  if (!taken.contains(stem)) return stem;
  for (var i = 2; ; i++) {
    final candidate = '${stem}_$i';
    if (!taken.contains(candidate)) return candidate;
  }
}

/// Readable text per field issue, keyed by the issue's field name.
Map<String, String> optionSetFieldIssueMessages(
  UiStrings strings,
  Object error,
) {
  if (error is! ApiFailure) return const <String, String>{};
  final messages = <String, String>{};
  for (final issue in error.errors) {
    final field = '${issue['field'] ?? ''}'.trim();
    if (field.isEmpty || messages.containsKey(field)) continue;
    messages[field] = optionSetFieldIssueText(strings, issue);
  }
  return messages;
}

/// Readable text for a field issue: the backend message key when it resolves,
/// else the server-provided English, else the stable code.
String optionSetFieldIssueText(UiStrings strings, Map<String, dynamic> issue) {
  final messageKey = '${issue['messageKey'] ?? ''}'.trim();
  if (messageKey.isNotEmpty) {
    final resolved = strings.raw(messageKey);
    if (resolved.isNotEmpty) return resolved;
  }
  final messageEn = '${issue['messageEn'] ?? ''}'.trim();
  if (messageEn.isNotEmpty) return messageEn;
  final code = '${issue['code'] ?? ''}'.trim();
  return code.isEmpty ? strings(CommonKeys.stateError) : code;
}

/// Human text for any option-set failure: server detail, then the localized
/// message key, then the generic error.
String optionSetProblemText(UiStrings strings, Object error) {
  if (error is AppFailure) {
    final detail = (error.detail ?? '').trim();
    if (detail.isNotEmpty) return detail;
    final message = strings.raw(error.messageKey);
    if (message.isNotEmpty) return message;
  }
  return strings(CommonKeys.stateError);
}

/// True when the server refused a retire because the value is referenced.
bool isOptionInUse(Object error) =>
    error is AppFailure && error.code == 'OPTION_IN_USE';

/// Explanation key for a server-reported lock, or null when writable.
///
/// BACKEND_DEFINED and CODES_LOCKED are different states with different
/// abilities: backend-defined families cannot be touched at all, codes-locked
/// catalogues still allow label and order edits. READ_ONLY_ROLE is a caller
/// permission, not a property of the set.
UiMessageKey? optionSetLockedMessageKey(OptionSet set) =>
    switch (set.capabilities.lockedReason.trim().toUpperCase()) {
      'BACKEND_DEFINED' =>
        set.kind == OptionSetKind.status
            ? PlatformAdminKeys.taxonomyStatusesSubtitle
            : PlatformAdminKeys.taxonomyEnumsSubtitle,
      'CODES_LOCKED' => PlatformAdminKeys.optionSetsBackendDefinedHelper,
      'READ_ONLY_ROLE' => PlatformAdminKeys.referenceErrorForbidden,
      _ => null,
    };

/// Values a retire can point references at: ACTIVE siblings of [value].
///
/// The server resolves a replacement inside the same set
/// (`OptionSetRepository.findValueByCode(setId, ...)`), so the picker never
/// offers a value the retire endpoint would reject.
List<OptionValue> retireReplacementCandidates(
  OptionSet set,
  OptionValue value,
) {
  final ordered = [...set.values]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return ordered
      .where(
        (candidate) =>
            candidate.id != value.id &&
            candidate.code != value.code &&
            candidate.status.trim().toUpperCase() == 'ACTIVE',
      )
      .toList(growable: false);
}

/// Values a duplicate would copy: everything not retired.
List<OptionValue> duplicateCopyValues(OptionSet set) => set.values
    .where((value) => value.status.trim().toUpperCase() != 'RETIRED')
    .toList(growable: false);

/// Values a duplicate silently skips because they are retired.
List<OptionValue> duplicateSkippedValues(OptionSet set) => set.values
    .where((value) => value.status.trim().toUpperCase() == 'RETIRED')
    .toList(growable: false);
