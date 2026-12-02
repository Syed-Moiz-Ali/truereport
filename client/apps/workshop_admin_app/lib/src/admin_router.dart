import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';

/// Notifies GoRouter to re-run `redirect` when auth state changes.
///
/// The router instance itself is created ONCE. Recreating GoRouter on every
/// auth change (via `ref.watch`) disposes the current page, which wiped the
/// sign-in form text and swallowed the error message on failed logins.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}

final adminRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/signin',
    refreshListenable: refresh,
    // QB-6: unknown routes render an explicit 404 with a way home instead of
    // an indefinite blank loader.
    errorBuilder: (context, state) => _NotFoundPage(location: state.uri.path),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoading && !auth.hasError) {
        return null;
      }
      // A failed restore is signed out. Riverpod keeps the previous value on
      // an error state; trusting it left the app on a protected screen while
      // every request 401'd instead of returning to sign-in.
      final session = auth.hasError ? null : auth.value;
      // Use the actual path: for unknown routes matchedLocation is empty,
      // which would otherwise hide the 404 behind a home redirect.
      final location = state.uri.path;
      if (session == null) {
        return location == '/signin' ? null : '/signin';
      }
      if (session.role == Role.workshopAdmin) {
        // Signed-in landing resolves to the routed Overview tab; unknown paths
        // fall through to the 404 below (QB-6) instead of being swallowed.
        if (location == '/signin' ||
            location == '/' ||
            location == '/workshop') {
          return WorkshopSection.overview.location;
        }
        return null;
      }
      return location == '/unauthorized' ? null : '/unauthorized';
    },
    routes: [
      GoRoute(
        path: '/signin',
        builder: (context, state) => const WorkshopLoginPage(),
      ),
      // Every dock tab owns a URL. Switching tabs is a route change, so the
      // address bar, Back/Forward and a reload always show the same section.
      GoRoute(
        path: '/workshop',
        redirect: (context, state) => state.uri.path == '/workshop'
            ? WorkshopSection.overview.location
            : null,
        routes: [
          for (final section in WorkshopSection.values)
            GoRoute(
              path: section.slug,
              builder: (context, state) =>
                  WorkshopAdminHomePage(section: section),
            ),
        ],
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => const _UnauthorizedPage(),
      ),
    ],
  );
});

class _UnauthorizedPage extends ConsumerWidget {
  const _UnauthorizedPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    return AppScaffold(
      appBar: AppBar(title: Text(t(WorkshopAdminKeys.appTitle))),
      body: Center(
        child: Padding(
          padding: EdgeInsetsDirectional.all(context.spacing.lg),
          child: EmptyState(
            title: t(WorkshopAdminKeys.error),
            body: t(WorkshopAdminKeys.signInSubtitle),
            icon: Icons.lock_outline,
            action: AppButton(
              label: t(WorkshopAdminKeys.signOut),
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
              variant: AppButtonVariant.tonal,
            ),
          ),
        ),
      ),
    );
  }
}

/// QB-6 404: unknown workshop route with a way home.
class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return AppScaffold(
      appBar: AppBar(title: Text(t(WorkshopAdminKeys.appTitle))),
      body: Center(
        child: Padding(
          padding: EdgeInsetsDirectional.all(context.spacing.lg),
          child: EmptyState(
            title: '404',
            body: '${t(CommonKeys.emptyTitle)}\n$location',
            icon: Icons.search_off_outlined,
            action: AppButton(
              label: t(CommonKeys.buttonBack),
              onPressed: () => context.go('/workshop'),
              variant: AppButtonVariant.tonal,
            ),
          ),
        ),
      ),
    );
  }
}
