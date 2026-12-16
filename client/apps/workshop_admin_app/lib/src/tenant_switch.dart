import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Every provider that caches branch-scoped data (M1-06). Keep this list in
/// sync when a branch-scoped provider is added: the switch protocol
/// invalidates the whole list so no cache entry survives into another branch.
final List<ProviderOrFamily> tenantScopedProviders = <ProviderOrFamily>[
  // admin_providers.dart (branch-scoped only; master/reference data and the
  // language providers are platform-wide and stay singleton).
  staffProvider,
  workshopCategoriesProvider,
  publishedItemsProvider,
  templatesProvider,
  templateDetailProvider,
  templateVersionOptionsProvider,
  templateVersionProvider,
  reportProvider,
  reportDeliveriesProvider,
  deliveryReadinessProvider,
  deliveryJobReadinessProvider,
  // workshop_job_providers.dart
  availableTemplatesProvider,
  jobTemplateDetailProvider,
  cleanJobsProvider,
  cleanJobProvider,
  cleanJobCountsProvider,
  workshopDashboardProvider,
  jobAssignmentsProvider,
  jobReviewProvider,
  publishChecklistProvider,
  publicLinkProvider,
  jobQrProvider,
  jobDocumentsProvider,
  notificationsProvider,
  jobHistoryPageProvider,
  jobSubmissionsProvider,
];

/// Where a session should land after a switch: branch screens need an active
/// branch, so ORG scope goes to the branch chooser first.
String tenantLanding(Session session) {
  return session.effectiveScope == AuthScope.org
      ? selectBranchLocation
      : '/workshop/overview';
}

/// Narrow re-homing port so the protocol is testable without GoRouter.
abstract class TenantRehoming {
  void go(String location);
}

class GoRouterRehoming implements TenantRehoming {
  GoRouterRehoming(this._ref);

  final Ref _ref;

  @override
  void go(String location) => _ref.read(adminRouterProvider).go(location);
}

final tenantRehomingProvider = Provider<TenantRehoming>(
  (ref) => GoRouterRehoming(ref),
);

/// The M1-06 switch protocol, in one place:
///
/// 1. call the select endpoint (server re-binds the refresh family and
///    issues a fresh access token),
/// 2. persist the new session (the repository does; the session provider
///    is the single source of truth for the active key),
/// 3. invalidate every tenant-scoped provider as a reload (the UI shows the
///    loading state, never the previous branch's values),
/// 4. reset the router closure's jobs-query memory,
/// 5. re-home to the landing for the new scope.
class TenantSwitch {
  TenantSwitch(this._ref);

  final Ref _ref;

  AuthController get _auth => _ref.read(authControllerProvider.notifier);

  /// Switches org; a single-branch org is auto-selected so today's users
  /// need no extra step (mirrors the server login auto-select rule).
  Future<Session?> switchOrganisation(String organisationId) async {
    final session = await _auth.selectOrganisation(organisationId);
    if (session == null) {
      return null;
    }
    final branches = branchesForOrganisation(session, organisationId);
    if (branches.length == 1) {
      return switchWorkshop(
        branches.single.workshopId,
        organisationId: organisationId,
      );
    }
    await _afterSelection(session);
    return session;
  }

  Future<Session?> switchWorkshop(
    String workshopId, {
    String? organisationId,
  }) async {
    final activeOrganisation =
        organisationId ??
        _ref.read(authControllerProvider).value?.activeOrganisationId;
    final session = await _auth.selectWorkshop(
      workshopId,
      organisationId: activeOrganisation,
    );
    if (session == null) {
      return null;
    }
    await _afterSelection(session);
    return session;
  }

  Future<void> _afterSelection(Session session) async {
    for (final provider in tenantScopedProviders) {
      _ref.invalidate(provider, asReload: true);
    }
    _ref.read(jobsQueryMemoryProvider).reset();
    _ref.read(tenantRehomingProvider).go(tenantLanding(session));
  }
}

final tenantSwitchProvider = Provider<TenantSwitch>((ref) => TenantSwitch(ref));
