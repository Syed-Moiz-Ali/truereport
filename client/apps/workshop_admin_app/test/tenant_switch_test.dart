import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/tenant_switcher.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/tenant_switch.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

/// M1-06 switch protocol: the session provider is the single source of truth
/// for the (oid,wid) tenant key. A switch must (1) call the select endpoint,
/// (2) persist the new session, (3) reload every tenant-keyed provider under
/// the NEW key (never serving the old branch's values), (4) reset the router
/// closure's jobs-query memory and (5) re-home to the new scope's landing.

Session _session({
  String access = 'token-old',
  String? oid,
  String? wid,
  AuthScope? scope,
  List<OrganisationMembership> organisations = const <OrganisationMembership>[],
  List<Membership>? memberships,
}) {
  return Session(
    accessToken: access,
    refreshToken: 'refresh-keep',
    user: const User(
      id: 'u-1',
      email: 'owner@truereport.test',
      displayName: 'Owner',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships:
        memberships ??
        <Membership>[
          Membership(
            workshopId: wid ?? 'ws-old',
            workshopName: 'Old branch',
            role: Role.orgOwner,
            organisationId: oid ?? 'org-a',
          ),
        ],
    organisations: organisations,
    activeOrganisationId: oid,
    activeWorkshopId: wid,
    scope: scope,
  );
}

class _RecordingAuth extends AuthController {
  _RecordingAuth(this._current);

  Session _current;
  final List<String> calls = <String>[];

  @override
  Future<Session?> build() async => _current;

  @override
  Future<Session?> selectOrganisation(String organisationId) async {
    calls.add('select-organisation:$organisationId');
    final branches = _current.memberships
        .where((m) => m.organisationId == organisationId)
        .toList(growable: false);
    _current = _sessionWith(
      oid: organisationId,
      wid: null,
      scope: AuthScope.org,
      memberships: branches,
    );
    state = AsyncData(_current);
    return _current;
  }

  @override
  Future<Session?> selectWorkshop(
    String workshopId, {
    String? organisationId,
  }) async {
    calls.add('select-workshop:$workshopId:${organisationId ?? ''}');
    _current = _sessionWith(
      oid: organisationId,
      wid: workshopId,
      scope: AuthScope.workshop,
    );
    state = AsyncData(_current);
    return _current;
  }

  Session _sessionWith({
    required String? oid,
    required String? wid,
    required AuthScope scope,
    List<Membership>? memberships,
  }) {
    return _session(
      access: 'token-new',
      oid: oid,
      wid: wid,
      scope: scope,
      organisations: _current.organisations,
      memberships: memberships ?? _current.memberships,
    );
  }
}

class _RecordingRehoming implements TenantRehoming {
  final List<String> locations = <String>[];

  @override
  void go(String location) => locations.add(location);
}

/// Branch-scoped probe: computes from the tenant key exactly like the app's
/// providers do (one `tenantKeyProvider` watch at the top).
final List<TenantKey> _probeFetches = <TenantKey>[];
final _probeProvider = FutureProvider.autoDispose<String>((ref) async {
  final key = ref.watch(tenantKeyProvider);
  _probeFetches.add(key);
  return 'data-${key.workshopId ?? key.organisationId}';
});

ProviderContainer _container({
  required AuthController Function() auth,
  required _RecordingRehoming rehoming,
  required JobsQueryMemory memory,
}) {
  final container = ProviderContainer.test(
    overrides: [
      authControllerProvider.overrideWith(auth),
      tenantRehomingProvider.overrideWithValue(rehoming),
      jobsQueryMemoryProvider.overrideWithValue(memory),
    ],
  );
  return container;
}

const _orgA = OrganisationMembership(
  id: 'org-a',
  name: 'Org A',
  role: Role.orgOwner,
);
const _orgB = OrganisationMembership(
  id: 'org-b',
  name: 'Org B',
  role: Role.orgOwner,
);

List<Membership> _twoBranchesOfOrgB() => <Membership>[
  const Membership(
    workshopId: 'ws-b1',
    workshopName: 'B one',
    role: Role.orgOwner,
    organisationId: 'org-b',
  ),
  const Membership(
    workshopId: 'ws-b2',
    workshopName: 'B two',
    role: Role.orgOwner,
    organisationId: 'org-b',
  ),
];

void main() {
  setUp(_probeFetches.clear);

  test('branch switch reloads tenant-keyed providers under the new key, never serving the old values', () async {
    final auth = _RecordingAuth(
      _session(oid: 'org-a', wid: 'ws-old', scope: AuthScope.workshop),
    );
    final rehoming = _RecordingRehoming();
    final memory = JobsQueryMemory()
      ..lastPath = '/workshop/jobs/job-1'
      ..lastJobsQuery = <String, String>{'status': 'PENDING_REVIEW'};
    final container = _container(
      auth: () => auth,
      rehoming: rehoming,
      memory: memory,
    );
    await container.read(authControllerProvider.future);
    final subscription = container.listen(_probeProvider, (_, _) {});
    addTearDown(subscription.close);

    expect(await container.read(_probeProvider.future), 'data-ws-old');

    await container.read(tenantSwitchProvider).switchWorkshop('ws-new');

    // Reload, not refresh: the rendered state is loading, not stale data.
    final during = container.read(_probeProvider);
    expect(during.isLoading, isTrue);
    expect(
      during.when(
        data: (value) => value,
        loading: () => 'loading',
        error: (_, _) => 'error',
      ),
      'loading',
    );

    expect(await container.read(_probeProvider.future), 'data-ws-new');
    expect(_probeFetches.map((key) => key.workshopId), <String?>[
      'ws-old',
      'ws-new',
    ]);
    // Token swap recorded by the fake auth controller.
    expect(auth.calls, <String>['select-workshop:ws-new:org-a']);
    expect(auth.state.value?.accessToken, 'token-new');
    // Router closure memory is cleared for the new branch.
    expect(memory.lastPath, isEmpty);
    expect(memory.lastJobsQuery, isEmpty);
    expect(rehoming.locations, <String>['/workshop/overview']);
  });

  test(
    'org switch with several branches re-homes to the branch chooser',
    () async {
      final auth = _RecordingAuth(
        _session(
          oid: 'org-a',
          wid: 'ws-old',
          scope: AuthScope.workshop,
          organisations: const <OrganisationMembership>[_orgA, _orgB],
          memberships: _twoBranchesOfOrgB(),
        ),
      );
      final rehoming = _RecordingRehoming();
      final container = _container(
        auth: () => auth,
        rehoming: rehoming,
        memory: JobsQueryMemory(),
      );

      final switched = await container
          .read(tenantSwitchProvider)
          .switchOrganisation('org-b');

      expect(auth.calls, <String>['select-organisation:org-b']);
      expect(switched?.activeOrganisationId, 'org-b');
      expect(switched?.activeWorkshopId, isNull);
      expect(switched?.effectiveScope, AuthScope.org);
      expect(rehoming.locations, <String>['/workshop/select-branch']);
    },
  );

  test('org switch with a single branch auto-selects it', () async {
    final auth = _RecordingAuth(
      _session(
        oid: 'org-a',
        wid: 'ws-old',
        scope: AuthScope.workshop,
        organisations: const <OrganisationMembership>[_orgA, _orgB],
        memberships: <Membership>[
          const Membership(
            workshopId: 'ws-b1',
            workshopName: 'B one',
            role: Role.orgOwner,
            organisationId: 'org-b',
          ),
        ],
      ),
    );
    final rehoming = _RecordingRehoming();
    final container = _container(
      auth: () => auth,
      rehoming: rehoming,
      memory: JobsQueryMemory(),
    );

    await container.read(tenantSwitchProvider).switchOrganisation('org-b');

    expect(auth.calls, <String>[
      'select-organisation:org-b',
      'select-workshop:ws-b1:org-b',
    ]);
    final branchKey = container.read(tenantKeyProvider);
    expect(branchKey.organisationId, 'org-b');
    expect(branchKey.workshopId, 'ws-b1');
    expect(rehoming.locations, <String>['/workshop/overview']);
  });

  group('TenantSwitcher', () {
    Future<void> pumpSwitcher(
      WidgetTester tester, {
      required AuthController Function() auth,
      required _RecordingRehoming rehoming,
    }) async {
      final container = ProviderContainer.test(
        overrides: [
          authControllerProvider.overrideWith(auth),
          tenantRehomingProvider.overrideWithValue(rehoming),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: wsTheme(),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(24),
                child: TenantSwitcher(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('workshop admin sees no switcher at all', (tester) async {
      await pumpSwitcher(
        tester,
        auth: () => _RecordingAuth(
          _session(
            wid: 'ws-1',
            memberships: const <Membership>[
              Membership(
                workshopId: 'ws-1',
                workshopName: 'Branch',
                role: Role.workshopAdmin,
              ),
            ],
          ),
        ),
        rehoming: _RecordingRehoming(),
      );
      expect(find.byKey(const Key('tenant-org-switcher')), findsNothing);
      expect(find.byKey(const Key('tenant-branch-switcher')), findsNothing);
    });

    testWidgets(
      'management user gets a branch switcher listing served branches',
      (tester) async {
        final rehoming = _RecordingRehoming();
        final auth = _RecordingAuth(
          _session(
            oid: 'org-b',
            wid: 'ws-b1',
            scope: AuthScope.workshop,
            organisations: const <OrganisationMembership>[
              OrganisationMembership(
                id: 'org-b',
                name: 'Org B',
                role: Role.areaManager,
              ),
            ],
            memberships: _twoBranchesOfOrgB(),
          ),
        );
        await pumpSwitcher(tester, auth: () => auth, rehoming: rehoming);

        // One organisation: no org selector, only the branch switcher.
        expect(find.byKey(const Key('tenant-org-switcher')), findsNothing);
        expect(find.byKey(const Key('tenant-branch-switcher')), findsOneWidget);

        await tester.tap(find.byKey(const Key('tenant-branch-switcher')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tenant-branch-ws-b1')), findsOneWidget);
        expect(find.byKey(const Key('tenant-branch-ws-b2')), findsOneWidget);
        // Never an unassigned branch the API did not serve.
        expect(
          find.byKey(const Key('tenant-branch-ws-unassigned')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('tenant-branch-ws-b2')));
        await tester.pumpAndSettle();
        expect(auth.calls, <String>['select-workshop:ws-b2:org-b']);
        expect(rehoming.locations, <String>['/workshop/overview']);
      },
    );

    testWidgets('multi-org owner gets an org selector', (tester) async {
      await pumpSwitcher(
        tester,
        auth: () => _RecordingAuth(
          _session(
            oid: 'org-a',
            wid: 'ws-old',
            scope: AuthScope.workshop,
            organisations: const <OrganisationMembership>[_orgA, _orgB],
          ),
        ),
        rehoming: _RecordingRehoming(),
      );
      expect(find.byKey(const Key('tenant-org-switcher')), findsOneWidget);
    });
  });

  group('tenant scope helpers', () {
    Session session(Role role) => _session(
      wid: 'ws-active',
      memberships: <Membership>[
        const Membership(
          workshopId: 'ws-first',
          workshopName: 'First',
          role: Role.technician,
        ),
        Membership(workshopId: 'ws-active', workshopName: 'Active', role: role),
      ],
    );

    test('only management org roles can switch', () {
      Session withOrgRole(Role role) => _session(
        oid: 'org-a',
        organisations: <OrganisationMembership>[
          OrganisationMembership(id: 'org-a', name: 'Org A', role: role),
        ],
      );
      expect(canSwitchTenant(withOrgRole(Role.orgOwner)), isTrue);
      expect(canSwitchTenant(withOrgRole(Role.orgAdmin)), isTrue);
      expect(canSwitchTenant(withOrgRole(Role.areaManager)), isTrue);
      expect(canSwitchTenant(withOrgRole(Role.workshopAdmin)), isFalse);
      expect(canSwitchTenant(withOrgRole(Role.technician)), isFalse);
      expect(canSwitchTenant(null), isFalse);
    });

    test('active branch wins over the first membership', () {
      expect(activeWorkshopName(session(Role.workshopAdmin)), 'Active');
    });

    test('branch list is exactly what the API served', () {
      final served = session(Role.areaManager);
      final branches = branchesForOrganisation(served, null);
      expect(branches.map((branch) => branch.workshopId), <String>[
        'ws-first',
        'ws-active',
      ]);
      // An unassigned branch is never invented by the client.
      expect(
        branches.any((branch) => branch.workshopId == 'ws-unassigned'),
        isFalse,
      );
    });
  });
}
