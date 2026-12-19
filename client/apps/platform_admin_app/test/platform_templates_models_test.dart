import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';

void main() {
  group('PlatformTemplate models', () {
    test('parses summary, versions, categories, and items cleanly', () {
      final summary = PlatformTemplateSummary.fromJson(const <String, dynamic>{
        'id': 'tpl-1',
        'code': 'STD-FULL',
        'name': 'Full Inspection',
        'description': 'Standard workflow',
        'status': 'ACTIVE',
        'currentPublishedVersionId': 'ver-1',
        'versionCount': 2,
        'currentVersionNo': 1,
        'versions': <dynamic>[
          <String, dynamic>{
            'id': 'ver-2',
            'versionNo': 2,
            'status': 'PENDING_APPROVAL',
            'publishedAt': null,
          },
          <String, dynamic>{
            'id': 'ver-1',
            'versionNo': 1,
            'status': 'PUBLISHED',
            'publishedAt': '2026-12-01T10:00:00Z',
          },
        ],
        'categories': <dynamic>[],
      });

      expect(summary.isRetired, isFalse);
      expect(summary.pendingApprovalVersion?.id, 'ver-2');
      expect(summary.draftVersion, isNull);
      expect(summary.currentVersionNo, 1);

      final version = PlatformTemplateVersion.fromJson(const <String, dynamic>{
        'id': 'ver-2',
        'templateId': 'tpl-1',
        'versionNo': 2,
        'status': 'DRAFT',
        'selfServiceEnabled': true,
        'categoryCount': 1,
        'itemCount': 1,
        'categories': <dynamic>[
          <String, dynamic>{
            'categoryId': 'cat-1',
            'categoryCode': 'ENGINE',
            'name': 'Engine',
            'sortOrder': 0,
            'itemCount': 1,
            'includedCount': 1,
            'included': true,
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'ti-1',
                'itemId': 'item-1',
                'itemVersionId': 'iv-1',
                'itemCode': 'ENG-OIL-01',
                'label': 'Engine Oil Level',
                'categoryId': 'cat-1',
                'sortOrder': 0,
                'included': true,
                'itemStatus': 'ACTIVE',
              },
            ],
          },
        ],
        'stages': <dynamic>[
          <String, dynamic>{
            'id': 'stage-1',
            'code': 'pre-drive',
            'nameEn': 'Pre-drive',
            'nameAr': 'قبل القيادة',
            'sortOrder': 0,
            'itemVersionIds': <dynamic>['iv-1'],
          },
          <String, dynamic>{
            'id': 'stage-2',
            'code': 'road',
            'nameEn': 'Road',
            'sortOrder': 1,
            'itemVersionIds': <dynamic>['iv-2'],
            'prerequisiteStageCode': 'pre-drive',
          },
        ],
        'stagesEnabled': true,
      });

      expect(version.isDraft, isTrue);
      expect(version.selfServiceEnabled, isTrue);
      expect(version.categories.single.items.single.itemId, 'item-1');
      expect(version.categories.single.items.single.itemVersionId, 'iv-1');
      expect(version.stagesEnabled, isTrue);
      final stage = version.stages.first;
      expect(stage.id, 'stage-1');
      expect(stage.code, 'pre-drive');
      expect(stage.nameEn, 'Pre-drive');
      expect(stage.nameAr, 'قبل القيادة');
      expect(stage.itemVersionIds, ['iv-1']);
      expect(stage.prerequisiteStageCode, isNull);
      expect(version.stages.last.prerequisiteStageCode, 'pre-drive');
    });

    test(
      'a version without stages parses as an empty, disabled stage list',
      () {
        final version = PlatformTemplateVersion.fromJson(
          const <String, dynamic>{
            'id': 'ver-1',
            'templateId': 'tpl-1',
            'versionNo': 1,
            'status': 'PUBLISHED',
            'categoryCount': 0,
            'itemCount': 0,
          },
        );
        expect(version.stages, isEmpty);
        expect(version.stagesEnabled, isFalse);
      },
    );
  });
}
