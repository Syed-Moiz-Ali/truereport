import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/profile/profile_page.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';

import '../support/shot.dart';
import 'profile_test.dart';

// Fixed timestamp so the audit meta line in goldens never drifts by the minute.
final List<PlatformAuditEvent> _fixedAuditEvents = <PlatformAuditEvent>[
  PlatformAuditEvent.fromJson(const <String, dynamic>{
    'id': 'aud-fixed',
    'action': 'WORKSHOP_CREATED',
    'entityType': 'WORKSHOP',
    'entityId': 'ws-1',
    'actorRole': 'PLATFORM_ADMIN',
    'occurredAt': '2026-12-02T18:50:00Z',
    'reasonCode': 'ONBOARDING',
    'metadataJson': '{"name":"Al Rashid Motors"}',
  }),
];

void main() {
  testWidgets('profile_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_390.png');
  });

  testWidgets('profile_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_390_rtl.png');
  });

  testWidgets('profile_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_390_200.png');
  });

  testWidgets('profile_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_768.png');
  });

  testWidgets('profile_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 900),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_1024.png');
  });

  testWidgets('profile_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_1440.png');
  });

  testWidgets('profile_password_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    await tester.tap(find.byKey(const Key('profile-change-password')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_password_sheet.png');
  });

  testWidgets('profile_seed_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    await tester.ensureVisible(find.byKey(const Key('profile-seed')));
    await tester.tap(find.byKey(const Key('profile-seed')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_seed_sheet.png');
  });

  testWidgets('profile_signout_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      messages: w8aTestMessages,
      overrides: w8aOverrides(auditEvents: _fixedAuditEvents),
      child: const ProfilePage(),
    );
    await tester.tap(find.byKey(const Key('profile-sign-out')));
    await tester.pumpAndSettle();
    expectNoEmptyText(tester);
    await expectShot(tester, 'goldens/profile_signout_sheet.png');
  });
}
