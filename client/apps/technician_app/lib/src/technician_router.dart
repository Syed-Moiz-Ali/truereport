import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';

import 'features/auth/signin/technician_sign_in_page.dart';
import 'features/inspection/item_sheet_page.dart';
import 'features/inspection/job_board_page.dart';
import 'features/jobs/new_job/new_job_page.dart';
import 'ui/torque/torque_tokens.dart';

import 'package:technician_app/src/features/jobs/bay_home_page.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/features/shell/technician_shell.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/features/review/signature_screen.dart';
import 'package:technician_app/src/features/review/signoff_screen.dart';
import 'package:technician_app/src/features/sync/sync_conflict_page.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';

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

/// Pure route guard for the technician app, kept separate so the three
/// audited cases can be pinned without booting the whole app.
@visibleForTesting
String? technicianRedirect({
  required bool loading,
  required Session? session,
  required String location,
}) {
  if (loading) {
    return null;
  }
  if (session == null) {
    return location == '/signin' ? null : '/signin';
  }
  if (session.role != Role.technician) {
    return location == '/unauthorized' ? null : '/unauthorized';
  }
  return location == '/signin' ? '/jobs' : null;
}

final technicianRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: '/signin',
    refreshListenable: refresh,
    // QB-6: unknown routes render an explicit 404 with a way home instead of
    // an indefinite blank loader.
    errorBuilder: (context, state) =>
        _TechnicianNotFoundPage(location: state.uri.path),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      return technicianRedirect(
        loading: auth.isLoading && !auth.hasError,
        // A failed restore is signed out. Riverpod keeps the previous value
        // available on an error state; using it here left the app on a
        // protected screen while every request 401'd.
        session: auth.hasError ? null : auth.value,
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: '/signin',
        builder: (context, state) => const TechnicianSignInPage(),
      ),
      // Two tabs, one IndexedStack: jobs and the technician's own screen.
      // Sync is reached from the profile, not from the dock.
      ShellRoute(
        builder: (context, state, child) => TechnicianShell(
          index: state.uri.path.startsWith('/profile') ? 1 : 0,
        ),
        routes: [
          GoRoute(
            path: '/jobs',
            builder: (context, state) => const TechnicianBayPage(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const TechnicianProfilePage(),
          ),
        ],
      ),
      GoRoute(
        path: '/sync',
        builder: (context, state) => const TechnicianSyncPage(),
      ),
      GoRoute(
        path: '/inbox',
        builder: (context, state) => const NotificationInboxPage(),
      ),
      GoRoute(
        path: '/sync/conflicts/:id',
        builder: (context, state) =>
            TechnicianConflictPage(conflictId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/new',
        builder: (context, state) => const NewJobPage(),
      ),
      GoRoute(
        path: '/jobs/:id',
        builder: (context, state) =>
            TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/items/:itemCode',
        pageBuilder: (context, state) {
          final reducedMotion = MediaQuery.disableAnimationsOf(context);
          return CustomTransitionPage<void>(
            key: state.pageKey,
            opaque: false,
            barrierDismissible: false,
            transitionDuration: reducedMotion
                ? Duration.zero
                : TorqueTokens.motionSlow,
            reverseTransitionDuration: reducedMotion
                ? Duration.zero
                : TorqueTokens.motionBase,
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  if (reducedMotion) return child;
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: TorqueTokens.easeEnter,
                    reverseCurve: TorqueTokens.easeExit,
                  );
                  return FadeTransition(
                    opacity: curved,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
            child: ItemSheetPage(
              jobId: state.pathParameters['id']!,
              itemCode: state.pathParameters['itemCode']!,
            ),
          );
        },
      ),
      GoRoute(
        path: '/jobs/:id/summary',
        builder: (context, state) =>
            TechnicianSummaryPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/signature',
        builder: (context, state) =>
            TechnicianSignaturePage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/completed',
        builder: (context, state) =>
            TechnicianCompletedPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => const _TechnicianUnauthorizedPage(),
      ),
    ],
  );
});

class _TechnicianUnauthorizedPage extends ConsumerWidget {
  const _TechnicianUnauthorizedPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    return AppScaffold(
      appBar: AppBar(title: Text(t(TechnicianKeys.technicianHomeTitle))),
      body: Center(
        child: Padding(
          padding: EdgeInsetsDirectional.all(context.spacing.lg),
          child: EmptyState(
            title: t(TechnicianKeys.error),
            body: t(TechnicianKeys.signInSubtitle),
            icon: Icons.lock_outline,
            action: AppButton(
              label: t(TechnicianKeys.signOut),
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

/// QB-6 404: unknown technician route. Offers a way home instead of a blank
/// loader; keeps the bad path in the message for support.
class _TechnicianNotFoundPage extends StatelessWidget {
  const _TechnicianNotFoundPage({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return AppScaffold(
      appBar: AppBar(title: Text(t(TechnicianKeys.technicianHomeTitle))),
      body: Center(
        child: Padding(
          padding: EdgeInsetsDirectional.all(context.spacing.lg),
          child: EmptyState(
            title: '404',
            body: '${t(CommonKeys.emptyTitle)}\n$location',
            icon: Icons.search_off_outlined,
            action: AppButton(
              label: t(CommonKeys.buttonBack),
              onPressed: () => context.go('/jobs'),
              variant: AppButtonVariant.tonal,
            ),
          ),
        ),
      ),
    );
  }
}
