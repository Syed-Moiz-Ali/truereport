import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/templates/template_editor_mapping.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:template_editor/template_editor.dart';

void main() {
  test(
    'version categories merge with the catalog into shared editor state',
    () {
      final versionCategory = PlatformTemplateCategory.fromJson(
        <String, dynamic>{
          'categoryId': 'cat-1',
          'categoryCode': 'ENGINE',
          'name': 'Engine',
          'sortOrder': 1,
          'included': true,
          'items': <dynamic>[
            <String, dynamic>{
              'itemId': 'item-1',
              'itemVersionId': 'iv-1',
              'itemCode': 'ENG-01',
              'label': 'Oil level',
              'categoryId': 'cat-1',
              'included': true,
            },
          ],
        },
      );
      final catalogCategory = PlatformCategory.fromJson(<String, dynamic>{
        'id': 'cat-2',
        'code': 'BRAKES',
        'name': 'Brakes',
        'status': 'ACTIVE',
      });

      final controller = TemplateEditorController()
        ..hydrateCategories(
          versionCategories: [templateEditorCategoryFromView(versionCategory)],
          catalogCategories: [
            templateEditorCategoryFromCatalog(catalogCategory),
          ],
        )
        ..setItems([
          for (final item in versionCategory.items)
            templateEditorItemFromView(item, versionCategory.categoryId),
        ]);

      expect(controller.categories.map((c) => c.categoryId), [
        'cat-1',
        'cat-2',
      ]);
      expect(controller.categories.first.included, isTrue);
      expect(controller.categories.last.included, isFalse);
      expect(controller.itemsInCategory('cat-1').single.code, 'ENG-01');
    },
  );

  test('catalog items become picker options excluded once selected', () {
    final published = PlatformItem.fromJson(<String, dynamic>{
      'id': 'item-1',
      'stableCode': 'ENG-01',
      'categoryId': 'cat-1',
      'status': 'PUBLISHED',
      'currentVersion': 1,
    });
    final unpublished = PlatformItem.fromJson(<String, dynamic>{
      'id': 'item-2',
      'stableCode': 'ENG-02',
      'categoryId': 'cat-1',
      'status': 'DRAFT',
    });

    final available = availableItemOptions(
      categoryId: 'cat-1',
      catalog: [
        templateEditorOptionFromCatalog(published),
        templateEditorOptionFromCatalog(unpublished),
      ],
      selected: const [
        TemplateEditorItem(
          itemVersionId: 'iv-1',
          categoryId: 'cat-1',
          code: 'ENG-01',
          label: 'Oil level',
        ),
      ],
    );

    expect(available, isEmpty);
  });
}
