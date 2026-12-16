import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform_providers.dart';
import '../languages/manual_translation_models.dart';
import 'inline_translation_models.dart';

/// Pages scanned when resolving one unit by its English source text. The
/// units endpoint pages canonical rows ordered by text, so a source shared by
/// many entities can push the wanted row past page 0; five pages (500 units)
/// is the lookup budget before reporting "missing".
const int _unitLookupPages = 5;
const int _unitLookupPageSize = 100;

/// One stored translation row for an entity/field/language, or null when the
/// language has no usable row.
///
/// Read-only: pages `GET /platform/i18n/content/units` filtered by the English
/// source text, then matches the exact entity/field. No new endpoint and no
/// provider call; the write actions use the existing generate/write/review
/// endpoints directly.
final contentUnitProvider = FutureProvider.autoDispose
    .family<ManualTranslationUnit?, ContentUnitQuery>((ref, query) async {
      if (query.entityId.isEmpty || query.sourceText.trim().isEmpty) {
        return null;
      }
      final api = ref.watch(platformConfigApiProvider);
      for (var page = 0; page < _unitLookupPages; page++) {
        final result = await api.contentUnits(
          lang: query.lang,
          entityType: query.entityType,
          filter: ManualTranslationFilter.all,
          query: query.sourceText,
          page: page,
          size: _unitLookupPageSize,
        );
        for (final unit in result.items) {
          if (unit.entityId == query.entityId && unit.field == query.field) {
            return unit;
          }
        }
        if (result.items.length < _unitLookupPageSize ||
            (page + 1) * _unitLookupPageSize >= result.total) {
          return null;
        }
      }
      return null;
    });
