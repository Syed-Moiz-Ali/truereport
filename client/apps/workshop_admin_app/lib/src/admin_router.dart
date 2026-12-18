import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/auth/branch_selection_page.dart';
import 'package:workshop_admin_app/src/features/auth/workshop_login_page.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/jobs/jobs_tab.dart';
import 'package:workshop_admin_app/src/features/jobs/publish/job_publish_page.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/features/jobs/review/job_review_page.dart';
import 'package:workshop_admin_app/src/features/jobs/setup/job_setup_page.dart';
import 'package:workshop_admin_app/src/features/notifications/notifications_page.dart';
import 'package:workshop_admin_app/src/features/onboarding/signup_wizard_page.dart';
import 'package:workshop_admin_app/src/features/overview/overview_page.dart';
import 'package:workshop_admin_app/src/features/reports/job_report_page.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_page.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integrations_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_create_form_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_dossier_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/features/templates/template_builder_page.dart';
import 'package:workshop_admin_app/src/features/templates/template_version_view_page.dart';
import 'package:workshop_admin_app/src/features/templates/templates_tab.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';

/// ORG-scope landing: a branch must be chosen before branch screens
/// (branch endpoints reject ORG tokens, M1 spec §G.2).
const String selectBranchLocation = '/workshop/select-branch';

/// M7-03 public signup routes: reachable signed out, left once signed in.
const String signupLocation = '/signup';
const String signupVerifyLocation = '/signup/verify';

/// True for the signup wizard routes (M7-03).
bool isSignupLocation(String location) =>
    location == signupLocation || location == signupVerifyLocation;

/// Router-closure memory for the jobs query restore.
///
/// M1-06: resettable from the switch protocol so a filter/query from the
/// previous branch cannot be replayed into the new one.
class JobsQueryMemory {
  String lastPath = '';
  Map<String, String> lastJobsQuery = const <String, String>{};

  void reset() {
    lastPath = '';
    lastJobsQuery = const <String, String>{};
  }
}

final jobsQueryMemoryProvider = Provider<JobsQueryMemory>(
  (ref) => JobsQueryMemory(),
);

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

/// Pure route guard for the workshop app (M1-01, widened in M1-06),
/// extracted from the router closure so the role/landing decisions are
/// unit-testable. The stateful jobs-query restore stays in the router (it
/// needs the closure's [JobsQueryMemory] and runs only when this returns
/// null for a workshop-app role).
@visibleForTesting
String? workshopRedirect({
  required bool loading,
  required Session? session,
  required String location,
}) {
  if (loading) {
    return null;
  }
  if (session == null) {
    if (location == '/signin' || isSignupLocation(location)) {
      return null;
    }
    return '/signin';
  }
  if (!isWorkshopAppRole(session.role)) {
    return location == '/unauthorized' ? null : '/unauthorized';
  }
  // ORG scope has no active branch yet: every branch screen would 403
  // server-side, so branch selection comes first.
  if (session.effectiveScope == AuthScope.org) {
    return location == selectBranchLocation ? null : selectBranchLocation;
  }
  // Signed-in landing resolves to the routed Overview tab; unknown paths
  // fall through to the 404 (QB-6) instead of being swallowed.
  if (location == '/signin' ||
      isSignupLocation(location) ||
      location == '/' ||
      location == '/workshop' ||
      location == selectBranchLocation) {
    return WorkshopSection.overview.location;
  }
  return null;
}

final adminRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);
  // Shared with the switch protocol (M1-06) so a branch switch can clear it.
  final memory = ref.read(jobsQueryMemoryProvider);
  return GoRouter(
    initialLocation: '/signin',
    refreshListenable: refresh,
    // QB-6: unknown routes render an explicit 404 with a way home instead of
    // an indefinite blank loader.
    errorBuilder: (context, state) => _NotFoundPage(location: state.uri.path),
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      // A failed restore is signed out. Riverpod keeps the previous value on
      // an error state; trusting it left the app on a protected screen while
      // every request 401'd instead of returning to sign-in.
      final session = auth.hasError ? null : auth.value;
      // Use the actual path: for unknown routes matchedLocation is empty,
      // which would otherwise hide the 404 behind a home redirect.
      final location = state.uri.path;
      if (auth.isLoading && !auth.hasError) {
        return null; // no restore side effects while auth is resolving
      }
      final decision = workshopRedirect(
        loading: auth.isLoading && !auth.hasError,
        session: session,
        location: location,
      );
      if (decision != null) {
        if (decision == WorkshopSection.overview.location) {
          memory.lastPath = decision;
        }
        return decision;
      }
      // Only a workshop-app role reaches here with a null decision
      // (signed-out on /signin also returns null): preserve the jobs-query
      // restore.
      if (session == null || !isWorkshopAppRole(session.role)) {
        return null;
      }
      final prevPath = memory.lastPath;
      memory.lastPath = location;
      if (location == WorkshopSection.jobs.location) {
        if (prevPath.startsWith('${WorkshopSection.jobs.location}/') &&
            state.uri.queryParameters.isEmpty &&
            memory.lastJobsQuery.isNotEmpty) {
          return Uri(
            path: WorkshopSection.jobs.location,
            queryParameters: memory.lastJobsQuery,
          ).toString();
        }
        memory.lastJobsQuery = Map<String, String>.from(
          state.uri.queryParameters,
        );
      } else if (!location.startsWith('${WorkshopSection.jobs.location}/')) {
        memory.lastJobsQuery = const <String, String>{};
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/signin',
        builder: (context, state) => const WorkshopLoginPage(),
      ),
      GoRoute(
        path: signupLocation,
        builder: (context, state) => const SignupWizardPage(),
        routes: [
          // The emailed link is {PUBLIC_BASE_URL}/signup/verify?token=... -
          // the web app resolves it directly; mobile has no deep-link handler
          // (F-41), so the wizard also accepts a pasted token.
          GoRoute(
            path: 'verify',
            builder: (context, state) => SignupWizardPage(
              initialToken: state.uri.queryParameters['token'],
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/workshop',
        redirect: (context, state) => WorkshopSection.overview.location,
      ),
      ShellRoute(
        builder: (context, state, child) =>
            WorkshopAdminShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/workshop/overview',
            builder: (context, state) => OverviewPage(
              onOpenJobs: () => context.go(WorkshopSection.jobs.location),
              onOpenNewJob: () => context.go('/workshop/jobs/new'),
              onOpenJobsStatus: (status) => context.go(
                Uri(
                  path: WorkshopSection.jobs.location,
                  queryParameters: {'status': status},
                ).toString(),
              ),
              onOpenStaff: () => context.go(WorkshopSection.staff.location),
              onOpenTemplates: () =>
                  context.go(WorkshopSection.templates.location),
            ),
          ),
          GoRoute(
            path: '/workshop/jobs',
            builder: (context, state) {
              var qp = state.uri.queryParameters;
              if (state.uri.path != WorkshopSection.jobs.location) {
                qp = memory.lastJobsQuery;
              } else if (memory.lastPath.startsWith(
                    '${WorkshopSection.jobs.location}/',
                  ) &&
                  qp.isEmpty &&
                  memory.lastJobsQuery.isNotEmpty) {
                final restored = Map<String, String>.from(memory.lastJobsQuery);
                memory.lastPath = WorkshopSection.jobs.location;
                qp = restored;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) {
                    context.replace(
                      Uri(
                        path: WorkshopSection.jobs.location,
                        queryParameters: restored,
                      ).toString(),
                    );
                  }
                });
              }
              return JobsTab(
                initialStatus: qp['status'] ?? '',
                initialQuery: qp['q'] ?? '',
                initialPage: int.tryParse(qp['page'] ?? '') ?? 0,
              );
            },
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const JobSetupPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    JobRecordPage(jobId: state.pathParameters['id'] ?? ''),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) =>
                        JobSetupPage(jobId: state.pathParameters['id'] ?? ''),
                  ),
                  GoRoute(
                    path: 'review',
                    builder: (context, state) =>
                        JobReviewPage(jobId: state.pathParameters['id'] ?? ''),
                  ),
                  GoRoute(
                    path: 'publish',
                    builder: (context, state) =>
                        JobPublishPage(jobId: state.pathParameters['id'] ?? ''),
                  ),
                  GoRoute(
                    path: 'report',
                    builder: (context, state) => JobReportPage(
                      jobId: state.pathParameters['id'] ?? '',
                      returnTo: state.uri.queryParameters['from'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/workshop/staff',
            builder: (context, state) {
              final qp = state.uri.queryParameters;
              return StaffTab(
                initialQuery: qp['q'] ?? '',
                initialRole: qp['role'] ?? '',
              );
            },
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const StaffCreateFormPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => StaffDossierPage(
                  memberId: state.pathParameters['id'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/workshop/templates',
            builder: (context, state) {
              final qp = state.uri.queryParameters;
              return TemplatesTab(
                initialQuery: qp['q'] ?? '',
                initialStatus: qp['status'] ?? '',
                initialScope: qp['scope'] ?? '',
              );
            },
            routes: [
              GoRoute(
                path: 'new',
                builder: (context, state) => const TemplateBuilderPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => TemplateBuilderPage(
                  templateId: state.pathParameters['id'],
                  autoDraft: state.uri.queryParameters['autoDraft'] == 'true',
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => TemplateBuilderPage(
                      templateId: state.pathParameters['id'],
                      autoDraft:
                          state.uri.queryParameters['autoDraft'] == 'true',
                    ),
                  ),
                  GoRoute(
                    path: 'versions/:versionId',
                    builder: (context, state) => TemplateVersionPage(
                      templateId: state.pathParameters['id'] ?? '',
                      versionId: state.pathParameters['versionId'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/workshop/settings',
            builder: (context, state) => const WorkshopSettingsPage(),
            routes: [
              GoRoute(
                path: 'billing',
                builder: (context, state) => WorkshopBillingPage(
                  onBack: () => context.go('/workshop/settings'),
                ),
              ),
              GoRoute(
                path: 'integrations',
                builder: (context, state) => IntegrationsPage(
                  onBack: () => context.go('/workshop/settings'),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/workshop/notifications',
            builder: (context, state) => const NotificationsPage(),
          ),
        ],
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => const _UnauthorizedPage(),
      ),
      GoRoute(
        path: selectBranchLocation,
        builder: (context, state) => const BranchSelectionPage(),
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
