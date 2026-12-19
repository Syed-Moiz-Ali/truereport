/// Shared template & checklist translation contract helpers across apps.
/// Scope breadth: platform (broadest) > org > workshop (least privilege).
enum TemplateScope {
  platform('PLATFORM'),
  org('ORG'),
  workshop('WORKSHOP');

  const TemplateScope(this.code);

  final String code;

  /// M1-02/E-02: unknown or missing values degrade to [workshop] (least
  /// privilege) — never to platform, which previously caught every
  /// unrecognised string and widened a template's visibility.
  static TemplateScope fromJson(dynamic value) {
    final normalized = (value ?? '').toString().trim().toUpperCase();
    return switch (normalized) {
      'PLATFORM' => TemplateScope.platform,
      // 'ORG' is the session/JWT name; 'ORGANISATION' is the template row's
      // scope value served by the template API (TPL2-01).
      'ORG' || 'ORGANISATION' => TemplateScope.org,
      _ => TemplateScope.workshop,
    };
  }
}

/// Parses backend `field -> lang -> text` translation payloads cleanly.
Map<String, Map<String, String>> parseFieldTranslationMap(dynamic raw) {
  if (raw is! Map) return const <String, Map<String, String>>{};
  final result = <String, Map<String, String>>{};
  raw.forEach((field, byLang) {
    if (field is! String || byLang is! Map) return;
    final localized = <String, String>{};
    byLang.forEach((lang, text) {
      if (lang is String && text != null) {
        localized[lang] = text.toString();
      }
    });
    if (localized.isNotEmpty) {
      result[field] = localized;
    }
  });
  return result;
}

/// Resolves a localized field value from a `field -> lang -> text` map with fallback.
String resolveFieldTranslation(
  Map<String, Map<String, String>> translations,
  String field,
  String languageCode, {
  String defaultCode = 'en',
  String fallback = '',
}) {
  final byLang = translations[field];
  if (byLang != null) {
    final target = byLang[languageCode];
    if (target != null && target.trim().isNotEmpty) {
      return target.trim();
    }
    final english = byLang[defaultCode];
    if (english != null && english.trim().isNotEmpty) {
      return english.trim();
    }
  }
  return fallback;
}

/// Standard service types offered when configuring inspection templates.
/// Client catalogue mirroring the server template contract (serviceType
/// is a free string server-side; see TemplateCreateRequest), not taxonomy.
// gate-allow: codes - server contract constants, not served taxonomy.
const List<String> standardServiceTypes = <String>[
  'FULL',
  'PRE_PURCHASE',
  'PERIODIC',
  'SAFETY',
];

/// Standard vehicle types offered when configuring inspection templates.
/// Client catalogue mirroring the server template contract (vehicleType
/// is a free string server-side; see TemplateCreateRequest), not taxonomy.
// gate-allow: codes - server contract constants, not served taxonomy.
const List<String> standardVehicleTypes = <String>[
  'CAR',
  'SUV',
  'VAN',
  'TRUCK',
];
