part of 'sync_diff.dart';

/// Private helpers for the conflict diff: payload flattening, entry lists and
/// scalar formatting. Split out to keep `sync_diff.dart` under the 400-line cap.

String? _scalarText(Map<String, dynamic> map, List<String> keys) {
  for (final k in keys) {
    final v = map[k];
    if (v != null && '$v'.trim().isNotEmpty) {
      return '$v'.trim();
    }
  }
  return null;
}

/// One language's note cell. The legacy single `notes` field reads as the
/// English row so older queued payloads still diff instead of vanishing.
String _noteFor(Map<String, dynamic> map, String key) {
  final value = _scalarText(map, [key]);
  if (value != null) {
    return value;
  }
  if (key == 'notesEn') {
    return _scalarText(map, const ['notes']) ?? _emptyValue;
  }
  return _emptyValue;
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

List<Map<String, dynamic>> _entryList(Map<String, dynamic> map, String key) {
  final raw = map[key];
  if (raw is! List) {
    return const <Map<String, dynamic>>[];
  }
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList(growable: false);
}

Map<String, dynamic> _flattenPayload(Map<String, dynamic>? raw) {
  if (raw == null) return const {};
  final nested = raw['mutation'];
  if (nested is Map<String, dynamic>) {
    return {...raw, ...nested};
  }
  return raw;
}

Map<String, dynamic>? _asMap(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  try {
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on Object {
    return null;
  }
}
