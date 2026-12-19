import 'package:template_editor/template_editor.dart';

import '../../platform_config_models.dart';

/// Maps a template version category into shared editor state.
TemplateEditorCategory templateEditorCategoryFromView(
  PlatformTemplateCategory category,
) => TemplateEditorCategory(
  categoryId: category.categoryId,
  code: category.categoryCode,
  name: category.name,
  included: category.included,
);

/// Maps a catalog category into shared editor state; appended rows start
/// excluded, matching the previous builder behaviour.
TemplateEditorCategory templateEditorCategoryFromCatalog(
  PlatformCategory category,
) => TemplateEditorCategory(
  categoryId: category.id,
  code: category.code,
  name: category.name,
  included: false,
);

/// Maps a template version item into shared editor state.
TemplateEditorItem templateEditorItemFromView(
  PlatformTemplateItem item,
  String categoryId,
) => TemplateEditorItem(
  itemVersionId: item.itemVersionId,
  categoryId: categoryId,
  code: item.itemCode,
  label: item.label,
);

/// Maps a catalog item into a pickable editor option.
TemplateEditorItemOption templateEditorOptionFromCatalog(PlatformItem item) =>
    TemplateEditorItemOption(
      itemId: item.id,
      categoryId: item.categoryId,
      code: item.code,
      label: item.label,
      hasPublishedVersion:
          item.currentVersion != null ||
          item.status.toUpperCase() == 'PUBLISHED',
    );
