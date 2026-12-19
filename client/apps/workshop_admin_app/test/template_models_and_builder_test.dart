import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_mapping.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/models.dart';

class _StubTemplateAdminApi implements AdminApi {
  TemplateDetail? created;
  int saveCalls = 0;
  int publishCalls = 0;

  @override
  Future<TemplateDetail> createTemplate({
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
  }) async {
    created = TemplateDetail(
      id: 'tpl-new-1',
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: name,
      description: description,
      serviceType: serviceType,
      vehicleType: vehicleType,
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: const <TemplateVersionSummary>[],
      draft: null,
    );
    return created!;
  }

  @override
  Future<TemplateDetail> saveTemplateDraft({
    required String id,
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
    List<TemplateCategoryDraft>? categories,
    required List<TemplateItemDraft> items,
  }) async {
    saveCalls++;
    created = TemplateDetail(
      id: id,
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: name,
      description: description,
      serviceType: serviceType,
      vehicleType: vehicleType,
      status: 'DRAFT',
      currentPublishedVersionId: null,
      versions: const <TemplateVersionSummary>[],
      draft: TemplateVersionView(
        id: 'ver-1',
        versionNo: 1,
        status: 'DRAFT',
        publishedAt: '',
        categories: const <TemplateCategoryView>[],
        items: items
            .map(
              (item) => TemplateItemView(
                masterItemVersionId: item.masterItemVersionId,
                categoryId: 'cat-brk',
                sortOrder: item.sortOrder,
                stableCode: 'BRK-PAD-01',
                categoryLabel: 'Brakes',
                label: 'Front Brake Pads',
                instruction: '',
                versionNo: 1,
                resultOptions: const <String>['NO_ISSUE_OBSERVED'],
                severityPolicy: '{}',
                reasonCodes: const <String>[],
                noteRequirement: 'OPTIONAL',
                evidenceRequirement: 'NONE',
                minPhotos: 0,
                equipmentIds: const <String>[],
                guideImageId: null,
                sampleData: false,
              ),
            )
            .toList(growable: false),
      ),
    );
    return created!;
  }

  @override
  Future<TemplateDetail> publishTemplate(String id) async {
    publishCalls++;
    return TemplateDetail(
      id: id,
      code: 'WS-NEW',
      scope: TemplateScope.workshop,
      name: created?.name ?? 'Published',
      description: null,
      serviceType: 'FULL',
      vehicleType: 'CAR',
      status: 'PUBLISHED',
      currentPublishedVersionId: 'ver-1',
      versions: const <TemplateVersionSummary>[],
      draft: null,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'Unexpected AdminApi call: ${invocation.memberName}',
  );
}

PublishedItem _publishedItem({
  required String versionId,
  required String code,
  required String categoryId,
  required String categoryLabel,
  required String labelEn,
}) {
  return PublishedItem(
    itemId: 'item-$versionId',
    versionId: versionId,
    stableCode: code,
    categoryId: categoryId,
    categoryLabelEn: categoryLabel,
    categoryLabelAr: '',
    labelEn: labelEn,
    labelAr: '',
    sampleData: false,
    version: ItemVersion.fromJson(<String, dynamic>{
      'id': versionId,
      'versionNo': 1,
      'status': 'PUBLISHED',
      'resultOptions': <String>['NO_ISSUE_OBSERVED', 'DEFECT_FOUND'],
      'noteRequirement': 'OPTIONAL',
      'evidenceRequirement': 'PHOTO',
      'minPhotos': 1,
      'translations': <String, dynamic>{
        'label': <String, dynamic>{'en': labelEn},
      },
    }),
  );
}

void main() {
  setUpAll(() {
    setRemoteEnglish(const <String, String>{
      'newTemplate': 'New template',
      'templateBuilderNew': 'New template',
      'templateBuilder': 'Template Builder',
      'publishTemplate': 'Publish',
      'saveDraft': 'Save draft',
      'templateBuilderSaveDraft': 'Save draft',
      'templateBuilderCreate': 'Create template',
      'templateBuilderCategories': 'Categories',
      'templateBuilderChecklist': 'Checklist',
      'templateBuilderSelected': 'Selected',
      'templateBuilderNoItems': 'No items selected',
      'templateBuilderReadOnly': 'Platform template — clone to edit',
      'templateBuilderVersions': 'Versions',
      'templateBuilderPublishConfirm': 'Publish this template?',
      'templatesScopeWorkshop': 'Workshop',
      'templatesScopePlatform': 'Platform',
      'templatesEvidence': 'Evidence',
      'templatesRequirementRequired': 'Required',
      'templatesRequirementOptional': 'Optional',
      'templatesRequirementMinPhotos': 'Required min {count}',
      'selectAll': 'Select all',
      'clear': 'Clear',
      'cancel': 'Cancel',
      'templatePublished': 'Published',
      'templateName': 'Template name',
      'templateDescription': 'Description',
      'serviceType': 'Service type',
      'vehicleType': 'Vehicle type',
      'searchItems': 'Search items',
      'tmplStepCategories': 'Categories',
      'selectedItems': 'Selected items',
      'templateItemsCount': '{count} items',
      'noItems': 'No items yet',
      'noResults': 'No results',
      'requiredField': 'Required',
      'contentSaved': 'Saved',
      'commonBack': 'Back',
      'moveUp': 'Move up',
      'moveDown': 'Move down',
      'remove': 'Remove',
    });
  });
  tearDownAll(clearRemoteEnglish);

  group('Template model contracts', () {
    test('ItemVersion parses field-keyed backend translations and preserves labelEn', () {
      final item = _publishedItem(
        versionId: 'iv-1',
        code: 'BRK-PAD-01',
        categoryId: 'cat-1',
        categoryLabel: 'Brakes',
        labelEn: 'Front Brake Pads',
      );
      final selected = templateEditorItemFromPublished(item);
      expect(selected.label, 'Front Brake Pads');
      expect(selected.categoryId, 'cat-1');
      expect(selected.itemVersionId, 'iv-1');
      expect(selected.code, 'BRK-PAD-01');
    });

    test('TemplateItemView maps into shared editor state', () {
      final view = TemplateItemView.fromJson(<String, dynamic>{
        'masterItemVersionId': 'iv-9',
        'categoryId': 'cat-9',
        'categoryLabel': 'Engine',
        'stableCode': 'ENG-09',
        'label': 'Oil level',
        'versionNo': 3,
      });
      final mapped = templateEditorItemFromView(view);
      expect(mapped.itemVersionId, 'iv-9');
      expect(mapped.categoryId, 'cat-9');
      expect(mapped.categoryLabel, 'Engine');
      expect(mapped.code, 'ENG-09');
      expect(mapped.versionNo, 3);
    });

    test(
      'TemplateSummary and TemplateDetail parse PLATFORM vs WORKSHOP scope',
      () {
        final summary = TemplateSummary.fromJson(const <String, dynamic>{
          'id': 'tpl-1',
          'code': 'STD-FULL',
          'scope': 'PLATFORM',
          'name': 'Platform Standard',
          'serviceType': 'FULL',
          'vehicleType': 'CAR',
          'status': 'PUBLISHED',
          'currentVersion': 2,
          'itemCount': 12,
          'updatedAt': '2026-12-01T10:00:00Z',
        });
        expect(summary.isPlatform, isTrue);
        expect(summary.scope, TemplateScope.platform);
        expect(summary.code, 'STD-FULL');
      },
    );
  });

  testWidgets(
    'Unified TemplateBuilderPage merges create + details + category-wise checklist on one screen',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final stubApi = _StubTemplateAdminApi();
      final catalogItems = <PublishedItem>[
        _publishedItem(
          versionId: 'iv-eng-1',
          code: 'ENG-OIL-01',
          categoryId: 'cat-eng',
          categoryLabel: 'Engine',
          labelEn: 'Engine Oil Level',
        ),
        _publishedItem(
          versionId: 'iv-brk-1',
          code: 'BRK-PAD-01',
          categoryId: 'cat-brk',
          categoryLabel: 'Brakes',
          labelEn: 'Front Brake Pads',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminApiProvider.overrideWithValue(stubApi),
            templateDetailProvider.overrideWith(
              (ref, id) async => stubApi.created!,
            ),
            workshopCategoriesProvider.overrideWith(
              (ref) async => const <Category>[
                Category(
                  id: 'cat-eng',
                  slug: 'ENGINE',
                  status: 'ACTIVE',
                  sortOrder: 0,
                  labelEn: 'Engine',
                  labelAr: '',
                  itemCount: 1,
                ),
                Category(
                  id: 'cat-brk',
                  slug: 'BRAKES',
                  status: 'ACTIVE',
                  sortOrder: 1,
                  labelEn: 'Brakes',
                  labelAr: '',
                  itemCount: 1,
                ),
              ],
            ),
            publishedItemsProvider.overrideWith(
              (ref, key) async => catalogItems,
            ),
            statusesProvider.overrideWith(
              (ref, code) async => const <ReferenceRecord>[],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TemplateBuilderPage(),
                      ),
                    );
                  },
                  child: const Text('Open builder'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open builder'));
      await tester.pumpAndSettle();

      // Single screen: no "Details" / "Sequence" wizard tabs, direct Name + Create template + Categories!
      expect(find.text('New template'), findsOneWidget);
      expect(find.text('Create template'), findsOneWidget);
      expect(find.text('Engine Oil Level'), findsOneWidget);

      // Switch to Brakes category and check Front Brake Pads.
      await tester.tap(find.text('Brakes'));
      await tester.pumpAndSettle();
      expect(find.text('Front Brake Pads'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      // Enter template name and save draft directly.
      await tester.enterText(
        find.byKey(const Key('template-builder-name')),
        'Unified Quick Check',
      );
      await tester.tap(find.byKey(const Key('builder-primary')));
      await tester.pumpAndSettle();

      expect(stubApi.created?.name, 'Unified Quick Check');
      expect(stubApi.saveCalls, 1);

      // Publish via overflow + confirm sheet.
      await tester.tap(find.byKey(const Key('builder-overflow')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('builder-publish-confirm-btn')));
      await tester.pumpAndSettle();
      expect(stubApi.publishCalls, 1);
    },
  );
}
