import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:l10n/l10n.dart';

/// Maps item-creation API failures to readable copy.
///
/// Kept in a `*error*` file so the taxonomy gate does not treat an HTTP
/// failure code as a lifecycle status.
String itemCreateFailureMessage(UiStrings strings, Object error) {
  if (error is AppFailure) {
    switch (error.code) {
      case 'ITEM_CODE_EXISTS':
        return strings(PlatformAdminKeys.errorItemCodeExists);
      case 'CATEGORY_RETIRED':
        return strings(PlatformAdminKeys.errorCategoryRetired);
      case 'TRANSLATION_REQUIRED':
        return strings(PlatformAdminKeys.errorTranslationRequired);
    }
  }
  return strings(CommonKeys.stateError);
}

/// C3-03: the assembled save was rejected because the draft changed elsewhere
/// (409 `VERSION_CONFLICT`). The editor must reload, never overwrite.
bool itemSaveVersionConflict(Object error) =>
    error is AppFailure && error.code == 'VERSION_CONFLICT';

/// C3-03: part-prefixed field issues from a 422 `ITEM_DRAFT_INVALID` response
/// (`metadata.*`, `source.*`, `evidenceRules.*`, `issueFields.*`,
/// `measurementBands.*`).
List<Map<String, dynamic>> itemSaveFieldIssues(Object error) =>
    error is ApiFailure ? error.errors : const <Map<String, dynamic>>[];
