import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/profile/platform_admins_page.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

PlatformAccount _account(
  String id,
  String name,
  String email, {
  String status = 'ACTIVE',
}) {
  return PlatformAccount(
    userId: id,
    displayName: name,
    email: email,
    emailMasked: email,
    role: 'PLATFORM_ADMIN',
    status: status,
    workshopId: null,
    primary: false,
    invitationExpiresAt: null,
  );
}

class _RecordingPlatformAdminsApi implements PlatformAdminApi {
  List<PlatformAccount> admins = <PlatformAccount>[
    _account('admin-a', 'Platform Admin A', 'platform@truereport.test'),
    _account('admin-b', 'Platform Admin B', 'platform.b@truereport.test'),
  ];

  final List<({String email, String displayName, String temporaryPassword})>
  createCalls =
      <({String email, String displayName, String temporaryPassword})>[];

  final List<({String userId, String reason})> disableCalls =
      <({String userId, String reason})>[];

  @override
  Future<List<PlatformAccount>> platformAdmins() async => admins;

  @override
  Future<PlatformAccount> createPlatformAdmin({
    required String email,
    required String displayName,
    required String temporaryPassword,
  }) async {
    createCalls.add((
      email: email,
      displayName: displayName,
      temporaryPassword: temporaryPassword,
    ));
    final created = _account('admin-new', displayName, email);
    admins = <PlatformAccount>[...admins, created];
    return created;
  }

  @override
  Future<PlatformAccount> disablePlatformAdmin(
    String userId,
    String reason,
  ) async {
    disableCalls.add((userId: userId, reason: reason));
    admins = admins
        .map(
          (admin) => admin.userId == userId
              ? _account(
                  admin.userId,
                  admin.displayName,
                  admin.email,
                  status: 'DISABLED',
                )
              : admin,
        )
        .toList(growable: false);
    return admins.firstWhere((admin) => admin.userId == userId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<void> _pumpAdmins(WidgetTester tester, _RecordingPlatformAdminsApi api) {
  return pumpShot(
    tester,
    overrides: platformBaseOverrides(
      extra: <Override>[platformApiProvider.overrideWithValue(api)],
    ),
    child: const PlatformAdminsPage(),
  );
}

Finder _field(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(TextField));

void main() {
  testWidgets('lists platform admins with status pills', (tester) async {
    final api = _RecordingPlatformAdminsApi();
    await _pumpAdmins(tester, api);

    expect(find.text('Platform admins'), findsWidgets);
    expect(find.text('Platform Admin A'), findsOneWidget);
    expect(find.text('platform@truereport.test'), findsOneWidget);
    expect(find.text('Platform Admin B'), findsOneWidget);
    expect(find.text('platform.b@truereport.test'), findsOneWidget);
    expect(find.text('Active'), findsNWidgets(2));
    expect(
      find.byKey(const Key('platform-admin-disable-admin-b')),
      findsOneWidget,
    );
  });

  testWidgets('invite validates then creates a platform admin', (tester) async {
    final api = _RecordingPlatformAdminsApi();
    await _pumpAdmins(tester, api);

    await tester.tap(find.byKey(const Key('platform-admins-invite')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('platform-admin-invite-sheet')),
      findsOneWidget,
    );

    await tester.enterText(_field('platform-admin-invite-name'), 'Second Bee');
    await tester.enterText(
      _field('platform-admin-invite-email'),
      'not-an-email',
    );
    await tester.enterText(_field('platform-admin-invite-password'), 'Fix2#1');
    await tester.enterText(
      _field('platform-admin-invite-confirm'),
      'Fix2Admin#999',
    );
    await tester.tap(find.byKey(const Key('platform-admin-invite-submit')));
    await tester.pump();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 12 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(api.createCalls, isEmpty);

    await tester.enterText(
      _field('platform-admin-invite-email'),
      'second.bee@truereport.test',
    );
    await tester.enterText(
      _field('platform-admin-invite-password'),
      'Fix2Admin#12345',
    );
    await tester.enterText(
      _field('platform-admin-invite-confirm'),
      'Fix2Admin#12345',
    );
    await tester.tap(find.byKey(const Key('platform-admin-invite-submit')));
    await tester.pumpAndSettle();

    expect(api.createCalls.length, 1);
    expect(api.createCalls.first.email, 'second.bee@truereport.test');
    expect(api.createCalls.first.displayName, 'Second Bee');
    expect(find.byKey(const Key('platform-admin-invite-sheet')), findsNothing);
    expect(find.text('Second Bee'), findsOneWidget);
  });

  testWidgets('disable asks for a reason before calling the API', (
    tester,
  ) async {
    final api = _RecordingPlatformAdminsApi();
    await _pumpAdmins(tester, api);

    await tester.tap(find.byKey(const Key('platform-admin-disable-admin-b')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-reason-sheet')), findsOneWidget);
    expect(api.disableCalls, isEmpty);

    // Empty reason is rejected by the sheet itself.
    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pump();
    expect(find.text('This field is required.'), findsOneWidget);
    expect(api.disableCalls, isEmpty);

    await tester.enterText(_field('sheet-reason-field'), 'Rotating approvers');
    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pumpAndSettle();

    expect(api.disableCalls.length, 1);
    expect(api.disableCalls.first.userId, 'admin-b');
    expect(api.disableCalls.first.reason, 'Rotating approvers');
    expect(find.text('Disabled'), findsOneWidget);
    expect(
      find.byKey(const Key('platform-admin-disable-admin-b')),
      findsNothing,
    );
  });
}
