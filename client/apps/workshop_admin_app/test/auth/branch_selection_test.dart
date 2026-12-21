import 'dart:async';

import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/auth/branch_selection_page.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/tenant_switch.dart';

import '../support/shot.dart';

/// REC-04 (INT-01): the select-branch chooser lists the server directory
/// (`GET /api/v1/org/branches`), not the session memberships. Memberships are
/// only the offline/API-failure fallback, and choosing a branch keeps the
/// M1-06 select-workshop protocol.

const Map<String, String> _messages = <String, String>{
  'wsBranch': 'Branch',
  'workshopAdminTitle': 'Workshop Admin',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retry': 'Retry',
  'signInSubtitle': 'Use your workshop account.',
  'signOut': 'Sign out',
  'role.orgOwner': 'Organisation owner',
  'role.orgAdmin': 'Organisation admin',
  'role.areaManager': 'Area manager',
  'role.workshopAdmin': 'Workshop admin',
};

const List<TransferBranch> _serverBranches = <TransferBranch>[
  TransferBranch(id: 'ws-server-1', name: 'Server One'),
  TransferBranch(id: 'ws-server-2', name: 'Server Two'),
];

Session _session({
  String? oid = 'org-a',
  String? wid,
  AuthScope? scope,
  List<Membership> memberships = const <Membership>[],
  List<OrganisationMembership> organisations = const <OrganisationMembership>[],
}) {
  return Session(
    accessToken: 'token-old',
    refreshToken: 'refresh-keep',
    user: const User(
      id: 'u-1',
      email: 'owner@truereport.test',
      displayName: 'Owner',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: memberships,
    organisations: organisations,
    activeOrganisationId: oid,
    activeWorkshopId: wid,
    scope: scope,
  );
}

/// ORG-scope org owner with one branch membership.
Session _orgSession({
  Role role = Role.orgOwner,
  List<Membership>? memberships,
}) {
  return _session(
    scope: AuthScope.org,
    organisations: <OrganisationMembership>[
      OrganisationMembership(id: 'org-a', name: 'Org A', role: role),
    ],
    memberships:
        memberships ??
        <Membership>[
          const Membership(
            workshopId: 'ws-member',
            workshopName: 'Member branch',
            role: Role.orgOwner,
            organisationId: 'org-a',
          ),
        ],
  );
}

class _ChooserAuth extends AuthController {
  _ChooserAuth(this._current);

  Session _current;
  final List<String> calls = <String>[];

  @override
  Future<Session?> build() async => _current;

  @override
  Future<Session?> selectWorkshop(
    String workshopId, {
    String? organisationId,
  }) async {
    calls.add('select-workshop:$workshopId:${organisationId ?? ''}');
    _current = _session(
      oid: organisationId ?? _current.activeOrganisationId,
      wid: workshopId,
      scope: AuthScope.workshop,
      memberships: _current.memberships,
      organisations: _current.organisations,
    );
    state = AsyncData(_current);
    return _current;
  }

  @override
  Future<void> signOut() async {
    calls.add('sign-out');
    state = const AsyncData(null);
  }
}

class _RecordingRehoming implements TenantRehoming {
  final List<String> locations = <String>[];

  @override
  void go(String location) => locations.add(location);
}

/// Directory fake: the endpoint the chooser must read. Every other AdminApi
/// member is unused by this screen.
class _BranchDirectoryApi implements AdminApi {
  _BranchDirectoryApi({List<TransferBranch>? branches, this.error})
    : branches = branches ?? const <TransferBranch>[];

  List<TransferBranch> branches;
  Object? error;
  Completer<List<TransferBranch>>? pending;
  int calls = 0;

  @override
  Future<List<TransferBranch>> transferBranches() {
    calls++;
    final gate = pending;
    if (gate != null) {
      return gate.future;
    }
    final failure = error;
    if (failure != null) {
      return Future<List<TransferBranch>>.error(failure);
    }
    return Future<List<TransferBranch>>.value(branches);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

class _Harness {
  _Harness({required this.auth, required this.rehoming, required this.api});

  final _ChooserAuth auth;
  final _RecordingRehoming rehoming;
  final _BranchDirectoryApi api;
}

Future<_Harness> _pumpChooser(
  WidgetTester tester, {
  _BranchDirectoryApi? api,
  _ChooserAuth? auth,
}) async {
  final directory = api ?? _BranchDirectoryApi(branches: _serverBranches);
  final controller = auth ?? _ChooserAuth(_orgSession());
  final rehoming = _RecordingRehoming();
  await pumpShot(
    tester,
    size: const Size(560, 900),
    messages: _messages,
    overrides: <Override>[
      authControllerProvider.overrideWith(() => controller),
      adminApiProvider.overrideWithValue(directory),
      tenantRehomingProvider.overrideWithValue(rehoming),
    ],
    child: const BranchSelectionPage(),
  );
  return _Harness(auth: controller, rehoming: rehoming, api: directory);
}

void main() {
  group('branch chooser directory (REC-04)', () {
    testWidgets('lists server branches that are not session memberships', (
      tester,
    ) async {
      final harness = await _pumpChooser(tester);

      expect(find.byKey(const Key('branch-selection-list')), findsOneWidget);
      expect(
        find.byKey(const Key('branch-option-ws-server-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('branch-option-ws-server-2')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('branch-option-ws-member')), findsNothing);
      expect(harness.api.calls, greaterThanOrEqualTo(1));
    });

    testWidgets('area manager sees only the server-filtered subset', (
      tester,
    ) async {
      await _pumpChooser(
        tester,
        auth: _ChooserAuth(
          _orgSession(
            role: Role.areaManager,
            memberships: <Membership>[
              const Membership(
                workshopId: 'ws-assigned',
                workshopName: 'Assigned',
                role: Role.areaManager,
                organisationId: 'org-a',
              ),
              const Membership(
                workshopId: 'ws-unassigned',
                workshopName: 'Unassigned',
                role: Role.areaManager,
                organisationId: 'org-a',
              ),
            ],
          ),
        ),
        api: _BranchDirectoryApi(
          branches: const <TransferBranch>[
            TransferBranch(id: 'ws-assigned', name: 'Assigned'),
          ],
        ),
      );

      expect(
        find.byKey(const Key('branch-option-ws-assigned')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('branch-option-ws-unassigned')),
        findsNothing,
      );
    });

    testWidgets('offline failure falls back to memberships with a retry', (
      tester,
    ) async {
      await _pumpChooser(
        tester,
        api: _BranchDirectoryApi(error: Exception('offline')),
      );

      expect(find.byKey(const Key('branch-selection-error')), findsOneWidget);
      expect(find.byKey(const Key('branch-option-ws-member')), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      // Never blank: the fallback list is the same list surface.
      expect(find.byKey(const Key('branch-selection-list')), findsOneWidget);
    });

    testWidgets('retry re-fetches the directory', (tester) async {
      final api = _BranchDirectoryApi(error: Exception('offline'));
      await _pumpChooser(tester, api: api);
      expect(find.byKey(const Key('branch-selection-error')), findsOneWidget);

      api.error = null;
      api.branches = _serverBranches;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('branch-selection-error')), findsNothing);
      expect(
        find.byKey(const Key('branch-option-ws-server-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('branch-option-ws-server-2')),
        findsOneWidget,
      );
    });

    testWidgets('error without memberships still offers retry and sign out', (
      tester,
    ) async {
      await _pumpChooser(
        tester,
        auth: _ChooserAuth(_orgSession(memberships: const <Membership>[])),
        api: _BranchDirectoryApi(error: Exception('offline')),
      );

      expect(find.byKey(const Key('branch-selection-error')), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('empty directory shows the empty state, not a blank page', (
      tester,
    ) async {
      await _pumpChooser(
        tester,
        api: _BranchDirectoryApi(branches: const <TransferBranch>[]),
      );

      expect(find.byKey(const Key('branch-selection-empty')), findsOneWidget);
      expect(find.byKey(const Key('branch-selection-list')), findsNothing);
    });

    testWidgets('loading state while the directory is pending', (tester) async {
      final api = _BranchDirectoryApi();
      api.pending = Completer<List<TransferBranch>>();
      await _pumpChooser(tester, api: api);

      expect(find.byKey(const Key('branch-selection-loading')), findsOneWidget);

      api.pending!.complete(_serverBranches);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('branch-selection-loading')), findsNothing);
      expect(
        find.byKey(const Key('branch-option-ws-server-1')),
        findsOneWidget,
      );
    });

    testWidgets('choosing a server branch still calls select-workshop', (
      tester,
    ) async {
      final harness = await _pumpChooser(tester);

      await tester.tap(find.byKey(const Key('branch-option-ws-server-1')));
      await tester.pumpAndSettle();

      // M1-06: the select endpoint re-binds the session, then the protocol
      // re-homes to the branch landing.
      expect(harness.auth.calls, <String>['select-workshop:ws-server-1:org-a']);
      expect(harness.rehoming.locations, <String>['/workshop/overview']);
    });
  });
}
