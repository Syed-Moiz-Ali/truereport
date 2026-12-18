import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/master_library/item_draft_save_banners.dart';
import 'package:platform_admin_app/src/features/master_library/item_edit_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:reference_data/reference_data.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';
import 'item_create_test.dart';
import 'item_edit_test.dart';

/// Picker shot catalogue: the standard fixture with write capabilities plus a
/// field-scoped set for `if-1`, so the golden shows every affordance the
/// picker can render.
final List<OptionSet> pickerOptionSetsFixture = <OptionSet>[
  for (final set in w4eOptionSetsFixture)
    if (set.code == 'SEVERITY_TIER')
      OptionSet.fromJson(const <String, dynamic>{
        'id': 'os-sev',
        'code': 'SEVERITY_TIER',
        'name': 'Severity Tier',
        'status': 'ACTIVE',
        'setKind': 'CHECKLIST',
        'values': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sv-1',
            'code': 'MINOR',
            'label': 'Minor',
            'status': 'ACTIVE',
            'sortOrder': 1,
          },
          <String, dynamic>{
            'id': 'sv-2',
            'code': 'MODERATE',
            'label': 'Moderate',
            'status': 'ACTIVE',
            'sortOrder': 2,
          },
          <String, dynamic>{
            'id': 'sv-3',
            'code': 'CRITICAL',
            'label': 'Critical',
            'status': 'ACTIVE',
            'sortOrder': 3,
          },
        ],
        'capabilities': <String, dynamic>{
          'canCreate': true,
          'canAddValue': true,
        },
      })
    else
      set,
  OptionSet.fromJson(const <String, dynamic>{
    'id': 'os-sev-field',
    'code': 'SEVERITY_FIELD',
    'name': 'Severity (this field)',
    'status': 'ACTIVE',
    'setKind': 'CHECKLIST',
    'domainKey': 'FIELD:if-1',
    'values': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'sf-1',
        'code': 'LOW',
        'label': 'Low',
        'status': 'ACTIVE',
        'sortOrder': 1,
      },
      <String, dynamic>{
        'id': 'sf-2',
        'code': 'HIGH',
        'label': 'High',
        'status': 'ACTIVE',
        'sortOrder': 2,
      },
    ],
    'capabilities': <String, dynamic>{'canCreate': true, 'canAddValue': true},
  }),
];

void main() {
  List<Override> overrides({
    PlatformItemDetail? detail,
    ItemConfig? config,
    Object? detailError,
    List<OptionSet>? optionSets,
  }) => platformBaseOverrides(
    messages: itemEditTestMessages,
    extra: [
      categoriesProvider.overrideWith((_) async => w4aCategoriesFixture),
      itemDetailProvider('item-1').overrideWith((_) async {
        if (detailError != null) throw detailError;
        return detail ?? w4cDraftDetail;
      }),
      itemConfigProvider(
        ItemVersionKey('item-1', (detail ?? w4cDraftDetail).versions.first.id),
      ).overrideWith((_) async => config ?? w4cConfig),
      optionSetsProvider.overrideWith(
        (_) async => optionSets ?? w4eOptionSetsFixture,
      ),
      equipmentProvider.overrideWith((_) async => w4c1EquipmentFixture),
      enumsProvider('result').overrideWith((_) async => w4dResultRecords),
      enumsProvider('evidence-type')
          .overrideWith((_) async => w4dEvidenceTypeRecords),
      enumsProvider('input-type')
          .overrideWith((_) async => w4eInputTypeRecords),
    ],
  );

  testWidgets('item_edit_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_390.png');
  });

  testWidgets('item_edit_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_390_rtl.png');
  });

  testWidgets('item_edit_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_390_200.png');
  });

  testWidgets('item_edit_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_768.png');
  });

  testWidgets('item_edit_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_1024.png');
  });

  testWidgets('item_edit_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_1440.png');
  });

  testWidgets('item_edit_content', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'content'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_content.png');
  });

  testWidgets('item_edit_evidence', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence.png');
  });

  testWidgets('item_edit_evidence_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence_390.png');
  });

  testWidgets('item_edit_evidence_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence_390_rtl.png');
  });

  testWidgets('item_edit_evidence_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence_390_200.png');
  });

  testWidgets('item_edit_evidence_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence_1440.png');
  });

  testWidgets('item_edit_evidence_video', (tester) async {
    final videoConfig = ItemConfig.fromJson(const <String, dynamic>{
      'metadata': <String, dynamic>{
        'itemId': 'item-1',
        'measurementUnit': 'bar',
        'sensorTool': 'Pressure Tester',
        'standardSpec': '2.5 - 4.5 bar at idle',
        'safetyCritical': true,
        'multiPoint': false,
        'allowFreeTextNote': false,
        'sortOrder': 10,
        'guideImageId': 'guide-1',
      },
      'evidenceRules': <Map<String, dynamic>>[
        <String, dynamic>{
          'resultCode': 'PASS',
          'minPhotos': 0,
          'minVideos': 0,
          'minNotesChars': 0,
          'requiredEvidenceType': 'NONE',
        },
        <String, dynamic>{
          'resultCode': 'ATTENTION_RECOMMENDED',
          'minPhotos': 1,
          'minVideos': 0,
          'minNotesChars': 0,
          'requiredEvidenceType': 'PHOTO',
        },
        <String, dynamic>{
          'resultCode': 'DEFECT_FOUND',
          'minPhotos': 2,
          'minVideos': 1,
          'minNotesChars': 0,
          'requiredEvidenceType': 'VIDEO',
          'minDurationSeconds': 5,
          'maxDurationSeconds': 30,
        },
      ],
      'issueFields': <Map<String, dynamic>>[],
      'measurementBands': <Map<String, dynamic>>[],
    });
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: videoConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'evidence'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_evidence_video.png');
  });

  testWidgets('item_edit_fields', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_fields.png');
  });

  testWidgets('item_edit_fields_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_fields_390.png');
  });

  testWidgets('item_edit_fields_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_fields_390_rtl.png');
  });

  testWidgets('item_edit_fields_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_fields_390_200.png');
  });

  testWidgets('item_edit_fields_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_fields_1440.png');
  });

  testWidgets('item_edit_field_editor', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    await tester.tap(find.byKey(const Key('issue-field-edit-0')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_field_editor.png');
  });

  testWidgets('item_edit_field_number', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4eFieldsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    await tester.tap(find.byKey(const Key('issue-field-edit-1')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_field_number.png');
  });

  Future<void> pumpPicker(WidgetTester tester, Size size) async {
    await pumpShot(
      tester,
      size: size,
      overrides: overrides(
        config: w4eFieldsConfig,
        optionSets: pickerOptionSetsFixture,
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    await tester.tap(find.byKey(const Key('issue-field-edit-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue-field-option-set')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
  }

  testWidgets('item_field_option_picker_1440', (tester) async {
    await pumpPicker(tester, const Size(1440, 900));
    await expectShot(tester, 'goldens/item_field_option_picker_1440.png');
  });

  testWidgets('item_field_option_picker_390', (tester) async {
    await pumpPicker(tester, const Size(390, 844));
    await expectShot(tester, 'goldens/item_field_option_picker_390.png');
  });

  testWidgets('item_field_option_picker_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(
        config: w4eFieldsConfig,
        optionSets: pickerOptionSetsFixture,
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    await tester.tap(find.byKey(const Key('issue-field-edit-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue-field-option-set')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_field_option_picker_390_rtl.png');
  });

  testWidgets('item_field_option_picker_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(
        config: w4eFieldsConfig,
        optionSets: pickerOptionSetsFixture,
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'fields'),
    );
    await tester.tap(find.byKey(const Key('issue-field-edit-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue-field-option-set')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_field_option_picker_390_200.png');
  });

  testWidgets('item_edit_bands', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands.png');
  });

  testWidgets('item_edit_bands_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands_390.png');
  });

  testWidgets('item_edit_bands_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands_390_rtl.png');
  });

  testWidgets('item_edit_bands_invalid_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(config: w4fInvalidBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands_invalid_390_rtl.png');
  });

  testWidgets('item_edit_bands_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands_390_200.png');
  });

  testWidgets('item_edit_bands_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_bands_1440.png');
  });

  testWidgets('item_edit_band_editor', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'bands'),
    );
    await tester.tap(find.byKey(const Key('band-edit-0')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_band_editor.png');
  });

  testWidgets('item_edit_review', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'review'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_review.png');
  });

  testWidgets('item_edit_review_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'review'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_review_1440.png');
  });

  testWidgets('item_edit_basics_derived_standard', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4fBandsConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1', stepSlug: 'basics'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_basics_derived_standard.png');
  });

  testWidgets('item_edit_immutable', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(detail: w4cPublishedDetail),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_immutable.png');
  });

  testWidgets('item_edit_not_found', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(
        detailError: const AppFailure(
          statusCode: 404,
          code: 'NOT_FOUND',
          messageKey: 'error.generic',
        ),
      ),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_not_found.png');
  });

  testWidgets('item_edit_basics_legacy', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(config: w4c1LegacyConfig),
      messages: itemEditTestMessages,
      child: const ItemEditPage(itemId: 'item-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_basics_legacy.png');
  });

  // C3-03 assembled-save feedback: a 409 conflict offers only reload; a 422
  // groups field issues per step with a jump chip each.
  testWidgets('item_edit_save_feedback_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ItemDraftSaveBanners(
          conflict: true,
          issueChips: const <ItemDraftIssueChip>[
            ItemDraftIssueChip(
              slug: 'content',
              label: 'Source content',
              count: 2,
            ),
            ItemDraftIssueChip(
              slug: 'bands',
              label: 'Measurement bands',
              count: 1,
            ),
          ],
          conflictMessage: 'Something went wrong. Try again.',
          reloadLabel: 'Refresh',
          issuesMessage: 'Something went wrong. Try again.',
          onReload: () {},
          onIssueChip: (_) {},
        ),
      ),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_save_feedback_390_rtl.png');
  });

  testWidgets('item_edit_save_feedback_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: itemEditTestMessages,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ItemDraftSaveBanners(
          issueChips: const <ItemDraftIssueChip>[
            ItemDraftIssueChip(slug: 'basics', label: 'Basics', count: 1),
            ItemDraftIssueChip(slug: 'fields', label: 'Issue fields', count: 3),
          ],
          conflictMessage: 'Something went wrong. Try again.',
          reloadLabel: 'Refresh',
          issuesMessage: 'Something went wrong. Try again.',
          onIssueChip: (_) {},
        ),
      ),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/item_edit_save_feedback_1440.png');
  });
}
