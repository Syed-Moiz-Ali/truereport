import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/templates/template_builder_page.dart';
import 'package:platform_admin_app/src/features/templates/templates_page.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'checklist_test.dart';
import 'templates_test.dart';

/// Production bundle for [code] (per-language templates shots, W11).
Map<String, String> _loadBundle(String code) {
  Map<String, dynamic> load(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  // Production merge order: common bundle under platform-admin bundle.
  final merged = <String, dynamic>{
    ...load('../../../server/src/main/resources/i18n/common/$code.json'),
    ...load(
      '../../../server/src/main/resources/i18n/platform_admin/$code.json',
    ),
  };
  return merged.map((key, value) => MapEntry(key, value as String));
}

void main() {
  List<Override> overrides({
    List<PlatformTemplateSummary>? templates,
    List<PlatformTemplateSummary>? pendingTemplates,
    PlatformTemplateSummary? detail,
    PlatformTemplateVersion? version,
    Object? error,
    bool neverComplete = false,
    Map<String, String>? messages,
  }) => platformBaseOverrides(
    messages: messages ?? templatesTestMessages,
    extra: [
      masterTemplatesProvider.overrideWith((_) {
        if (neverComplete) {
          return Completer<List<PlatformTemplateSummary>>().future;
        }
        if (error != null) return Future.error(error);
        return Future.value(templates ?? w5TemplatesFixture);
      }),
      masterTemplatesByStatusProvider.overrideWith(
        (_, status) async => pendingTemplates ?? const <PlatformTemplateSummary>[],
      ),
      masterTemplateDetailProvider.overrideWith(
        (_, id) async => detail ?? w5TemplatesFixture.first,
      ),
      masterTemplateVersionProvider.overrideWith(
        (_, k) async => k.versionId == 'tv-1'
            ? w5PublishedVersionFixture
            : (version ?? w5DraftVersionFixture),
      ),
      categoriesProvider.overrideWith((_) async => w4aCategoriesFixture),
      itemsProvider.overrideWith(
        (_, _) async => <PlatformItem>[
          ...fixtureItems,
          PlatformItem.fromJson(const <String, dynamic>{
            'id': 'item-2',
            'stableCode': 'COOLANT_LEVEL',
            'categoryId': 'cat-1',
            'label': 'Coolant level',
            'status': 'PUBLISHED',
          }),
        ],
      ),
    ],
  );

  testWidgets('templates_pending_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(pendingTemplates: [w5PendingSummaryFixture]),
      messages: templatesTestMessages,
      child: const TemplatesPage(initialStatus: 'PENDING_APPROVAL'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_pending_1440.png');
  });

  testWidgets('templates_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_390.png');
  });

  testWidgets('templates_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_390_rtl.png');
  });

  testWidgets('templates_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_390_200.png');
  });

  testWidgets('templates_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_1024.png');
  });

  testWidgets('templates_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_1440.png');
  });

  testWidgets('templates_1440_es', (tester) async {
    final spanish = _loadBundle('es');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('es'),
      overrides: overrides(messages: spanish),
      messages: spanish,
      child: const TemplatesPage(),
    );
    expect(find.text('Plantillas mundiales'), findsWidgets);
    expect(find.text('Crear plantilla'), findsWidgets);
    expect(find.text('Plantillas inspección'), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_1440_es.png');
  });

  testWidgets('templates_1440_fr', (tester) async {
    final french = _loadBundle('fr');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('fr'),
      overrides: overrides(messages: french),
      messages: french,
      child: const TemplatesPage(),
    );
    expect(find.text('Modèles globaux'), findsWidgets);
    expect(find.text('Créer un modèle'), findsWidgets);
    expect(find.text("Modèles d'inspection"), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_1440_fr.png');
  });

  testWidgets('templates_1440_ar', (tester) async {
    final arabic = _loadBundle('ar');
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      locale: const Locale('ar'),
      overrides: overrides(messages: arabic),
      messages: arabic,
      child: const TemplatesPage(),
    );
    expect(find.text('النماذج العالمية'), findsWidgets);
    expect(find.text('نماذج التفتيش'), findsWidgets);
    expect(find.text('نموذج الخلق'), findsWidgets);
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_1440_ar.png');
  });

  testWidgets('templates_loading', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(neverComplete: true),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_loading.png');
  });

  testWidgets('templates_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(templates: const []),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_empty.png');
  });

  testWidgets('templates_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(initialQuery: 'nonexistent'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_no_results.png');
  });

  testWidgets('templates_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(
        error: const AppFailure(
          statusCode: 500,
          code: 'ERR',
          messageKey: 'state.error',
        ),
      ),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/templates_error.png');
  });

  testWidgets('template_create_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplatesPage(),
    );
    await tester.tap(find.byKey(const Key('templates-create')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_create_sheet.png');
  });

  testWidgets('template_builder_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_390.png');
  });

  testWidgets('template_builder_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_390_rtl.png');
  });

  testWidgets('template_builder_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_1440.png');
  });

  testWidgets('template_builder_versions', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_versions.png');
  });

  testWidgets('template_builder_read_only', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(
        templateId: 'tpl-1',
        initialVersionId: 'tv-1',
      ),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_read_only.png');
  });

  testWidgets('template_publish_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    await tester.tap(find.byKey(const Key('template-builder-primary')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_publish_sheet.png');
  });

  testWidgets('template_builder_add_item', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides(),
      messages: templatesTestMessages,
      child: const TemplateBuilderPage(templateId: 'tpl-1'),
    );
    expect(
      find.byKey(const Key('template-cat-add-item-ENGINE_BAY')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('template-cat-add-item-ENGINE_BAY')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/template_builder_add_item.png');
  });
}
