import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/audit/audit_log_screen.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_page.dart';
import 'package:platform_admin_app/src/features/documents/document_types_screen.dart';
import 'package:platform_admin_app/src/features/governance/config_health_screen.dart';
import 'package:platform_admin_app/src/features/languages/languages_screen.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_screen.dart';
import 'package:platform_admin_app/src/features/master_library/categories_screen.dart';
import 'package:platform_admin_app/src/features/master_library/item_create_page.dart';
import 'package:platform_admin_app/src/features/master_library/master_item_editor_screen.dart';
import 'package:platform_admin_app/src/features/master_library/master_library_screen.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_screen.dart';
import 'package:platform_admin_app/src/features/settings/platform_profile_screen.dart';
import 'package:platform_admin_app/src/features/templates/template_builder_screen.dart';
import 'package:platform_admin_app/src/features/templates/templates_screen.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_record_page.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_form.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/platform_router.dart';

import 'support/overrides.dart';

class _DetailApiStub implements PlatformAdminApi {
  @override
  Future<HierarchyWorkshop> workshopDetail(String workshopId) async =>
      fixtureWorkshop;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'Unexpected PlatformAdminApi call in route matrix: ${invocation.memberName}',
  );
}

void main() {
  testWidgets('every platform route resolves cleanly and transitions redirects', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: platformScreenOverrides(
        extra: [platformApiProvider.overrideWithValue(_DetailApiStub())],
      ),
    );
    addTearDown(container.dispose);

    final router = container.read(platformRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromRemoteEnglish(),
          child: MaterialApp.router(
            theme: platformTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final routeAssertions = <String, Finder>{
      '/dashboard': find.byType(DashboardPage),
      '/workshops': find.byType(WorkshopsScreen),
      '/workshops/new': find.byType(WorkshopFormPage),
      '/workshops/ws-1/edit': find.byType(WorkshopFormPage),
      '/workshops/ws-1': find.byType(WorkshopRecordPage),
      '/checklist/items': find.byType(MasterLibraryScreen),
      '/checklist/items/new': find.byType(ItemCreatePage),
      '/checklist/items/item-1/edit': find.byType(MasterItemEditorScreen),
      '/checklist/categories': find.byType(CategoriesScreen),
      '/checklist/option-sets': find.byType(OptionSetsScreen),
      '/checklist/templates': find.byType(TemplatesScreen),
      '/checklist/templates/tpl-1': find.byType(TemplateBuilderScreen),
      '/checklist/health': find.byType(ConfigHealthScreen),
      '/configuration/translations': find.byType(TranslationReviewScreen),
      '/reports/document-types': find.byType(DocumentTypesScreen),
      '/profile': find.byType(PlatformProfileScreen),
      '/profile/languages': find.byType(LanguagesScreen),
      '/audit-log': find.byType(AuditLogScreen),
      '/no-such-route-404': find.text('404'),
    };

    for (final entry in routeAssertions.entries) {
      router.go(entry.key);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Route ${entry.key} threw an exception',
      );
      expect(
        entry.value,
        findsOneWidget,
        reason: 'Route ${entry.key} did not render expected widget',
      );
    }

    // Hidden transitions route redirects to /profile when workflowEditingEnabled is false.
    router.go('/configuration/transitions');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(router.routeInformationProvider.value.uri.path, '/profile');
    expect(find.byType(PlatformProfileScreen), findsOneWidget);
  });
}
