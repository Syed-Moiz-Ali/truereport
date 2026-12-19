import 'dart:convert';

/// One taxonomy record served by `/api/v1/reference/*`.
///
/// [labelKey] is a backend UI-message key. This package never resolves or
/// stores English; the app resolves it through the shared l10n bundle.
class ReferenceRecord {
  const ReferenceRecord({
    required this.code,
    required this.labelKey,
    this.tone = 'neutral',
    this.icon = '',
    this.order = 0,
    this.selectable = true,
    this.visibleFor = const <String>[],
    this.allowedNext = const <String>[],
    this.version = 0,
    this.status,
  });

  final String code;
  final String labelKey;
  final String tone;
  final String icon;
  final int order;
  final bool selectable;
  final List<String> visibleFor;
  final List<String> allowedNext;
  final int version;

  /// Lifecycle state (`DRAFT` / `PUBLISHED`) when the server sends it.
  ///
  /// Older reads omit it; callers must keep the published-vs-draft fallback.
  final String? status;

  factory ReferenceRecord.fromJson(Map<String, dynamic> json) {
    return ReferenceRecord(
      code: _string(json['code']),
      labelKey: _string(json['labelKey']),
      tone: _stringOr(json['tone'], 'neutral'),
      icon: _string(json['icon']),
      order: _int(json['order']),
      selectable: _bool(json['selectable'], fallback: true),
      visibleFor: _stringList(json['visibleFor']),
      allowedNext: _stringList(json['allowedNext']),
      version: _int(json['version']),
      status: _stringOrNull(json['status']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'code': code,
    'labelKey': labelKey,
    'tone': tone,
    'icon': icon,
    'order': order,
    'selectable': selectable,
    'visibleFor': visibleFor,
    'allowedNext': allowedNext,
    'version': version,
    'status': ?status,
  };
}

/// Tolerant record list: accepts a bare list or a wrapper object.
List<ReferenceRecord> parseRecords(Object? data) {
  final list = _listPayload(data);
  final records = <ReferenceRecord>[];
  for (final item in list) {
    if (item is Map) {
      final record = ReferenceRecord.fromJson(asMap(item));
      if (record.code.isNotEmpty) records.add(record);
    }
  }
  records.sort((a, b) {
    final byOrder = a.order.compareTo(b.order);
    return byOrder != 0 ? byOrder : a.code.compareTo(b.code);
  });
  return records;
}

List<dynamic> _listPayload(Object? data) {
  if (data is List) return data;
  if (data is Map) {
    for (final key in const <String>['items', 'records', 'values', 'data']) {
      final value = data[key];
      if (value is List) return value;
    }
  }
  return const <dynamic>[];
}

Map<String, dynamic> asMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

String _string(Object? value) => value is String ? value : '';

String _stringOr(Object? value, String fallback) =>
    value is String && value.isNotEmpty ? value : fallback;

String? _stringOrNull(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<String> _stringList(Object? value) => value is List
    ? value.whereType<String>().toList(growable: false)
    : const <String>[];

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

bool _bool(Object? value, {required bool fallback}) =>
    value is bool ? value : fallback;

/// Encodes a raw payload for the persistent cache.
String encodeCacheEntry(String? etag, Object? data) =>
    jsonEncode(<String, dynamic>{'etag': etag, 'data': data});

/// Decodes a persistent cache entry. Returns null when the payload is invalid.
({String? etag, Object? data})? decodeCacheEntry(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map || !decoded.containsKey('data')) return null;
    return (etag: decoded['etag'] as String?, data: decoded['data']);
  } catch (_) {
    return null;
  }
}
