import 'package:template_editor/template_editor.dart';
import 'package:workshop_admin_app/src/models.dart';

/// Maps a template version item into the shared editor state.
TemplateEditorItem templateEditorItemFromView(TemplateItemView item) =>
    TemplateEditorItem(
      itemVersionId: item.masterItemVersionId,
      categoryId: item.categoryId,
      code: item.stableCode,
      label: item.label,
      categoryLabel: item.categoryLabel,
      versionNo: item.versionNo,
    );

/// Maps a catalog item into the shared editor state.
TemplateEditorItem templateEditorItemFromPublished(PublishedItem item) {
  final en = item.version.translation('en');
  return TemplateEditorItem(
    itemVersionId: item.versionId,
    categoryId: item.categoryId,
    code: item.stableCode,
    label: en.label.isNotEmpty ? en.label : item.labelEn,
    categoryLabel: item.categoryLabelEn,
    versionNo: item.version.versionNo,
  );
}
