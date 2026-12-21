import 'dart:convert';

import 'package:flutter/foundation.dart';

double _num(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

int? _nullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

String _str(dynamic value) => value == null ? '' : value.toString();

/// Tolerant boolean: accepts bool and the strings the server may send.
bool _bool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = _str(value).trim().toLowerCase();
  return text == 'true' || text == '1' || text == 'yes';
}

/// Reads a string field from a JSON metadata blob without throwing.
String _metadataString(String metadataJson, String key) {
  final raw = metadataJson.trim();
  if (raw.isEmpty || raw == '{}') return '';
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return _str(decoded[key]);
    if (decoded is Map) return _str(decoded[key]);
  } on FormatException {
    return '';
  }
  return '';
}

/// Tolerant nullable string: absent, null and empty values become null.
String? _strOrNull(dynamic value) {
  final text = _str(value).trim();
  return text.isEmpty ? null : text;
}

List<String> _strings(dynamic value) =>
    (value as List<dynamic>? ?? const <dynamic>[])
        .map((item) => item.toString())
        .toList(growable: false);

/// Parses a `field -> language -> text` translation map. Non-map values and
/// null text are ignored so partially migrated responses never throw.
Map<String, Map<String, String>> _translationMap(dynamic value) {
  if (value is! Map) return const <String, Map<String, String>>{};
  final result = <String, Map<String, String>>{};
  value.forEach((field, byLanguage) {
    if (field is! String || byLanguage is! Map) return;
    final languages = <String, String>{};
    byLanguage.forEach((language, text) {
      if (language is String && text != null) {
        languages[language] = text.toString();
      }
    });
    if (languages.isNotEmpty) result[field] = languages;
  });
  return result;
}

/// Resolves one field/language value against the plain source field.
///
/// Only the requested language overlay and the source/default text are used.
/// No `en`/`ar` fallback is synthesized here, so a missing translation stays
/// visibly missing instead of silently duplicating the source.
String _valueFor(
  Map<String, Map<String, String>> translations,
  String field,
  String language,
  String source,
) {
  final direct = translations[field]?[language];
  if (direct != null && direct.trim().isNotEmpty) return direct;
  return source;
}

/// Reads a legacy `*En`/`*Ar` pair without making it part of [translations].
String _legacy(dynamic primary, [dynamic secondary]) {
  final first = _str(primary);
  if (first.trim().isNotEmpty) return first;
  return _str(secondary);
}

@immutable
class PlatformCategory {
  const PlatformCategory({
    required this.id,
    required this.code,
    required this.status,
    required this.sortOrder,
    required this.active,
    required this.itemCount,
    this.name = '',
    this.translations = const {},
    this.draft,
    this.organisationId = '',
    String? nameEn,
    String? labelEn,
  }) : _legacyName = nameEn ?? labelEn ?? '';

  final String id;
  final String code;

  /// Plain English source name.
  final String name;

  final String status;
  final int sortOrder;
  final bool active;
  final int itemCount;

  /// C6-01 owning organisation id; empty = platform-global content.
  final String organisationId;

  /// True when a tenant organisation owns this category instead of the platform.
  bool get isTenantOwned => organisationId.trim().isNotEmpty;

  /// `field -> language -> text` overlay. Source text is never duplicated in.
  final Map<String, Map<String, String>> translations;

  /// C1-01 pending revision, when the server reports one. Edits land here
  /// until activation promotes them; the fields above stay the ACTIVE row.
  final PlatformCategoryDraft? draft;

  final String _legacyName;

  /// Legacy getters kept for screens outside the dynamic-language rollout.
  String get nameEn => name.isNotEmpty ? name : _legacyName;

  String get labelEn => nameEn;

  String get displayName => nameEn.isNotEmpty ? nameEn : code;

  String nameFor(String language) {
    final direct = translations['name']?[language];
    if (direct != null && direct.trim().isNotEmpty) return direct;
    return name.isNotEmpty ? name : _legacyName;
  }

  factory PlatformCategory.fromJson(Map<String, dynamic> json) =>
      PlatformCategory(
        id: _str(json['id']),
        code: _str(json['code']).isNotEmpty
            ? _str(json['code'])
            : _str(json['slug']),
        name: _legacy(json['name'], _legacy(json['nameEn'], json['labelEn'])),
        status: _str(json['status']),
        sortOrder: _int(json['sortOrder']),
        active: json['active'] as bool? ?? _str(json['status']) == 'ACTIVE',
        itemCount: _int(json['itemCount']),
        translations: _translationMap(json['translations']),
        draft: json['draft'] is Map<String, dynamic>
            ? PlatformCategoryDraft.fromJson(
                json['draft'] as Map<String, dynamic>,
              )
            : null,
        organisationId: _str(json['organisationId']),
      );

  Map<String, dynamic> toRequestJson() => {
    'code': code,
    'name': nameEn,
    'sortOrder': sortOrder,
    'active': active,
    'status': status,
  };
}

/// C1-01 draft revision of a category: the overlay set that activation will
/// promote onto the ACTIVE row once every live language is reviewed.
class PlatformCategoryDraft {
  const PlatformCategoryDraft({
    required this.id,
    required this.name,
    required this.sortOrder,
    this.versionNo = 0,
    this.translations = const {},
  });

  final String id;
  final String name;
  final int sortOrder;
  final int versionNo;
  final Map<String, Map<String, String>> translations;

  factory PlatformCategoryDraft.fromJson(Map<String, dynamic> json) =>
      PlatformCategoryDraft(
        id: _str(json['id']),
        name: _legacy(json['name'], json['nameEn']),
        sortOrder: _int(json['sortOrder']),
        versionNo: _int(json['versionNo']),
        translations: _translationMap(json['translations']),
      );
}

@immutable
class PlatformItem {
  const PlatformItem({
    required this.id,
    required this.code,
    required this.categoryId,
    required this.categoryLabelEn,
    required this.status,
    required this.currentVersion,
    required this.sampleData,
    required this.updatedAt,
    required this.measurementUnit,
    required this.sensorTool,
    required this.safetyCritical,
    required this.multiPoint,
    required this.maxTyreAgeYears,
    required this.allowFreeTextNote,
    required this.sortOrder,
    required this.guideImageId,
    this.organisationId = '',
    this.label = '',
    this.instruction = '',
    this.standardSpec = '',
    this.translations = const {},
    String? labelEn,
    String? standardSpecEn,
    String? instructionEn,
  }) : _legacyLabel = labelEn ?? '',
       _legacyStandardSpec = standardSpecEn ?? '',
       _legacyInstruction = instructionEn ?? '';

  final String id;
  final String code;
  final String categoryId;
  final String categoryLabelEn;
  final String status;
  final int? currentVersion;

  /// Plain English source fields.
  final String label;
  final String instruction;
  final String standardSpec;

  final bool sampleData;
  final String updatedAt;
  final String measurementUnit;
  final String sensorTool;
  final bool safetyCritical;
  final bool multiPoint;
  final int? maxTyreAgeYears;
  final bool allowFreeTextNote;
  final int sortOrder;
  final String guideImageId;

  /// C6-01 owning organisation id; empty = platform-global content.
  final String organisationId;

  /// True when a tenant organisation owns this item instead of the platform.
  bool get isTenantOwned => organisationId.trim().isNotEmpty;

  /// `field -> language -> text` overlay for `label`, `instruction`,
  /// `standardSpec`. Source text is never duplicated in.
  final Map<String, Map<String, String>> translations;

  final String _legacyLabel;
  final String _legacyStandardSpec;
  final String _legacyInstruction;

  // Legacy getters only for screens that have not migrated to source fields.
  String get labelEn => label.isNotEmpty ? label : _legacyLabel;

  String get standardSpecEn =>
      standardSpec.isNotEmpty ? standardSpec : _legacyStandardSpec;

  String get instructionEn =>
      instruction.isNotEmpty ? instruction : _legacyInstruction;

  String labelFor(String language) =>
      _valueFor(translations, 'label', language, labelEn);

  String instructionFor(String language) =>
      _valueFor(translations, 'instruction', language, instructionEn);

  factory PlatformItem.fromJson(Map<String, dynamic> json) {
    final labelEn = _legacy(json['labelEn']);
    final instructionEn = _legacy(json['instructionEn']);
    final standardSpecEn = _legacy(json['standardSpecEn']);
    return PlatformItem(
      id: _str(json['id']),
      code: _str(json['stableCode']).isNotEmpty
          ? _str(json['stableCode'])
          : _str(json['code']),
      categoryId: _str(json['categoryId']),
      categoryLabelEn: _str(json['categoryLabelEn']),
      status: _str(json['status']),
      currentVersion: json['currentVersion'] == null
          ? null
          : _int(json['currentVersion']),
      label: _str(json['label']).isNotEmpty ? _str(json['label']) : labelEn,
      instruction: _str(json['instruction']).isNotEmpty
          ? _str(json['instruction'])
          : instructionEn,
      standardSpec: _str(json['standardSpec']).isNotEmpty
          ? _str(json['standardSpec'])
          : standardSpecEn,
      sampleData: json['sampleData'] as bool? ?? false,
      updatedAt: _str(json['updatedAt']),
      measurementUnit: _str(json['measurementUnit']),
      sensorTool: _str(json['sensorTool']),
      safetyCritical: json['safetyCritical'] as bool? ?? false,
      multiPoint: json['multiPoint'] as bool? ?? false,
      maxTyreAgeYears: json['maxTyreAgeYears'] == null
          ? null
          : _int(json['maxTyreAgeYears']),
      allowFreeTextNote: json['allowFreeTextNote'] as bool? ?? false,
      sortOrder: _int(json['sortOrder']),
      guideImageId: _str(json['guideImageId']),
      translations: _translationMap(json['translations']),
      organisationId: _str(json['organisationId']),
    );
  }
}

@immutable
class ItemTranslation {
  const ItemTranslation({
    required this.locale,
    required this.label,
    required this.instruction,
  });

  final String locale;
  final String label;
  final String instruction;

  factory ItemTranslation.fromJson(Map<String, dynamic> json) =>
      ItemTranslation(
        locale: _str(json['locale']),
        label: _str(json['label']),
        instruction: _str(json['instruction']),
      );
}

@immutable
class PlatformItemVersion {
  const PlatformItemVersion({
    required this.id,
    required this.versionNo,
    required this.status,
    required this.resultOptions,
    required this.noteRequirement,
    required this.evidenceRequirement,
    required this.minPhotos,
    required this.publishedAt,
    this.translations = const {},
    this.fieldTranslations = const {},
    this.label = '',
    this.instruction = '',
    this.standardSpec = '',
    this.labelEn = '',
    this.instructionEn = '',
    this.rowVersion,
  });

  final String id;
  final int versionNo;
  final String status;
  final List<String> resultOptions;
  final String noteRequirement;
  final String evidenceRequirement;
  final int minPhotos;
  final String publishedAt;

  /// Legacy locale-keyed view kept for screens that still read `['en']`.
  final Map<String, ItemTranslation> translations;

  /// Field-keyed overlay from the current contract (`label`, `instruction`,
  /// `standardSpec`).
  final Map<String, Map<String, String>> fieldTranslations;

  /// Plain English source fields.
  final String label;
  final String instruction;
  final String standardSpec;

  final String labelEn;
  final String instructionEn;

  /// C3-03 optimistic token (`platform_item_versions.version`). Null for
  /// payloads that predate the field; the assembled save then omits the check.
  final int? rowVersion;

  String labelFor(String language) =>
      _valueFor(fieldTranslations, 'label', language, labelEn);

  String instructionFor(String language) =>
      _valueFor(fieldTranslations, 'instruction', language, instructionEn);

  String standardSpecFor(String language) =>
      _valueFor(fieldTranslations, 'standardSpec', language, standardSpec);

  static const Set<String> _fieldKeys = {
    'label',
    'instruction',
    'standardSpec',
  };

  factory PlatformItemVersion.fromJson(Map<String, dynamic> json) {
    final labelEn = _str(json['labelEn']);
    final instructionEn = _str(json['instructionEn']);
    final sourceLabel = _str(json['label']).isNotEmpty
        ? _str(json['label'])
        : labelEn;
    final sourceInstruction = _str(json['instruction']).isNotEmpty
        ? _str(json['instruction'])
        : instructionEn;
    final sourceStandardSpec = _str(json['standardSpec']);
    final fields = <String, Map<String, String>>{};
    final raw = json['translations'];
    if (raw is Map && raw.isNotEmpty) {
      final fieldKeyed =
          raw.values.every((value) => value is Map) &&
          raw.keys.every((key) => _fieldKeys.contains(key.toString()));
      if (fieldKeyed) {
        _translationMap(raw).forEach((field, byLanguage) {
          fields[field] = Map<String, String>.from(byLanguage);
        });
      } else {
        // Legacy locale-keyed payloads are still understood when reading, but
        // never written back as if they were the current contract.
        raw.forEach((locale, value) {
          if (value is! Map) return;
          final map = Map<String, dynamic>.from(value);
          final label = _str(map['label']);
          final instruction = _str(map['instruction']);
          if (label.trim().isNotEmpty) {
            fields.putIfAbsent(
              'label',
              () => <String, String>{},
            )[locale.toString()] = label;
          }
          if (instruction.trim().isNotEmpty) {
            fields.putIfAbsent(
              'instruction',
              () => <String, String>{},
            )[locale.toString()] = instruction;
          }
        });
      }
    }

    final locales = <String>{
      for (final byLanguage in fields.values) ...byLanguage.keys,
    };
    final translations = <String, ItemTranslation>{};
    for (final locale in locales) {
      translations[locale] = ItemTranslation(
        locale: locale,
        label: fields['label']?[locale] ?? '',
        instruction: fields['instruction']?[locale] ?? '',
      );
    }

    return PlatformItemVersion(
      id: _str(json['id']),
      versionNo: _int(json['versionNo']),
      status: _str(json['status']),
      resultOptions: _strings(json['resultOptions']),
      noteRequirement: _str(json['noteRequirement']),
      evidenceRequirement: _str(json['evidenceRequirement']),
      minPhotos: _int(json['minPhotos']),
      publishedAt: _str(json['publishedAt']),
      translations: translations,
      fieldTranslations: fields,
      label: sourceLabel,
      instruction: sourceInstruction,
      standardSpec: sourceStandardSpec,
      labelEn: sourceLabel,
      instructionEn: sourceInstruction,
      rowVersion: json['rowVersion'] == null ? null : _int(json['rowVersion']),
    );
  }
}

@immutable
class PlatformItemDetail {
  const PlatformItemDetail({required this.item, required this.versions});

  final PlatformItem item;
  final List<PlatformItemVersion> versions;

  PlatformItemVersion? get draftVersion {
    for (final version in versions) {
      if (version.status == 'DRAFT') return version;
    }
    return null;
  }

  PlatformItemVersion? get publishedVersion {
    for (final version in versions) {
      if (version.status == 'PUBLISHED') return version;
    }
    return versions.isEmpty ? null : versions.first;
  }

  factory PlatformItemDetail.fromJson(Map<String, dynamic> json) =>
      PlatformItemDetail(
        item: PlatformItem.fromJson(json['item'] as Map<String, dynamic>),
        versions: (json['versions'] as List<dynamic>? ?? const [])
            .map((e) => PlatformItemVersion.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      );
}

@immutable
class ItemMetadata {
  const ItemMetadata({
    required this.itemId,
    required this.measurementUnit,
    required this.sensorTool,
    required this.safetyCritical,
    required this.multiPoint,
    required this.maxTyreAgeYears,
    required this.allowFreeTextNote,
    required this.sortOrder,
    required this.guideImageId,
    this.standardSpec = '',
    String? standardSpecEn,
    this.multiPointLabels = const <String>[],
  }) : _legacyStandardSpec = standardSpecEn ?? '';

  final String itemId;
  final String measurementUnit;
  final String sensorTool;

  /// Plain English source specification.
  final String standardSpec;

  final bool safetyCritical;
  final bool multiPoint;
  final int? maxTyreAgeYears;
  final bool allowFreeTextNote;
  final int sortOrder;
  final String guideImageId;

  /// REC-05: ordered measurement-point labels; empty = server default.
  final List<String> multiPointLabels;

  final String _legacyStandardSpec;

  String get standardSpecEn =>
      standardSpec.isNotEmpty ? standardSpec : _legacyStandardSpec;

  /// The labels the technician will see: configured list or the default.
  List<String> get effectiveMultiPointLabels =>
      multiPointLabels.isEmpty ? defaultMultiPointLabels : multiPointLabels;

  ItemMetadata withMultiPointLabels(List<String> labels) => ItemMetadata(
    itemId: itemId,
    measurementUnit: measurementUnit,
    sensorTool: sensorTool,
    standardSpec: standardSpec,
    standardSpecEn: standardSpecEn,
    safetyCritical: safetyCritical,
    multiPoint: multiPoint,
    maxTyreAgeYears: maxTyreAgeYears,
    allowFreeTextNote: allowFreeTextNote,
    sortOrder: sortOrder,
    guideImageId: guideImageId,
    multiPointLabels: labels,
  );

  factory ItemMetadata.fromJson(Map<String, dynamic> json) => ItemMetadata(
    itemId: _str(json['itemId']),
    measurementUnit: _str(json['measurementUnit']),
    sensorTool: _str(json['sensorTool']),
    standardSpec: _str(json['standardSpec']).isNotEmpty
        ? _str(json['standardSpec'])
        : _str(json['standardSpecEn']),
    safetyCritical: json['safetyCritical'] as bool? ?? false,
    multiPoint: json['multiPoint'] as bool? ?? false,
    maxTyreAgeYears: json['maxTyreAgeYears'] == null
        ? null
        : _int(json['maxTyreAgeYears']),
    allowFreeTextNote: json['allowFreeTextNote'] as bool? ?? false,
    sortOrder: _int(json['sortOrder']),
    guideImageId: _str(json['guideImageId']),
    multiPointLabels: (json['multiPointLabels'] as List<dynamic>? ?? const [])
        .map((value) => value.toString())
        .toList(growable: false),
  );

  Map<String, dynamic> toJson() => {
    'measurementUnit': measurementUnit,
    'sensorTool': sensorTool,
    'standardSpec': standardSpec,
    'standardSpecEn': standardSpecEn,
    'safetyCritical': safetyCritical,
    'multiPoint': multiPoint,
    'maxTyreAgeYears': maxTyreAgeYears,
    'allowFreeTextNote': allowFreeTextNote,
    'sortOrder': sortOrder,
    'guideImageId': guideImageId.trim().isEmpty ? null : guideImageId.trim(),
    if (multiPointLabels.isNotEmpty) 'multiPointLabels': multiPointLabels,
  };
}

/// REC-05: the server's fallback when an item has no configured point labels.
const List<String> defaultMultiPointLabels = <String>['FL', 'FR', 'RL', 'RR'];

/// Optional positive seconds from a text field; null when empty or invalid.
int? evidenceDurationSeconds(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final parsed = int.tryParse(trimmed);
  return parsed != null && parsed > 0 ? parsed : null;
}

/// True when a non-empty duration is not positive, or when both are set and
/// the minimum is not strictly less than the maximum.
bool evidenceDurationsInvalid(String minRaw, String maxRaw) {
  final minText = minRaw.trim();
  final maxText = maxRaw.trim();
  final min = evidenceDurationSeconds(minText);
  final max = evidenceDurationSeconds(maxText);
  if (minText.isNotEmpty && min == null) return true;
  if (maxText.isNotEmpty && max == null) return true;
  return min != null && max != null && min >= max;
}

@immutable
class EvidenceRule {
  const EvidenceRule({
    required this.resultCode,
    required this.minPhotos,
    required this.minVideos,
    required this.minNotesChars,
    required this.requiredEvidenceType,
    this.minDurationSeconds,
    this.maxDurationSeconds,
  });

  final String resultCode;
  final int minPhotos;
  final int minVideos;
  final int minNotesChars;
  final String requiredEvidenceType;

  /// Optional video duration window, in seconds. Null means unbounded.
  final int? minDurationSeconds;
  final int? maxDurationSeconds;

  factory EvidenceRule.fromJson(Map<String, dynamic> json) => EvidenceRule(
    resultCode: _str(json['resultCode']),
    minPhotos: _int(json['minPhotos']),
    minVideos: _int(json['minVideos']),
    minNotesChars: _int(json['minNotesChars']),
    requiredEvidenceType: _str(json['requiredEvidenceType']),
    minDurationSeconds: _nullableInt(json['minDurationSeconds']),
    maxDurationSeconds: _nullableInt(json['maxDurationSeconds']),
  );

  Map<String, dynamic> toJson() => {
    'resultCode': resultCode,
    'minPhotos': minPhotos,
    'minVideos': minVideos,
    'minNotesChars': minNotesChars,
    'requiredEvidenceType': requiredEvidenceType.isEmpty
        ? null
        : requiredEvidenceType,
    'minDurationSeconds': minDurationSeconds,
    'maxDurationSeconds': maxDurationSeconds,
  };
}

@immutable
class MeasurementBand {
  const MeasurementBand({
    required this.fieldCode,
    required this.unitCode,
    required this.direction,
    required this.minValue,
    required this.maxValue,
    required this.resultCode,
    required this.sortOrder,
    this.label = '',
    this.translations = const {},
    String? labelEn,
  }) : _legacyLabel = labelEn ?? '';

  final String fieldCode;
  final String unitCode;
  final String direction;
  final double minValue;
  final double maxValue;
  final String resultCode;

  /// Plain English source label.
  final String label;

  final int sortOrder;
  final Map<String, Map<String, String>> translations;

  final String _legacyLabel;

  String get labelEn => label.isNotEmpty ? label : _legacyLabel;

  String labelFor(String language) =>
      _valueFor(translations, 'label', language, labelEn);

  factory MeasurementBand.fromJson(Map<String, dynamic> json) =>
      MeasurementBand(
        fieldCode: _str(json['fieldCode']),
        unitCode: _str(json['unitCode']),
        direction: _str(json['direction']),
        minValue: _num(json['minValue']),
        maxValue: _num(json['maxValue']),
        resultCode: _str(json['resultCode']),
        label: _legacy(json['label'], json['labelEn']),
        sortOrder: _int(json['sortOrder']),
        translations: _translationMap(json['translations']),
      );

  Map<String, dynamic> toJson() => {
    'fieldCode': fieldCode,
    'unitCode': unitCode,
    'direction': direction,
    'minValue': minValue,
    'maxValue': maxValue,
    'resultCode': resultCode,
    'label': labelEn,
    'labelEn': labelEn,
    'sortOrder': sortOrder,
  };
}

@immutable
class IssueField {
  const IssueField({
    this.id,
    required this.fieldCode,
    this.fieldRole = '',
    required this.inputType,
    required this.optionSetCode,
    required this.unitSetCode,
    required this.required,
    required this.requiredForStatuses,
    required this.minValue,
    required this.maxValue,
    required this.decimalPlaces,
    required this.dependsOnFieldCode,
    required this.dependsOnValueCode,
    required this.allowMultiple,
    required this.allowFreeText,
    required this.sortOrder,
    required this.allowedValues,
    this.label = '',
    this.translations = const {},
    String? labelEn,
  }) : _legacyLabel = labelEn ?? '';

  final String? id;
  final String fieldCode;

  /// C4-01 semantic role metadata (null/empty = no role, legacy code fallback).
  final String fieldRole;

  /// Plain English source label.
  final String label;

  final Map<String, Map<String, String>> translations;
  final String inputType;
  final String optionSetCode;
  final String unitSetCode;
  final bool required;
  final List<String> requiredForStatuses;
  final double? minValue;
  final double? maxValue;
  final int decimalPlaces;
  final String dependsOnFieldCode;
  final String dependsOnValueCode;
  final bool allowMultiple;
  final bool allowFreeText;
  final int sortOrder;
  final List<String> allowedValues;

  final String _legacyLabel;

  String get labelEn => label.isNotEmpty ? label : _legacyLabel;

  String labelFor(String language) =>
      _valueFor(translations, 'label', language, labelEn);

  factory IssueField.fromJson(Map<String, dynamic> json) => IssueField(
    id: json['id'] == null ? null : _str(json['id']),
    fieldCode: _str(json['fieldCode']),
    fieldRole: _str(json['fieldRole']),
    label: _legacy(json['label'], json['labelEn']),
    inputType: _str(json['inputType']),
    optionSetCode: _str(json['optionSetCode']),
    unitSetCode: _str(json['unitSetCode']),
    required: json['required'] as bool? ?? false,
    requiredForStatuses: _strings(json['requiredForStatuses']),
    minValue: json['minValue'] == null ? null : _num(json['minValue']),
    maxValue: json['maxValue'] == null ? null : _num(json['maxValue']),
    decimalPlaces: _int(json['decimalPlaces']),
    dependsOnFieldCode: _str(json['dependsOnFieldCode']),
    dependsOnValueCode: _str(json['dependsOnValueCode']),
    allowMultiple: json['allowMultiple'] as bool? ?? false,
    allowFreeText: json['allowFreeText'] as bool? ?? false,
    sortOrder: _int(json['sortOrder']),
    allowedValues: _strings(json['allowedValues']),
    translations: _translationMap(json['translations']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fieldCode': fieldCode,
    'fieldRole': fieldRole.isEmpty ? null : fieldRole,
    'label': labelEn,
    'labelEn': labelEn,
    'inputType': inputType,
    'optionSetCode': optionSetCode.isEmpty ? null : optionSetCode,
    'unitSetCode': unitSetCode.isEmpty ? null : unitSetCode,
    'required': required,
    'requiredForStatuses': requiredForStatuses,
    'minValue': minValue,
    'maxValue': maxValue,
    'decimalPlaces': decimalPlaces,
    'dependsOnFieldCode': dependsOnFieldCode.isEmpty
        ? null
        : dependsOnFieldCode,
    'dependsOnValueCode': dependsOnValueCode.isEmpty
        ? null
        : dependsOnValueCode,
    'allowMultiple': allowMultiple,
    'allowFreeText': allowFreeText,
    'sortOrder': sortOrder,
    'allowedValues': allowedValues,
  };
}

@immutable
class ItemConfig {
  const ItemConfig({
    required this.metadata,
    required this.evidenceRules,
    required this.issueFields,
    required this.measurementBands,
  });

  final ItemMetadata metadata;
  final List<EvidenceRule> evidenceRules;
  final List<IssueField> issueFields;
  final List<MeasurementBand> measurementBands;

  factory ItemConfig.fromJson(Map<String, dynamic> json) => ItemConfig(
    metadata: ItemMetadata.fromJson(
      json['metadata'] as Map<String, dynamic>? ?? const {},
    ),
    evidenceRules: (json['evidenceRules'] as List<dynamic>? ?? const [])
        .map((e) => EvidenceRule.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    issueFields: (json['issueFields'] as List<dynamic>? ?? const [])
        .map((e) => IssueField.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    measurementBands: (json['measurementBands'] as List<dynamic>? ?? const [])
        .map((e) => MeasurementBand.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

/// C3-03: response of the assembled draft save - the persisted config plus
/// the optimistic token to send on the NEXT save of the same draft.
@immutable
class AssembledSaveResult {
  const AssembledSaveResult({required this.config, required this.rowVersion});

  final ItemConfig config;
  final int rowVersion;

  factory AssembledSaveResult.fromJson(Map<String, dynamic> json) =>
      AssembledSaveResult(
        config: ItemConfig.fromJson(
          json['config'] as Map<String, dynamic>? ?? const {},
        ),
        rowVersion: _int(json['rowVersion']),
      );
}

@immutable
class OptionValue {
  const OptionValue({
    required this.id,
    required this.code,
    required this.status,
    required this.sortOrder,
    required this.metadataJson,
    this.label = '',
    this.translations = const {},
    this.labelKey,
    this.tone = '',
    this.icon = '',
    String? labelEn,
  }) : _legacyLabel = labelEn ?? '';

  final String id;
  final String code;

  /// Plain English source label.
  final String label;

  final String status;
  final int sortOrder;
  final String metadataJson;
  final Map<String, Map<String, String>> translations;

  /// Backend UI-message key for the label, or null when the server has none.
  final String? labelKey;

  /// Optional served presentation hints for status-like values.
  final String tone;
  final String icon;

  final String _legacyLabel;

  String get labelEn => label.isNotEmpty ? label : _legacyLabel;

  String labelFor(String language) =>
      _valueFor(translations, 'label', language, labelEn);

  factory OptionValue.fromJson(Map<String, dynamic> json) {
    final metadataJson = _str(json['metadataJson']);
    final tone = _str(json['tone']);
    final icon = _str(json['icon']);
    return OptionValue(
      id: _str(json['id']),
      code: _str(json['code']),
      label: _legacy(json['label'], json['labelEn']),
      status: _str(json['status']),
      sortOrder: _int(json['sortOrder']),
      metadataJson: metadataJson,
      translations: _translationMap(json['translations']),
      labelKey: _strOrNull(json['labelKey']),
      tone: tone.isNotEmpty ? tone : _metadataString(metadataJson, 'tone'),
      icon: icon.isNotEmpty ? icon : _metadataString(metadataJson, 'icon'),
    );
  }
}

/// The taxonomy family a set belongs to.
enum OptionSetKind {
  checklist('CHECKLIST'),
  status('STATUS'),
  enumeration('ENUM');

  const OptionSetKind(this.wireName);

  final String wireName;

  /// Legacy master option sets carry no kind; they are checklist choices.
  static OptionSetKind parse(dynamic raw) {
    final normalized = _str(raw).trim().toUpperCase();
    for (final kind in values) {
      if (kind.wireName == normalized) return kind;
    }
    return OptionSetKind.checklist;
  }
}

/// O1-01: server-computed write capabilities for one set and caller.
///
/// The UI renders only allowed actions; it keeps no lock list of its own.
/// [lockedReason] is one of BACKEND_DEFINED, CODES_LOCKED or READ_ONLY_ROLE.
@immutable
class OptionSetCapabilities {
  const OptionSetCapabilities({
    this.canCreate = false,
    this.canEdit = false,
    this.canRetire = false,
    this.canAddValue = false,
    this.canEditValue = false,
    this.canRetireValue = false,
    this.canReorderValues = false,
    this.canDuplicate = false,
    this.lockedReason = '',
  });

  /// Conservative default for payloads that predate the capabilities field.
  static const OptionSetCapabilities none = OptionSetCapabilities();

  final bool canCreate;
  final bool canEdit;
  final bool canRetire;
  final bool canAddValue;
  final bool canEditValue;
  final bool canRetireValue;
  final bool canReorderValues;
  final bool canDuplicate;
  final String lockedReason;

  bool get isLocked => lockedReason.isNotEmpty;

  factory OptionSetCapabilities.fromJson(Map<String, dynamic> json) =>
      OptionSetCapabilities(
        canCreate: _bool(json['canCreate']),
        canEdit: _bool(json['canEdit']),
        canRetire: _bool(json['canRetire']),
        canAddValue: _bool(json['canAddValue']),
        canEditValue: _bool(json['canEditValue']),
        canRetireValue: _bool(json['canRetireValue']),
        canReorderValues: _bool(json['canReorderValues']),
        canDuplicate: _bool(json['canDuplicate']),
        lockedReason: _str(json['lockedReason']),
      );
}

@immutable
class OptionSet {
  const OptionSet({
    required this.id,
    required this.code,
    required this.status,
    required this.sortOrder,
    required this.values,
    this.name = '',
    this.translations = const {},
    this.kind = OptionSetKind.checklist,
    this.domainKey = '',
    this.codeLocked = false,
    this.valuesCount = 0,
    this.capabilities = OptionSetCapabilities.none,
    this.organisationId = '',
    String? nameEn,
  }) : _legacyName = nameEn ?? '';

  final String id;
  final String code;

  /// Plain English source name.
  final String name;

  final String status;
  final int sortOrder;
  final List<OptionValue> values;
  final Map<String, Map<String, String>> translations;

  /// Taxonomy family served by the merged option-set endpoint.
  final OptionSetKind kind;

  /// Legacy reference domain served for this set, when migrated.
  final String domainKey;

  /// True when the backend fixes value codes (no add, no retire).
  final bool codeLocked;

  /// Number of values reported by the catalogue summary.
  final int valuesCount;

  /// O1-01 write capabilities for this set and the signed-in caller.
  final OptionSetCapabilities capabilities;

  /// O5-01 owning organisation id; empty = platform-global set.
  final String organisationId;

  /// True when a tenant organisation owns this set instead of the platform.
  bool get isTenantOwned => organisationId.trim().isNotEmpty;

  final String _legacyName;

  String get nameEn => name.isNotEmpty ? name : _legacyName;

  String nameFor(String language) {
    final direct = translations['name']?[language];
    if (direct != null && direct.trim().isNotEmpty) return direct;
    return nameEn;
  }

  /// Membership in the Checklist tab: editable choices only.
  bool get isChecklistCatalog => kind == OptionSetKind.checklist && !codeLocked;

  /// Best-known value count (embedded rows win when the API sends them).
  int get effectiveValuesCount =>
      values.isNotEmpty ? values.length : valuesCount;

  factory OptionSet.fromJson(Map<String, dynamic> json) => OptionSet(
    id: _str(json['id']),
    code: _str(json['code']),
    name: _legacy(json['name'], json['nameEn']),
    status: _str(json['status']),
    sortOrder: _int(json['sortOrder']),
    values: (json['values'] as List<dynamic>? ?? const [])
        .map((e) => OptionValue.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
    translations: _translationMap(json['translations']),
    kind: OptionSetKind.parse(json['setKind']),
    domainKey: _str(json['domainKey']),
    codeLocked: _bool(json['codeLocked']),
    valuesCount: _int(json['valuesCount']),
    capabilities: json['capabilities'] is Map<String, dynamic>
        ? OptionSetCapabilities.fromJson(
            json['capabilities'] as Map<String, dynamic>,
          )
        : OptionSetCapabilities.none,
    organisationId: _str(json['organisationId']),
  );
}

@immutable
class SeedResult {
  const SeedResult({
    required this.created,
    required this.skipped,
    required this.errors,
  });

  final int created;
  final int skipped;
  final List<String> errors;

  factory SeedResult.fromJson(Map<String, dynamic> json) => SeedResult(
    created: _int(json['created']),
    skipped: _int(json['skipped']),
    errors: _strings(json['errors']),
  );
}

@immutable
class HealthCheck {
  const HealthCheck({
    required this.code,
    required this.severity,
    required this.messageEn,
    required this.messageAr,
    required this.affected,
    required this.references,
    this.messageKey = '',
    this.labelKey = '',
    this.descriptionKey = '',
    this.tone = '',
    this.status = '',
    this.entityType = '',
  });

  final String code;
  final String severity;
  final String messageEn;
  final String messageAr;
  final String messageKey;
  final int affected;
  final List<String> references;

  /// Backend-owned label/description keys and tone token.
  final String labelKey;
  final String descriptionKey;
  final String tone;

  /// Backend status token (OK / WARNING / ERROR); mirrors [severity].
  final String status;

  /// Optional entity type token (`ITEM`, `OPTION_SET`, `TEMPLATE`, etc.).
  final String entityType;

  bool get ok => severity == 'OK';

  String get resolvedEntityType {
    final explicit = entityType.trim().toUpperCase();
    if (explicit.isNotEmpty) return explicit;
    final upper = code.trim().toUpperCase();
    if (upper.contains('TEMPLATE')) return 'TEMPLATE';
    if (upper.contains('OPTION')) return 'OPTION_SET';
    if (upper.contains('LANGUAGE') || upper.contains('TRANSLATION')) {
      return 'LANGUAGE';
    }
    if (upper.contains('DOCUMENT')) return 'DOCUMENT_TYPE';
    if (upper.contains('CATEGORY')) return 'CATEGORY';
    if (upper.contains('ITEM') ||
        upper.contains('MEASUREMENT') ||
        upper.contains('SAFETY_EVIDENCE')) {
      return 'ITEM';
    }
    return '';
  }

  factory HealthCheck.fromJson(Map<String, dynamic> json) => HealthCheck(
    code: _str(json['code']),
    severity: _str(json['severity']),
    messageEn: _str(json['messageEn']),
    messageAr: _str(json['messageAr']),
    messageKey: _str(json['messageKey']),
    affected: _int(json['affected']),
    references: _strings(json['references']),
    labelKey: _str(json['labelKey']),
    descriptionKey: _str(json['descriptionKey']),
    tone: _str(json['tone']),
    status: _str(json['status']),
    entityType: _str(json['entityType']),
  );
}

@immutable
class ConfigHealth {
  const ConfigHealth({required this.healthy, required this.checks});

  final bool healthy;
  final List<HealthCheck> checks;

  factory ConfigHealth.fromJson(Map<String, dynamic> json) => ConfigHealth(
    healthy: json['healthy'] as bool? ?? false,
    checks: (json['checks'] as List<dynamic>? ?? const [])
        .map((e) => HealthCheck.fromJson(e as Map<String, dynamic>))
        .toList(growable: false),
  );
}

@immutable
class ImpactAnalysis {
  const ImpactAnalysis({
    required this.entityType,
    required this.entityId,
    required this.blocked,
    required this.affectedTemplates,
    required this.affectedItems,
    required this.affectedJobs,
    required this.templateCodes,
    required this.itemCodes,
    required this.messageEn,
    required this.messageAr,
  });

  final String entityType;
  final String entityId;
  final bool blocked;
  final int affectedTemplates;
  final int affectedItems;
  final int affectedJobs;
  final List<String> templateCodes;
  final List<String> itemCodes;
  final String messageEn;
  final String messageAr;

  factory ImpactAnalysis.fromJson(Map<String, dynamic> json) => ImpactAnalysis(
    entityType: _str(json['entityType']),
    entityId: _str(json['entityId']),
    blocked: json['blocked'] as bool? ?? false,
    affectedTemplates: _int(json['affectedTemplates']),
    affectedItems: _int(json['affectedItems']),
    affectedJobs: _int(json['affectedJobs']),
    templateCodes: _strings(json['templateCodes']),
    itemCodes: _strings(json['itemCodes']),
    messageEn: _str(json['messageEn']),
    messageAr: _str(json['messageAr']),
  );
}

@immutable
class PlatformLanguage {
  const PlatformLanguage({
    required this.code,
    required this.nativeName,
    required this.direction,
    required this.active,
    required this.isDefault,
    required this.sortOrder,
    this.status = 'LIVE',
  });

  final String code;
  final String nativeName;
  final String direction;
  final bool active;
  final bool isDefault;
  final int sortOrder;

  /// Registry status. Manifest languages are synchronized as LIVE.
  final String status;

  bool get isLive => status == 'LIVE';
  bool get isRetired => status == 'RETIRED';
  bool get isInSetup =>
      status == 'DRAFT' || status == 'TRANSLATING' || status == 'REVIEW';

  /// Native name is the display name; the code is the only fallback.
  String get displayName => nativeName.isNotEmpty ? nativeName : code;

  factory PlatformLanguage.fromJson(Map<String, dynamic> json) =>
      PlatformLanguage(
        code: _str(json['code']),
        nativeName: _str(json['nativeName']),
        direction: _str(json['direction']),
        active: json['active'] as bool? ?? true,
        isDefault: _flag(json['default'] ?? json['isDefault']),
        sortOrder: _int(json['sortOrder']),
        status: _str(json['status']).isEmpty ? 'LIVE' : _str(json['status']),
      );
}

@immutable
class MeLanguage {
  const MeLanguage({
    required this.language,
    required this.direction,
    required this.fallback,
    this.allowedLanguages = const <String>[],
    this.defaultLanguage = 'en',
  });

  final String language;
  final String direction;
  final String fallback;

  /// L4-01 additive: organisation language subset (empty = all platform
  /// languages, e.g. a platform admin) and organisation default.
  final List<String> allowedLanguages;
  final String defaultLanguage;

  factory MeLanguage.fromJson(Map<String, dynamic> json) {
    final fallback = _str(json['fallback']);
    final defaultLanguage = _str(json['defaultLanguage']);
    return MeLanguage(
      language: _str(json['language']),
      direction: _str(json['direction']),
      fallback: fallback,
      allowedLanguages:
          (json['allowedLanguages'] as List<dynamic>? ?? <dynamic>[])
              .map((value) => value.toString())
              .toList(growable: false),
      defaultLanguage: defaultLanguage.isNotEmpty
          ? defaultLanguage
          : (fallback.isNotEmpty ? fallback : 'en'),
    );
  }
}

@immutable
class ConfigRelease {
  const ConfigRelease({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.versionId,
    required this.status,
    required this.effectiveFrom,
    required this.notes,
    required this.createdBy,
    required this.approvedBy,
    required this.approvedAt,
    required this.createdAt,
  });

  final String id;
  final String entityType;
  final String entityId;
  final String versionId;
  final String status;
  final String effectiveFrom;
  final String notes;
  final String createdBy;
  final String approvedBy;
  final String approvedAt;
  final String createdAt;

  factory ConfigRelease.fromJson(Map<String, dynamic> json) => ConfigRelease(
    id: _str(json['id']),
    entityType: _str(json['entityType']),
    entityId: _str(json['entityId']),
    versionId: _str(json['versionId']),
    status: _str(json['status']),
    effectiveFrom: _str(json['effectiveFrom']),
    notes: _str(json['notes']),
    createdBy: _str(json['createdBy']),
    approvedBy: _str(json['approvedBy']),
    approvedAt: _str(json['approvedAt']),
    createdAt: _str(json['createdAt']),
  );
}

// ------------------------------------------------------------------- overview
// Read-only Platform Admin dashboard aggregation served by
// `GET /api/v1/platform/overview`. Every field is optional with a 0/empty
// fallback so the UI stays useful while the backend is still being built.

bool _flag(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }
  return false;
}

Map<String, dynamic> _safeMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<dynamic> _safeList(dynamic value) =>
    value is List<dynamic> ? value : const <dynamic>[];

int _countOrLength(dynamic value) {
  if (value is List) return value.length;
  return _int(value);
}

/// Parses `{label: count}` maps as well as `[{label,status,month: ...,`
/// `count,value,total: ...}]` entry lists into an ordered count map.
Map<String, int> _countMap(dynamic value) {
  final counts = <String, int>{};
  if (value is Map) {
    value.forEach((key, item) {
      if (item is num) {
        counts[key.toString()] = item.toInt();
      } else if (item is Map) {
        final map = _safeMap(item);
        final label = _str(map['label']).isNotEmpty
            ? _str(map['label'])
            : key.toString();
        counts[label] = _int(map['count'] ?? map['value'] ?? map['total']);
      }
    });
    return counts;
  }
  for (final entry in _safeList(value)) {
    final map = _safeMap(entry);
    if (map.isEmpty) continue;
    final label = _str(map['label']).isNotEmpty
        ? _str(map['label'])
        : _str(map['status']).isNotEmpty
        ? _str(map['status'])
        : _str(map['month']).isNotEmpty
        ? _str(map['month'])
        : _str(map['name']);
    if (label.isEmpty) continue;
    counts[label] = _int(map['count'] ?? map['value'] ?? map['total']);
  }
  return counts;
}

@immutable
class OverviewWorkshops {
  const OverviewWorkshops({required this.total, required this.active});

  final int total;
  final int active;

  factory OverviewWorkshops.fromJson(Map<String, dynamic> json) =>
      OverviewWorkshops(
        total: _countOrLength(json['total']),
        active: _countOrLength(json['active']),
      );
}

@immutable
class OverviewStaff {
  const OverviewStaff({required this.technicians, required this.admins});

  final int technicians;
  final int admins;

  factory OverviewStaff.fromJson(Map<String, dynamic> json) => OverviewStaff(
    technicians: _countOrLength(json['technicians']),
    admins: _countOrLength(json['admins']),
  );
}

@immutable
class OverviewJobs {
  const OverviewJobs({
    required this.active,
    required this.pendingReview,
    required this.byStatus,
  });

  final int active;
  final int pendingReview;
  final Map<String, int> byStatus;

  factory OverviewJobs.fromJson(Map<String, dynamic> json) => OverviewJobs(
    active: _countOrLength(json['active']),
    pendingReview: _countOrLength(
      json['pendingReview'] ?? json['pending_review'],
    ),
    byStatus: _countMap(
      json['byStatus'] ?? json['by_status'] ?? json['statusBreakdown'],
    ),
  );
}

@immutable
class OverviewReports {
  const OverviewReports({required this.published, required this.byMonth});

  final int published;
  final Map<String, int> byMonth;

  factory OverviewReports.fromJson(Map<String, dynamic> json) =>
      OverviewReports(
        published: _countOrLength(json['published']),
        byMonth: _countMap(
          json['byMonth'] ?? json['by_month'] ?? json['monthly'],
        ),
      );
}

@immutable
class OverviewChecklist {
  const OverviewChecklist({
    required this.categories,
    required this.items,
    required this.templates,
    required this.healthy,
    required this.issues,
  });

  final int categories;
  final int items;
  final int templates;
  final bool healthy;
  final int issues;

  factory OverviewChecklist.fromJson(Map<String, dynamic> json) {
    final issues = _countOrLength(json['issues']);
    return OverviewChecklist(
      categories: _countOrLength(json['categories']),
      items: _countOrLength(json['items']),
      templates: _countOrLength(json['templates']),
      healthy: json.containsKey('healthy')
          ? _flag(json['healthy'])
          : issues == 0,
      issues: issues,
    );
  }
}

@immutable
class OverviewLanguages {
  const OverviewLanguages({required this.live, required this.translating});

  final int live;
  final int translating;

  factory OverviewLanguages.fromJson(Map<String, dynamic> json) =>
      OverviewLanguages(
        live: _countOrLength(json['live']),
        translating: _countOrLength(json['translating']),
      );
}

@immutable
class OverviewActivityEntry {
  const OverviewActivityEntry({
    required this.id,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.actor,
    required this.occurredAt,
  });

  final String id;
  final String action;
  final String entityType;
  final String entityId;
  final String actor;
  final String occurredAt;

  factory OverviewActivityEntry.fromJson(Map<String, dynamic> json) =>
      OverviewActivityEntry(
        id: _str(json['id']),
        action: _str(json['action']),
        entityType: _str(json['entityType']),
        entityId: _str(json['entityId']),
        actor: _str(json['actor']).isNotEmpty
            ? _str(json['actor'])
            : _str(json['actorRole']),
        occurredAt: _str(json['occurredAt']).isNotEmpty
            ? _str(json['occurredAt'])
            : _str(json['at']).isNotEmpty
            ? _str(json['at'])
            : _str(json['timestamp']),
      );
}

@immutable
class OverviewAlert {
  const OverviewAlert({
    required this.severity,
    required this.title,
    required this.body,
    required this.route,
    this.titleKey = '',
    this.bodyKey = '',
    this.args = const {},
  });

  final String severity;
  final String title;
  final String body;
  final String route;
  final String titleKey;
  final String bodyKey;
  final Map<String, dynamic> args;

  factory OverviewAlert.fromJson(Map<String, dynamic> json) => OverviewAlert(
    severity: _str(json['severity']),
    title: _str(json['title']),
    body: _str(json['body']),
    route: _str(json['route']).isNotEmpty
        ? _str(json['route'])
        : _str(json['link']).isNotEmpty
        ? _str(json['link'])
        : _str(json['path']),
    titleKey: _str(json['titleKey'] ?? json['title_key']),
    bodyKey: _str(json['bodyKey'] ?? json['body_key']),
    args: _safeMap(json['args']),
  );
}

/// One server-formatted KPI card from `/platform/overview`.
///
/// [value] is already formatted by the server (grouping included); the client
/// must not recompute or re-round it.
@immutable
class OverviewMetricCard {
  const OverviewMetricCard({
    required this.code,
    required this.labelKey,
    required this.value,
    this.captionKey = '',
    this.tone = 'neutral',
    this.order = 0,
  });

  final String code;
  final String labelKey;
  final String value;
  final String captionKey;
  final String tone;
  final int order;

  factory OverviewMetricCard.fromJson(Map<String, dynamic> json) =>
      OverviewMetricCard(
        code: _str(json['code']),
        labelKey: _str(json['labelKey']),
        value: _str(json['value']),
        captionKey: _str(json['captionKey']),
        tone: _str(json['tone']),
        order: _int(json['order']),
      );
}

/// One backend-localized dashboard alert.
@immutable
class OverviewLocalizedAlert {
  const OverviewLocalizedAlert({
    required this.code,
    required this.severity,
    this.order = 0,
    this.titleKey = '',
    this.bodyKey = '',
    this.args = const <String, String>{},
    this.actionLabelKey = '',
    this.actionRoute = '',
  });

  final String code;
  final String severity;
  final int order;
  final String titleKey;
  final String bodyKey;
  final Map<String, String> args;
  final String actionLabelKey;
  final String actionRoute;

  factory OverviewLocalizedAlert.fromJson(Map<String, dynamic> json) {
    final action = _safeMap(json['action']);
    final rawArgs = _safeMap(json['args']);
    return OverviewLocalizedAlert(
      code: _str(json['code']),
      severity: _str(json['severity']),
      order: _int(json['order']),
      titleKey: _str(json['titleKey']),
      bodyKey: _str(json['bodyKey']),
      args: <String, String>{
        for (final entry in rawArgs.entries)
          entry.key: entry.value == null ? '' : '${entry.value}',
      },
      actionLabelKey: _str(action['labelKey']),
      actionRoute: _str(action['route']),
    );
  }
}

/// Read-only dashboard aggregation. All fields optional with 0/empty
/// fallbacks; no scoring or weight fields.
@immutable
class OverviewSummary {
  const OverviewSummary({
    required this.workshops,
    required this.staff,
    required this.jobs,
    required this.reports,
    required this.checklist,
    required this.languages,
    required this.recentActivity,
    required this.alerts,
    this.metricCards = const <OverviewMetricCard>[],
    this.localizedAlerts = const <OverviewLocalizedAlert>[],
  });

  final OverviewWorkshops workshops;
  final OverviewStaff staff;
  final OverviewJobs jobs;
  final OverviewReports reports;
  final OverviewChecklist checklist;
  final OverviewLanguages languages;
  final List<OverviewActivityEntry> recentActivity;
  final List<OverviewAlert> alerts;

  /// Server-formatted KPI cards, already ordered by the backend.
  final List<OverviewMetricCard> metricCards;

  /// Backend-localized alerts (title/body/action keys + args).
  final List<OverviewLocalizedAlert> localizedAlerts;

  static const OverviewSummary empty = OverviewSummary(
    workshops: OverviewWorkshops(total: 0, active: 0),
    staff: OverviewStaff(technicians: 0, admins: 0),
    jobs: OverviewJobs(active: 0, pendingReview: 0, byStatus: {}),
    reports: OverviewReports(published: 0, byMonth: {}),
    checklist: OverviewChecklist(
      categories: 0,
      items: 0,
      templates: 0,
      healthy: true,
      issues: 0,
    ),
    languages: OverviewLanguages(live: 0, translating: 0),
    recentActivity: [],
    alerts: [],
  );

  /// True while no workshop exists yet, regardless of seeded master content
  /// (categories, items, live languages) which must not block onboarding.
  bool get isEmpty =>
      workshops.total == 0 && recentActivity.isEmpty && jobs.active == 0;

  factory OverviewSummary.fromJson(Map<String, dynamic> json) =>
      OverviewSummary(
        workshops: OverviewWorkshops.fromJson(_safeMap(json['workshops'])),
        staff: OverviewStaff.fromJson(_safeMap(json['staff'])),
        jobs: OverviewJobs.fromJson(_safeMap(json['jobs'])),
        reports: OverviewReports.fromJson(_safeMap(json['reports'])),
        checklist: OverviewChecklist.fromJson(_safeMap(json['checklist'])),
        languages: OverviewLanguages.fromJson(_safeMap(json['languages'])),
        recentActivity:
            _safeList(json['recentActivity'] ?? json['recent_activity'])
                .map((item) => OverviewActivityEntry.fromJson(_safeMap(item)))
                .toList(growable: false),
        alerts: _safeList(json['alerts'])
            .map((item) => OverviewAlert.fromJson(_safeMap(item)))
            .toList(growable: false),
        metricCards: _safeList(json['metricCards'])
            .map((item) => OverviewMetricCard.fromJson(_safeMap(item)))
            .where((card) => card.code.isNotEmpty || card.value.isNotEmpty)
            .toList(growable: false),
        localizedAlerts: _safeList(json['localizedAlerts'])
            .map((item) => OverviewLocalizedAlert.fromJson(_safeMap(item)))
            .where((alert) => alert.titleKey.isNotEmpty)
            .toList(growable: false),
      );
}

class PlatformTemplateVersionSummary {
  const PlatformTemplateVersionSummary({
    required this.id,
    required this.versionNo,
    required this.status,
    this.publishedAt,
  });

  final String id;
  final int versionNo;
  final String status;
  final String? publishedAt;

  factory PlatformTemplateVersionSummary.fromJson(Map<String, dynamic> json) =>
      PlatformTemplateVersionSummary(
        id: _str(json['id']),
        versionNo: _int(json['versionNo']),
        status: _str(json['status']),
        publishedAt: _strOrNull(json['publishedAt']),
      );
}

class PlatformTemplateItem {
  const PlatformTemplateItem({
    required this.id,
    required this.itemId,
    required this.itemVersionId,
    required this.itemCode,
    required this.label,
    required this.categoryId,
    required this.sortOrder,
    required this.included,
    required this.itemStatus,
  });

  final String id;
  final String itemId;
  final String itemVersionId;
  final String itemCode;
  final String label;
  final String categoryId;
  final int sortOrder;
  final bool included;
  final String itemStatus;

  factory PlatformTemplateItem.fromJson(Map<String, dynamic> json) =>
      PlatformTemplateItem(
        id: _str(json['id']),
        itemId: _str(json['itemId']),
        itemVersionId: _str(json['itemVersionId']),
        itemCode: _str(json['itemCode']),
        label: _str(json['label']),
        categoryId: _str(json['categoryId']),
        sortOrder: _int(json['sortOrder']),
        included: json['included'] == null ? true : _bool(json['included']),
        itemStatus: _str(json['itemStatus']),
      );
}

class PlatformTemplateCategory {
  const PlatformTemplateCategory({
    required this.categoryId,
    required this.categoryCode,
    required this.name,
    required this.sortOrder,
    required this.itemCount,
    required this.includedCount,
    required this.included,
    required this.items,
  });

  final String categoryId;
  final String categoryCode;
  final String name;
  final int sortOrder;
  final int itemCount;
  final int includedCount;
  final bool included;
  final List<PlatformTemplateItem> items;

  factory PlatformTemplateCategory.fromJson(Map<String, dynamic> json) =>
      PlatformTemplateCategory(
        categoryId: _str(json['categoryId']),
        categoryCode: _str(json['categoryCode']),
        name: _str(json['name']),
        sortOrder: _int(json['sortOrder']),
        itemCount: _int(json['itemCount']),
        includedCount: _int(json['includedCount']),
        included: json['included'] == null ? true : _bool(json['included']),
        items: (json['items'] as List<dynamic>? ?? const <dynamic>[])
            .map(
              (item) =>
                  PlatformTemplateItem.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false),
      );
}

class PlatformTemplateVersion {
  const PlatformTemplateVersion({
    required this.id,
    required this.templateId,
    required this.versionNo,
    required this.status,
    this.publishedAt,
    this.publishedBy,
    this.selfServiceEnabled = false,
    required this.categoryCount,
    required this.itemCount,
    required this.categories,
    this.stages = const <PlatformTemplateStage>[],
    this.stagesEnabled = false,
  });

  final String id;
  final String templateId;
  final int versionNo;
  final String status;
  final String? publishedAt;
  final String? publishedBy;
  final bool selfServiceEnabled;
  final int categoryCount;
  final int itemCount;
  final List<PlatformTemplateCategory> categories;

  /// TPL4-01: optional stage configuration (empty = no stages).
  final List<PlatformTemplateStage> stages;

  /// TPL4-01/Q141: deployment capability flag; the builder hides the stage
  /// section when false and no stages exist yet.
  final bool stagesEnabled;

  bool get isDraft => status == 'DRAFT';
  bool get isPendingApproval => status == 'PENDING_APPROVAL';
  bool get isPublished => status == 'PUBLISHED';

  factory PlatformTemplateVersion.fromJson(Map<String, dynamic> json) =>
      PlatformTemplateVersion(
        id: _str(json['id']),
        templateId: _str(json['templateId']),
        versionNo: _int(json['versionNo']),
        status: _str(json['status']),
        publishedAt: _strOrNull(json['publishedAt']),
        publishedBy: _strOrNull(json['publishedBy']),
        selfServiceEnabled: json['selfServiceEnabled'] == true,
        categoryCount: _int(json['categoryCount']),
        itemCount: _int(json['itemCount']),
        categories: (json['categories'] as List<dynamic>? ?? const <dynamic>[])
            .map(
              (item) => PlatformTemplateCategory.fromJson(
                item as Map<String, dynamic>,
              ),
            )
            .toList(growable: false),
        stages: (json['stages'] as List<dynamic>? ?? const <dynamic>[])
            .map(
              (item) =>
                  PlatformTemplateStage.fromJson(item as Map<String, dynamic>),
            )
            .toList(growable: false),
        stagesEnabled: json['stagesEnabled'] == true,
      );
}

/// TPL4-01: one stage of a template version as served by the builder API.
class PlatformTemplateStage {
  const PlatformTemplateStage({
    required this.id,
    required this.code,
    required this.nameEn,
    this.nameAr,
    required this.sortOrder,
    required this.itemVersionIds,
    this.prerequisiteStageCode,
  });

  final String id;
  final String code;
  final String nameEn;
  final String? nameAr;
  final int sortOrder;
  final List<String> itemVersionIds;

  /// TPL4-02: code of the stage that must be complete first (null = none).
  final String? prerequisiteStageCode;

  factory PlatformTemplateStage.fromJson(Map<String, dynamic> json) =>
      PlatformTemplateStage(
        id: _str(json['id']),
        code: _str(json['code']),
        nameEn: _str(json['nameEn']),
        nameAr: _strOrNull(json['nameAr']),
        sortOrder: _int(json['sortOrder']),
        itemVersionIds: (json['itemVersionIds'] as List<dynamic>? ?? const [])
            .map((id) => id.toString())
            .toList(growable: false),
        prerequisiteStageCode: _strOrNull(json['prerequisiteStageCode']),
      );
}

class PlatformTemplateSummary {
  const PlatformTemplateSummary({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.status,
    this.currentPublishedVersionId,
    required this.versionCount,
    this.currentVersionNo,
    required this.versions,
    required this.categories,
    this.translations = const <String, Map<String, String>>{},
    this.submittedById,
    this.submittedBy,
    this.submittedAt,
  });

  final String id;
  final String code;
  final String name;
  final String? description;
  final String status;
  final String? currentPublishedVersionId;
  final int versionCount;
  final int? currentVersionNo;
  final List<PlatformTemplateVersionSummary> versions;
  final List<PlatformTemplateCategory> categories;
  final Map<String, Map<String, String>> translations;
  final String? submittedById;
  final String? submittedBy;
  final String? submittedAt;

  PlatformTemplateVersionSummary? get latestVersion =>
      versions.isEmpty ? null : versions.first;

  PlatformTemplateVersionSummary? get draftVersion {
    for (final v in versions) {
      if (v.status == 'DRAFT') return v;
    }
    return null;
  }

  PlatformTemplateVersionSummary? get pendingApprovalVersion {
    for (final v in versions) {
      if (v.status == 'PENDING_APPROVAL') return v;
    }
    return null;
  }

  bool get isRetired => status == 'RETIRED';

  factory PlatformTemplateSummary.fromJson(
    Map<String, dynamic> json,
  ) => PlatformTemplateSummary(
    id: _str(json['id']),
    code: _str(json['code']),
    name: _str(json['name']),
    description: _strOrNull(json['description']),
    status: _str(json['status']),
    currentPublishedVersionId: _strOrNull(json['currentPublishedVersionId']),
    versionCount: _int(json['versionCount']),
    currentVersionNo: _nullableInt(json['currentVersionNo']),
    submittedById: _strOrNull(json['submittedById']),
    submittedBy: _strOrNull(json['submittedBy']),
    submittedAt: _strOrNull(json['submittedAt']),
    versions: (json['versions'] as List<dynamic>? ?? const <dynamic>[])
        .map(
          (item) => PlatformTemplateVersionSummary.fromJson(
            item as Map<String, dynamic>,
          ),
        )
        .toList(growable: false),
    categories: (json['categories'] as List<dynamic>? ?? const <dynamic>[])
        .map(
          (item) =>
              PlatformTemplateCategory.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false),
    translations: _translationMap(json['translations']),
  );
}

@immutable
class PlatformEquipment {
  const PlatformEquipment({
    required this.id,
    required this.code,
    required this.status,
    required this.sortOrder,
    this.labelEn = '',
    this.labelAr = '',
    this.label = '',
  });

  final String id;
  final String code;
  final String status;
  final int sortOrder;
  final String labelEn;
  final String labelAr;
  final String label;

  String get displayLabel =>
      label.trim().isNotEmpty ? label.trim() : labelEn.trim();

  factory PlatformEquipment.fromJson(Map<String, dynamic> json) =>
      PlatformEquipment(
        id: _str(json['id']),
        code: _str(json['code']),
        status: _str(json['status']).isEmpty ? 'ACTIVE' : _str(json['status']),
        sortOrder: _int(json['sortOrder']),
        labelEn: _str(json['labelEn']),
        labelAr: _str(json['labelAr']),
        label: _str(json['label']),
      );
}
