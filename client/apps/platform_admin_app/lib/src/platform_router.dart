import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';

import 'features/auth/platform_login_page.dart';
import 'features/audit/audit_page.dart';
import 'features/billing/billing_console_page.dart';
import 'features/billing/billing_record_page.dart';
import 'features/dashboard/dashboard_page.dart';
import 'features/documents/document_types_page.dart';
import 'features/localization/translation_review_page.dart';
import 'features/master_library/item_create_page.dart';
import 'features/master_library/item_edit_page.dart';
import 'features/master_library/master_library_screen.dart';
import 'features/master_library/categories_screen.dart';
import 'features/master_library/option_sets_page.dart';
import 'features/governance/config_health_page.dart';
import 'features/profile/platform_admins_page.dart';
import 'features/profile/profile_page.dart';
import 'features/templates/template_builder_page.dart';
import 'features/templates/templates_page.dart';
import 'features/workshops/workshop_record_page.dart';
import 'features/workshops/workshops_screen.dart';
import 'features/workshops/workshop_form.dart';
import 'platform_guard.dart';
import 'ui/pt_primitives.dart';
import 'ui/pt_shell.dart';

/// Notifies GoRouter to re-run `redirect` when auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}

/// Legacy taxonomy routes now point at one merged option-sets screen.
///
/// Kept public and pure so the redirect contract is testable without a router.
String? configurationOptionSetsRedirect(Uri uri) {
  switch (uri.path) {
    case '/configuration':
    case '/configuration/statuses':
      return '/checklist/option-sets?tab=statuses';
    case '/configuration/enums':
    case '/configuration/dropdowns':
      return '/checklist/option-sets?tab=enums';
    default:
      return null;
  }
}

List<RouteBase> _buildRoutes() {
  return [
    GoRoute(path: '/', redirect: (_, _) => '/dashboard'),
    GoRoute(
      path: '/signin',
      builder: (context, state) => const PlatformLoginPage(),
    ),
    // M1-07 (P-G3): one shell instance for every console route. The shell
    // reads the location from route state, so deep links, redirects and
    // query restore keep working exactly as before; navigating between
    // console routes only swaps the child, never the rail/dock.
    ShellRoute(
      builder: (context, state, child) =>
          PtShell(currentRoute: state.uri.path, child: child),
      routes: _consoleRoutes(),
    ),
    GoRoute(
      path: '/unauthorized',
      builder: (context, state) => const _PlatformUnauthorizedPage(),
    ),
  ];
}

List<RouteBase> _consoleRoutes() {
  return [
    GoRoute(
      path: '/dashboard',
      builder: (context, state) => const DashboardPage(),
    ),
    GoRoute(
      path: '/workshops',
      builder: (context, state) => WorkshopsScreen(
        initialQuery: state.uri.queryParameters['q'] ?? '',
        initialStatus: state.uri.queryParameters['status'] ?? '',
        initialView: state.uri.queryParameters['view'],
      ),
      routes: [
        // Static children first: go_router matches in order, so 'new'
        // (and the legacy aliases below) must precede ':id'.
        GoRoute(
          path: 'new',
          builder: (context, state) => const WorkshopFormPage(),
        ),
        // Removed staff-registration flow: staff is managed in detail tabs.
        GoRoute(path: 'add-staff', redirect: (_, _) => '/workshops'),
        GoRoute(path: 'register', redirect: (_, _) => '/workshops/new'),
        GoRoute(
          path: 'details',
          redirect: (context, state) {
            final id = state.uri.queryParameters['id'];
            return id == null || id.isEmpty ? '/workshops' : '/workshops/$id';
          },
        ),
        GoRoute(
          path: ':id/edit',
          builder: (context, state) =>
              WorkshopFormPage(workshopId: state.pathParameters['id']),
        ),
        GoRoute(
          path: ':id',
          builder: (context, state) => WorkshopRecordPage(
            workshopId: state.pathParameters['id']!,
            initialTab: state.uri.queryParameters['tab'],
          ),
        ),
      ],
    ),
    GoRoute(path: '/checklist', redirect: (_, _) => '/checklist/items'),
    GoRoute(
      path: '/checklist/items',
      builder: (context, state) => MasterLibraryScreen(
        initialQuery: state.uri.queryParameters['q'] ?? '',
        initialCategory: state.uri.queryParameters['category'] ?? '',
        initialStatus: state.uri.queryParameters['status'] ?? '',
      ),
      routes: [
        GoRoute(
          path: 'new',
          builder: (context, state) => const ItemCreatePage(),
        ),
        GoRoute(
          path: ':id/edit',
          builder: (context, state) => ItemEditPage(
            itemId: state.pathParameters['id'] ?? '',
            stepSlug: state.uri.queryParameters['step'],
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/checklist/categories',
      builder: (context, state) => const CategoriesScreen(),
    ),
    GoRoute(
      path: '/checklist/option-sets',
      builder: (context, state) => OptionSetsPage(
        initialTab: state.uri.queryParameters['tab'],
        initialSetId: state.uri.queryParameters['set'],
        initialQuery: state.uri.queryParameters['q'] ?? '',
        initialKind: state.uri.queryParameters['kind'],
        initialStatus: state.uri.queryParameters['status'],
        initialSort: state.uri.queryParameters['sort'],
      ),
    ),
    GoRoute(
      path: '/checklist/templates',
      builder: (context, state) => TemplatesPage(
        initialQuery: state.uri.queryParameters['q'] ?? '',
        initialStatus: state.uri.queryParameters['status'] ?? '',
        initialView: state.uri.queryParameters['view'] ?? '',
      ),
      routes: [
        GoRoute(
          path: ':id',
          builder: (context, state) => TemplateBuilderPage(
            templateId: state.pathParameters['id']!,
            initialVersionId: state.uri.queryParameters['versionId'],
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/checklist/health',
      builder: (context, state) => ConfigHealthPage(
        initialEntity: state.uri.queryParameters['entity'] ?? '',
      ),
    ),
    GoRoute(
      path: '/configuration',
      redirect: (context, state) => configurationOptionSetsRedirect(state.uri),
    ),
    GoRoute(
      path: '/configuration/statuses',
      redirect: (context, state) => configurationOptionSetsRedirect(state.uri),
    ),
    GoRoute(
      path: '/configuration/enums',
      redirect: (context, state) => configurationOptionSetsRedirect(state.uri),
    ),
    GoRoute(
      path: '/configuration/dropdowns',
      redirect: (context, state) => configurationOptionSetsRedirect(state.uri),
    ),
    // Removed in TRAN.1: redirect (not 404) so old bookmarks land on Profile.
    GoRoute(path: '/configuration/transitions', redirect: (_, _) => '/profile'),
    GoRoute(
      path: '/configuration/translations',
      builder: (context, state) => TranslationReviewPage(
        initialLanguage: state.uri.queryParameters['lang'],
        initialState: state.uri.queryParameters['state'],
        initialEntity: state.uri.queryParameters['entity'],
        initialPage: state.uri.queryParameters['page'],
        initialItem: state.uri.queryParameters['item'],
      ),
    ),
    GoRoute(path: '/reports', redirect: (_, _) => '/reports/document-types'),
    GoRoute(
      path: '/reports/document-types',
      builder: (context, state) => const DocumentTypesPage(),
    ),
    GoRoute(path: '/profile', builder: (context, state) => const ProfilePage()),
    // M3-07 billing console: OWNER+BILLING only (same predicate as the server
    // billing matcher); the organisation record nests under the console route.
    GoRoute(
      path: '/billing',
      builder: (context, state) => const BillingConsolePage(),
      routes: [
        GoRoute(
          path: ':id',
          builder: (context, state) =>
              BillingRecordPage(organisationId: state.pathParameters['id']!),
        ),
      ],
    ),
    GoRoute(
      path: '/profile/admins',
      builder: (context, state) => const PlatformAdminsPage(),
    ),
    // The screen lives at /profile now; keep the old settings URLs working so
    // bookmarks and shared links do not 404.
    GoRoute(path: '/settings', redirect: (_, _) => '/profile'),
    GoRoute(path: '/settings/languages', redirect: (_, _) => '/profile'),
    GoRoute(
      path: '/audit-log',
      builder: (context, state) => AuditLogPage(
        initialQuery: state.uri.queryParameters['q'],
        initialAction: state.uri.queryParameters['action'],
        initialEntity: state.uri.queryParameters['entity'],
        initialRole: state.uri.queryParameters['role'],
        initialFrom: state.uri.queryParameters['from'],
        initialTo: state.uri.queryParameters['to'],
        initialSort: state.uri.queryParameters['sort'],
        initialPage: state.uri.queryParameters['page'],
      ),
    ),
    // Legacy IA redirects (no 404s for bookmarked / deep-linked old routes).
    GoRoute(path: '/master-library', redirect: (_, _) => '/checklist/items'),
    GoRoute(
      path: '/master-library/categories',
      redirect: (_, _) => '/checklist/categories',
    ),
    GoRoute(
      path: '/master-library/option-sets',
      redirect: (_, _) => '/checklist/option-sets',
    ),
    GoRoute(
      path: '/master-library/new',
      redirect: (_, _) => '/checklist/items/new',
    ),
    GoRoute(
      path: '/master-library/:id/edit',
      redirect: (context, state) =>
          '/checklist/items/${state.pathParameters['id']}/edit',
    ),
    GoRoute(path: '/config-health', redirect: (_, _) => '/checklist/health'),
    GoRoute(
      path: '/document-types',
      redirect: (_, _) => '/reports/document-types',
    ),
    GoRoute(path: '/languages', redirect: (_, _) => '/profile'),
    GoRoute(
      path: '/data-catalogues',
      redirect: (_, _) => '/checklist/option-sets',
    ),
    GoRoute(path: '/equipment', redirect: (_, _) => '/checklist/items'),
  ];
}

final platformRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/signin',
    refreshListenable: refresh,
    // QB-6: unknown routes render an explicit 404 with a way home instead of
    // an indefinite blank loader.
    errorBuilder: (context, state) =>
        _PlatformNotFoundPage(location: state.uri.path),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      // A failed restore is signed out. Riverpod keeps the previous value on
      // an error state; trusting it left the app on a protected screen while
      // every request 401'd instead of returning to sign-in.
      final session = auth.hasError ? null : auth.value;
      return platformRedirect(
        loading: auth.isLoading && !auth.hasError,
        session: session,
        location: state.matchedLocation,
        subRole: session?.platformSubRole,
      );
    },
    routes: _buildRoutes(),
  );
});

/// QB-6 404: unknown platform route with a way home.
class _PlatformNotFoundPage extends StatelessWidget {
  const _PlatformNotFoundPage({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings(PlatformAdminKeys.headerTitle))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('404', style: TextStyle(fontSize: 32)),
              const SizedBox(height: 8),
              Text(location, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/dashboard'),
                child: Text(strings(CommonKeys.buttonBack)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// M1-01 (P-G1): a signed-in non-platform account lands here instead of
/// the console. Sign-out returns to /signin via the router redirect.
class _PlatformUnauthorizedPage extends ConsumerWidget {
  const _PlatformUnauthorizedPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = UiStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings(PlatformAdminKeys.headerTitle))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: PtEmpty(
            key: const Key('platform-unauthorized'),
            icon: Icons.lock_outline,
            title: strings(PlatformAdminKeys.unauthorizedTitle),
            message: strings(PlatformAdminKeys.unauthorizedBody),
            action: PtButton(
              label: strings(CommonKeys.buttonSignOut),
              variant: PtButtonVariant.tonal,
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
          ),
        ),
      ),
    );
  }
}
