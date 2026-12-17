import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/generated_localizations.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/audit/audit_page.dart';
import 'package:platform_admin_app/src/features/billing/billing_console_page.dart';
import 'package:platform_admin_app/src/features/billing/billing_record_page.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_page.dart';
import 'package:platform_admin_app/src/features/documents/document_types_page.dart';
import 'package:platform_admin_app/src/features/governance/config_health_page.dart';
import 'package:platform_admin_app/src/features/localization/translation_review_page.dart';
import 'package:platform_admin_app/src/features/master_library/categories_screen.dart';
import 'package:platform_admin_app/src/features/master_library/item_create_page.dart';
import 'package:platform_admin_app/src/features/master_library/item_edit_page.dart';
import 'package:platform_admin_app/src/features/master_library/master_library_screen.dart';
import 'package:platform_admin_app/src/features/master_library/option_sets_page.dart';
import 'package:platform_admin_app/src/features/profile/platform_admins_page.dart';
import 'package:platform_admin_app/src/features/profile/profile_page.dart';
import 'package:platform_admin_app/src/features/templates/template_builder_page.dart';
import 'package:platform_admin_app/src/features/templates/templates_page.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_form.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_record_page.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';

import 'overrides.dart';

/// Section route each console page used to pass to its own shell.
///
/// M1-07 hoisted the shell to the router; direct page mounts (tests and
/// shots) keep the exact chrome they rendered before by wrapping the page
/// in [PtShell] at its former route. Dialogs, sheets, components and pages
/// outside the console (sign-in) stay unwrapped.
const Map<Type, String> _pageShellRoutes = <Type, String>{
  DashboardPage: '/dashboard',
  WorkshopsScreen: '/workshops',
  WorkshopRecordPage: '/workshops',
  WorkshopFormPage: '/workshops',
  MasterLibraryScreen: '/checklist/items',
  ItemCreatePage: '/checklist/items',
  ItemEditPage: '/checklist/items',
  CategoriesScreen: '/checklist/categories',
  OptionSetsPage: '/checklist/option-sets',
  TemplatesPage: '/checklist/templates',
  TemplateBuilderPage: '/checklist/templates',
  ConfigHealthPage: '/checklist/items',
  TranslationReviewPage: '/configuration/translations',
  DocumentTypesPage: '/reports/document-types',
  ProfilePage: '/profile',
  PlatformAdminsPage: '/profile/admins',
  AuditLogPage: '/audit-log',
  BillingConsolePage: '/billing',
  BillingRecordPage: '/billing',
};

/// Wraps console pages in the shell they used to own; other children mount
/// as-is. See [_pageShellRoutes].
Widget shellHosted(Widget child) {
  final route = _pageShellRoutes[child.runtimeType];
  if (route == null) return child;
  return PtShell(currentRoute: route, child: child);
}

/// Pumps [child] inside a real-font [MaterialApp] with [platformTheme()],
/// [UiStringsScope], [ProviderScope], fixed DPR (1.0), [size], [locale], and
/// [textScale].
Future<void> pumpShot(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(1440, 900),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  List<Override> overrides = const <Override>[],
  Map<String, String>? messages,
  bool bundled = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  setRemoteEnglish(loadPlatformEnglishBundle());
  final strings = messages == null
      ? UiStrings.fromRemoteEnglish(platformShellMessages)
      : UiStrings.fromRemoteEnglish(messages);

  final materialApp = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: platformTheme(),
    locale: locale,
    supportedLocales: bundled
        ? bundledSupportedLocales
        : const <Locale>[
            Locale('en'),
            Locale('ar'),
            Locale('es'),
            Locale('fr'),
          ],
    localizationsDelegates: bundled
        ? const <LocalizationsDelegate<dynamic>>[
            CommonLocalizations.delegate,
            PlatformAdminLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ]
        : const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: shellHosted(child),
  );

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: overrides,
      // Bundled mode (L2-01): serve the real bridge UiStrings from
      // uiStringsProvider (callers pass bundledStrings overrides).
      child: bundled
          ? Consumer(
              builder: (context, ref, _) => UiStringsScope(
                strings: ref.watch(uiStringsProvider),
                child: materialApp,
              ),
            )
          : UiStringsScope(strings: strings, child: materialApp),
    ),
  );
  await tester.pumpAndSettle();
}

/// Fails when any rendered [Text] carries empty/whitespace data — the
/// signature of a missing bundle key (UiStrings returns '') or an empty
/// value leaking into the tree. Texts under placeholder semantics are
/// excluded: [SizedBox] spacers and decorative placeholder bays from shared
/// packages (e.g. the auth sign-in photo bay), whose empty texts are layout
/// scaffolding, not copy. Failure output includes each empty Text's
/// ancestor chain.
void expectNoEmptyText(WidgetTester tester) {
  final failures = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data;
    if (data == null || data.trim().isNotEmpty) continue;
    var excluded = false;
    final chain = <String>[];
    element.visitAncestorElements((ancestor) {
      final typeName = ancestor.widget.runtimeType.toString();
      chain.add(typeName);
      if (ancestor.widget is SizedBox ||
          typeName.contains('Placeholder') ||
          typeName == '_BayPhoto') {
        excluded = true;
      }
      return chain.length < 80;
    });
    if (excluded) continue;
    failures.add(
      'Empty Text (data: "$data") under: ${chain.reversed.join(' < ')}',
    );
  }
  expect(
    failures,
    isEmpty,
    reason: 'Empty/whitespace Text widgets:\n${failures.join('\n')}',
  );
}

/// Asserts that the root widget matches [golden] via [matchesGoldenFile].
Future<void> expectShot(WidgetTester tester, String golden) async {
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}
