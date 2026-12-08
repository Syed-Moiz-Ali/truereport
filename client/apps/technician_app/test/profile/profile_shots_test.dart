/// Real-font golden screenshots for J9: Pit Lane profile pass and settings.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'shot-token',
    refreshToken: 'shot-refresh',
    user: User(
      id: 'tech-17',
      email: 'omar.haddad@truereport.test',
      displayName: 'Omar Haddad',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
  );
}

class _LongSignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'shot-token',
    refreshToken: 'shot-refresh',
    user: User(
      id: 'tech-18',
      email: 'abdulrahman.al.hashimi@truereport-workshops.ae',
      displayName: 'Abdulrahman Mohammed Al Hashimi',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-2',
        workshopName: 'Al Quoz Auto Care — Premium Diagnostics & Body Shop',
        role: Role.technician,
      ),
    ],
  );
}

class _TwoLanguages extends UiMessageController {
  _TwoLanguages(super.client);

  @override
  UiMessageState build() => const UiMessageState(
    manifest: UiMessageManifest(
      defaultLanguage: 'en',
      namespaceVersions: <String, int>{},
      languages: <UiMessageLanguage>[
        UiMessageLanguage(code: 'en', direction: 'ltr', nativeName: 'English'),
        UiMessageLanguage(code: 'ar', direction: 'rtl', nativeName: 'العربية'),
      ],
    ),
    activeLanguage: 'en',
    ready: true,
  );
}

const Map<String, String> _enBundle = <String, String>{
  'technicianProfileTitle': 'Profile',
  'roleTechnician': 'Technician',
  'technicianSyncTitle': 'Sync',
  'technicianSyncChange': '{count} change',
  'technicianSyncChanges': '{count} changes',
  'technicianSyncQueuedChanges': 'Queued changes',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncStateConflict': 'Conflict',
  'technicianSyncPending': 'Pending sync',
  'technicianSessionSyncPending': 'Sync pending',
  'technicianAllSynced': 'No changes waiting to sync',
  'successSynced': 'Synced',
  'technicianOfflineQueued': 'Saved on this phone. It will sync when online.',
  'technicianSyncOffline': 'Offline',
  'settingsLanguage': 'Language',
  'jobsNotificationsTab': 'Notifications',
  'technicianInboxTitle': 'Inbox',
  'technicianInboxUnread': '{count} unread',
  'signOut': 'Sign out',
  'technicianSignOutBody': 'You will need to sign in again to open your queue.',
  'appTitle': 'TrueReport',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianProfileTitle': 'الملف الشخصي',
  'roleTechnician': 'فني',
  'technicianSyncTitle': 'المزامنة',
  'technicianSyncChange': '{count} تعديل',
  'technicianSyncChanges': '{count} تغييرات',
  'technicianSyncQueuedChanges': 'التعديلات المنتظرة',
  'technicianSyncConflictsCount': '{count} تعارضات',
  'technicianSyncStateConflict': 'تعارض',
  'technicianSyncPending': 'بانتظار المزامنة',
  'technicianSessionSyncPending': 'مزامنة معلقة',
  'technicianAllSynced': 'لا توجد تعديلات بانتظار المزامنة',
  'successSynced': 'تمت المزامنة',
  'technicianOfflineQueued': 'محفوظ على هذا الهاتف. ستتم المزامنة عند الاتصال.',
  'technicianSyncOffline': 'غير متصل',
  'settingsLanguage': 'اللغة',
  'jobsNotificationsTab': 'الإشعارات',
  'technicianInboxTitle': 'الوارد',
  'technicianInboxUnread': '{count, plural, =1{1 غير مقروء} other{{count} غير مقروءة}}',
  'signOut': 'تسجيل الخروج',
  'technicianSignOutBody': 'ستحتاج إلى تسجيل الدخول مرة أخرى لفتح قائمتك.',
  'appTitle': 'TrueReport',
};

const _allSynced = SyncQueueStatus(pending: 0, failed: 0, conflicts: 0);

Future<void> _shot(
  WidgetTester tester, {
  required Size size,
  required String name,
  AuthController Function() auth = _SignedIn.new,
  SyncQueueStatus sync = _allSynced,
  bool online = true,
  int unreadCount = 2,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);

  final notifications = [
    for (var i = 0; i < unreadCount; i++)
      <String, dynamic>{
        'id': 'n-$i',
        'type': 'JOB_ASSIGNED',
        'readAt': null,
        'createdAt': '2026-12-07T06:00:00Z',
        'payloadJson': '{}',
      },
  ];

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(auth),
        connectivityProvider.overrideWith((ref) => Stream<bool>.value(online)),
        syncQueueStatusProvider.overrideWith((ref) async => sync),
        technicianUnreadNotificationsCountProvider.overrideWithValue(
          notifications.where((row) => row['readAt'] == null).length,
        ),
        languageSelectionProvider(technicianUiMessageClient)
            .overrideWith(() => _TwoLanguages(technicianUiMessageClient)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const TechnicianProfilePage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('profile_390', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390',
      sync: const SyncQueueStatus(pending: 2, failed: 1, conflicts: 0),
    );
  });

  testWidgets('profile_390_offline', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390_offline',
      online: false,
      sync: const SyncQueueStatus(pending: 2, failed: 0, conflicts: 0),
    );
  });

  testWidgets('profile_390_conflicts', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390_conflicts',
      sync: const SyncQueueStatus(pending: 1, failed: 0, conflicts: 2),
    );
  });

  testWidgets('profile_390_long', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390_long',
      auth: _LongSignedIn.new,
    );
  });

  testWidgets('profile_390_rtl', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390_rtl',
      locale: const Locale('ar'),
    );
  });

  testWidgets('profile_390_200', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'profile_390_200',
      textScale: 2.0,
    );
  });

  testWidgets('profile_1440', (tester) async {
    await _shot(
      tester,
      size: const Size(1440, 900),
      name: 'profile_1440',
    );
  });
}
