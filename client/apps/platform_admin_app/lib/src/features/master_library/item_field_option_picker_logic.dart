import '../../platform_config_models.dart';

/// Domain-key prefix of field-scoped option sets.
///
/// O3-02 owns the storage convention (`domain_key = FIELD:{fieldId}`); the
/// picker only recognises what the DTO already carries.
const String fieldScopedDomainPrefix = 'FIELD';

/// True when [set] is scoped to [fieldId] via `domain_key = FIELD:{id}`.
bool isFieldScopedOptionSet(OptionSet set, String? fieldId) {
  final id = fieldId?.trim() ?? '';
  if (id.isEmpty) return false;
  return set.domainKey.trim().toUpperCase() ==
      '$fieldScopedDomainPrefix:${id.toUpperCase()}';
}

/// One set the picker renders, with the values that match the search.
class PickerSetGroup {
  const PickerSetGroup({required this.set, required this.values});

  final OptionSet set;
  final List<OptionValue> values;
}

/// Active values of [set] matching [query], ordered by [OptionValue.sortOrder].
List<OptionValue> pickerSetValues(OptionSet set, String query) {
  final needle = query.trim().toLowerCase();
  final ordered = [...set.values]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return <OptionValue>[
    for (final value in ordered)
      if (value.status.trim().toUpperCase() == 'ACTIVE' &&
          (needle.isEmpty ||
              value.labelEn.toLowerCase().contains(needle) ||
              value.code.toLowerCase().contains(needle)))
        value,
  ];
}

bool _matches(String haystack, String needle) =>
    haystack.toLowerCase().contains(needle);

/// Sets offered for an issue field, in display order.
///
/// Business families only - the rule the item editor has always applied -
/// plus the current selection even if it no longer qualifies, so the picker
/// never hides what the field already points at. Field-scoped sets for
/// [fieldId] come first, then name order. A set stays when its identity
/// matches (all active values shown) or when any value matches (only those).
List<PickerSetGroup> matchPickerSets(
  Iterable<OptionSet> sets, {
  required String query,
  String? fieldId,
  String selectedCode = '',
}) {
  final needle = query.trim().toLowerCase();
  final groups = <PickerSetGroup>[];
  for (final set in sets) {
    final values = pickerSetValues(set, query);
    final setMatches =
        needle.isEmpty ||
        _matches(set.nameEn, needle) ||
        _matches(set.code, needle) ||
        _matches(set.domainKey, needle);
    if (!set.isChecklistCatalog &&
        set.code != selectedCode &&
        !isFieldScopedOptionSet(set, fieldId)) {
      continue;
    }
    if (!setMatches && values.isEmpty) continue;
    groups.add(
      PickerSetGroup(
        set: set,
        values: setMatches ? pickerSetValues(set, '') : values,
      ),
    );
  }
  groups.sort((a, b) {
    final aField = isFieldScopedOptionSet(a.set, fieldId) ? 0 : 1;
    final bField = isFieldScopedOptionSet(b.set, fieldId) ? 0 : 1;
    if (aField != bField) return aField - bField;
    final byName = a.set.nameEn.toLowerCase().compareTo(
      b.set.nameEn.toLowerCase(),
    );
    return byName != 0 ? byName : a.set.code.compareTo(b.set.code);
  });
  return groups;
}
