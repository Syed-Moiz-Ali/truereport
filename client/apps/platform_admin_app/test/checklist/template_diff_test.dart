/// FIX.4/IMP-09: template version diff computation + reviewer section.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/templates/template_diff.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

PlatformTemplateVersion _version(
  String id,
  String status,
  List<Map<String, dynamic>> categories,
) => PlatformTemplateVersion.fromJson(<String, dynamic>{
  'id': id,
  'templateId': 'tpl-1',
  'versionNo': 2,
  'status': status,
  'categoryCount': categories.length,
  'itemCount': 0,
  'categories': categories,
});

Map<String, dynamic> _cat(
  String id,
  String code,
  String name,
  int sort,
  List<Map<String, dynamic>> items,
) => <String, dynamic>{
  'categoryId': id,
  'categoryCode': code,
  'name': name,
  'sortOrder': sort,
  'itemCount': items.length,
  'includedCount': items.length,
  'included': true,
  'items': items,
};

Map<String, dynamic> _item(
  String itemVersionId,
  String label,
  String categoryId,
  int sort,
) => <String, dynamic>{
  'id': 'ti-$itemVersionId',
  'itemId': 'item-$itemVersionId',
  'itemVersionId': itemVersionId,
  'itemCode': 'CODE-$itemVersionId',
  'label': label,
  'categoryId': categoryId,
  'sortOrder': sort,
  'included': true,
  'itemStatus': 'PUBLISHED',
};

final PlatformTemplateVersion _published = _version('tv-1', 'PUBLISHED', [
  _cat('c1', 'BRAKES', 'Brakes', 0, [
    _item('iv-1', 'Front pads', 'c1', 0),
    _item('iv-2', 'Rear pads', 'c1', 1),
  ]),
  _cat('c2', 'SUSP', 'Suspension', 1, [_item('iv-3', 'Shocks', 'c2', 0)]),
]);

final PlatformTemplateVersion _pending = _version('tv-2', 'PENDING_APPROVAL', [
  _cat('c1', 'BRAKES', 'Brakes & Wheels', 0, [
    _item('iv-1', 'Front pads worn', 'c1', 5),
    _item('iv-4', 'Discs', 'c1', 1),
  ]),
  _cat('c3', 'ENGINE', 'Engine', 1, [_item('iv-5', 'Oil leak', 'c3', 0)]),
]);

void main() {
  test(
    'diff counts added/removed/renamed/reordered for categories and items',
    () {
      final diff = computeTemplateDiff(_published, _pending);

      expect(diff.countFor('category', 'added'), 1);
      expect(diff.countFor('category', 'removed'), 1);
      expect(diff.countFor('category', 'renamed'), 1);
      expect(diff.countFor('category', 'reordered'), 0);
      expect(diff.countFor('item', 'added'), 2);
      expect(diff.countFor('item', 'removed'), 2);
      expect(diff.countFor('item', 'renamed'), 1);
      expect(diff.countFor('item', 'reordered'), 1);
      expect(diff.added, 3);
      expect(diff.removed, 3);
      expect(diff.renamed, 2);
      expect(diff.reordered, 1);

      final labels = diff.rows.map((r) => r.label).toList();
      expect(
        labels,
        containsAll(<String>['Engine', 'Suspension', 'Brakes & Wheels']),
      );
      expect(
        labels,
        containsAll(<String>['Discs', 'Rear pads', 'Front pads worn']),
      );
      // No raw ids in row labels.
      expect(labels.join(' '), isNot(contains('iv-1')));
      expect(labels.join(' '), isNot(contains('c1')));
    },
  );

  test('first publish diffs against empty (everything added)', () {
    final diff = computeTemplateDiff(null, _pending);
    expect(diff.removed, 0);
    expect(diff.added, 5);
  });

  testWidgets('reviewer section lists changed rows without raw ids', (
    tester,
  ) async {
    final summary = PlatformTemplateSummary.fromJson(const <String, dynamic>{
      'id': 'tpl-1',
      'code': 'PRE_PURCHASE_120',
      'name': '120-Point Pre-Purchase',
      'status': 'ACTIVE',
      'currentPublishedVersionId': 'tv-1',
      'versionCount': 2,
      'currentVersionNo': 2,
      'submittedById': 'someone-else',
      'submittedBy': 'Other Admin',
      'submittedAt': '2026-12-13T10:30:00',
      'versions': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'tv-2',
          'versionNo': 2,
          'status': 'PENDING_APPROVAL',
        },
        <String, dynamic>{'id': 'tv-1', 'versionNo': 1, 'status': 'PUBLISHED'},
      ],
      'categories': <Map<String, dynamic>>[],
    });

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        extra: <Override>[
          masterTemplateVersionProvider.overrideWith(
            (ref, key) async => _published,
          ),
        ],
      ),
      child: TemplateDiffSection(template: summary, pendingVersion: _pending),
    );

    expect(find.byKey(const Key('template-diff-section')), findsOneWidget);
    expect(find.textContaining('3 added'), findsOneWidget);
    expect(find.textContaining('Brakes & Wheels'), findsWidgets);
    expect(find.textContaining('Front pads worn'), findsWidgets);
    expect(find.text('iv-1'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('template-diff-row-0')),
      findsOneWidget,
    );
  });
}
