import 'package:flutter/foundation.dart';

/// One translatable field shown in the inline language tabs.
@immutable
class TranslationFieldSpec {
  const TranslationFieldSpec({
    required this.field,
    required this.label,
    required this.sourceText,
    this.multiline = false,
  });

  /// Backend field name (`label`, `instruction`, `standardSpec`, `name`…).
  final String field;

  /// Already-localized source-field label.
  final String label;

  /// Current default-language (English) source text.
  final String sourceText;

  /// Long-form fields render a multi-line input.
  final bool multiline;
}

/// Identity of one canonical unit plus its target-language row.
@immutable
class ContentUnitQuery {
  const ContentUnitQuery({
    required this.entityType,
    required this.entityId,
    required this.field,
    required this.lang,
    required this.sourceText,
  });

  final String entityType;
  final String entityId;
  final String field;
  final String lang;
  final String sourceText;

  @override
  bool operator ==(Object other) =>
      other is ContentUnitQuery &&
      other.entityType == entityType &&
      other.entityId == entityId &&
      other.field == field &&
      other.lang == lang &&
      other.sourceText == sourceText;

  @override
  int get hashCode =>
      Object.hash(entityType, entityId, field, lang, sourceText);
}

/// Stored translation statuses (backend wire values) used for inline badges
/// and to decide which actions make sense.
abstract final class ContentTranslationState {
  static const String draft = 'DRAFT';
  static const String pendingReview = 'PENDING_REVIEW';
  static const String reviewed = 'REVIEWED';
  static const String stale = 'STALE';
}
