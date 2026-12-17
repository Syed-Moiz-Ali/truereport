/// JC-06: the self-service template payload from
/// `GET /api/v1/technician/template-versions/available` (JC-03).
///
/// Parsing is defensive like every other API model: a missing key normalises
/// instead of crashing the picker. [items] is the detail payload the picker
/// prefetches into Drift so an offline checklist has its items (founder
/// decision 2026-12-10).
library;

String _string(dynamic value) => value == null ? '' : value.toString();

int _int(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList(growable: false);
}

/// One published, self-service-enabled template version for the caller's
/// branch, with its item detail for offline prefetch.
class SelfServiceTemplate {
  const SelfServiceTemplate({
    required this.versionId,
    required this.templateId,
    required this.code,
    required this.scope,
    required this.name,
    required this.versionNo,
    required this.itemCount,
    required this.items,
  });

  final String versionId;
  final String templateId;
  final String code;
  final String scope;
  final String name;
  final int versionNo;
  final int itemCount;
  final List<Map<String, dynamic>> items;

  factory SelfServiceTemplate.fromJson(Map<String, dynamic> json) =>
      SelfServiceTemplate(
        versionId: _string(json['versionId']),
        templateId: _string(json['templateId']),
        code: _string(json['code']),
        scope: _string(json['scope']),
        name: _string(json['name'] ?? json['nameEn']),
        versionNo: _int(json['versionNo']),
        itemCount: _int(json['itemCount']),
        items: _mapList(json['items']),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'versionId': versionId,
    'templateId': templateId,
    'code': code,
    'scope': scope,
    'name': name,
    'versionNo': versionNo,
    'itemCount': itemCount,
    'items': items,
  };
}
