import 'package:api_client/api_client.dart';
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
  OptionSetSort sort = OptionSetSort.nameAsc,
}) {
  final needle = query.trim().toLowerCase();
  final result = <OptionSet>[
    for (final set in sets)
      if (_matchesKind(set, kind) &&
          _matchesStatus(set, status) &&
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
