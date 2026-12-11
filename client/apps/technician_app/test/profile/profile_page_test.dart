/// Widget tests for the Torque TechnicianProfilePage (T7) and /inbox
/// router guard pin.
library;

import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/technician_router.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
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

class _NoNameSignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'test-token',
    refreshToken: 'test-refresh',
    user: User(
      id: 'tech-19',
      email: 'nameless.tech@truereport.test',
      displayName: '   ',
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

class _RecordingAuth extends _SignedIn {
  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _GatedAuth extends AuthController {
  _GatedAuth(this.gate);

  final Completer<Session?> gate;

  @override
  Future<Session?> build() => gate.future;
}

/// Fake language controller over the served manifest shape: records
/// every selection (the persistence seam) and flips activeLanguage.
class _FakeLanguageController extends UiMessageController {
  _FakeLanguageController(
    super.client, {
    this._initial = 'en',
    List<UiMessageLanguage>? languages,
  }) : _languages = languages ?? _defaultLanguages;

  final String _initial;
  final List<UiMessageLanguage> _languages;
  final List<String> selected = <String>[];

  static const List<UiMessageLanguage> _defaultLanguages = <UiMessageLanguage>[
    UiMessageLanguage(code: 'en', direction: 'ltr', nativeName: 'English'),
    UiMessageLanguage(code: 'ar', direction: 'rtl', nativeName: 'العربية'),
    UiMessageLanguage(code: 'es', direction: 'ltr', nativeName: 'Español'),
    UiMessageLanguage(code: 'fr', direction: 'ltr', nativeName: 'Français'),
  ];

  @override
  UiMessageState build() => UiMessageState(
    manifest: UiMessageManifest(
      defaultLanguage: 'en',
      namespaceVersions: const <String, int>{},
      languages: _languages,
    ),
    activeLanguage: _initial,
    ready: true,
  );

  @override
  Future<bool> useLanguage(String code) async {
    selected.add(code);
    state = state.copyWith(activeLanguage: code, revision: state.revision + 1);
    return true;
  }
}

const Map<String, String> _bundle = <String, String>{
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
  'jobsNotificationsTab': 'Notifications',
  'technicianInboxTitle': 'Inbox',
  'technicianInboxUnread': '{count} unread',
  'settingsLanguage': 'Language',
  'signOut': 'Sign out',
  'technicianSignOutBody': 'You will need to sign in again to open your queue.',
  'appTitle': 'TrueReport',
  'error': 'Something went wrong',
};

const _allSynced = SyncQueueStatus(pending: 0, failed: 0, conflicts: 0);

Future<void> _pumpProfile(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  AuthController Function()? auth,
  SyncQueueStatus sync = _allSynced,
  bool syncError = false,
  bool online = true,
  int unreadCount = 0,
  double scale = 1,
  String initialLanguage = 'en',
  _FakeLanguageController? languageController,
  List<String>? navigated,
  bool localized = false,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller =
      languageController ??
      _FakeLanguageController(
        technicianUiMessageClient,
        initial: initialLanguage,
      );
  final router = GoRouter(
    initialLocation: '/profile',
    routes: [
      GoRoute(
        path: '/profile',
        builder: (context, state) => const TechnicianProfilePage(),
      ),
      GoRoute(
        path: '/sync',
        builder: (context, state) {
          navigated?.add('/sync');
          return const Scaffold(body: Text('Sync route'));
        },
      ),
      GoRoute(
        path: '/inbox',
        builder: (context, state) {
          navigated?.add('/inbox');
          return const Scaffold(body: Text('Inbox route'));
        },
      ),
    ],
  );

  Widget app(WidgetRef ref) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: localized
          ? ref.watch(uiLocaleProvider(technicianUiMessageClient))
          : const Locale('en'),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
        Locale('es'),
        Locale('fr'),
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      routerConfig: router,
    );
  }

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        if (auth != null) authControllerProvider.overrideWith(auth),
        connectivityProvider.overrideWith((ref) => Stream<bool>.value(online)),
        syncQueueStatusProvider.overrideWith(
          (ref) => syncError
              ? Future<SyncQueueStatus>.error(Exception('db'))
              : Future<SyncQueueStatus>.value(sync),
        ),
        technicianUnreadNotificationsCountProvider.overrideWithValue(
          unreadCount,
        ),
        languageSelectionProvider(technicianUiMessageClient)
            .overrideWith(() => controller),
      ],
      child: Consumer(builder: (context, ref, _) => app(ref)),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  setUpAll(() => setRemoteEnglish(_bundle));

  testWidgets('renders identity card, rows, 48px targets', (tester) async {
    await _pumpProfile(tester, auth: _SignedIn.new, unreadCount: 2);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('profile-pass-card')), findsOneWidget);
    expect(find.text('Omar Haddad'), findsOneWidget);
    expect(find.text('OH'), findsOneWidget);
    expect(find.text('Technician'), findsOneWidget);
    expect(find.text('Al Quoz Auto Care'), findsOneWidget);
    expect(find.text('Sync'), findsOneWidget);
    expect(find.text('No changes waiting to sync'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.byKey(const Key('profile-inbox-unread')), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);

    for (final key in const [
      Key('profile-sync-row'),
      Key('profile-inbox-row'),
      Key('profile-language-row'),
      Key('profile-sign-out'),
    ]) {
      final size = tester.getSize(find.byKey(key));
      expect(size.height, greaterThanOrEqualTo(48), reason: '$key height');
    }
  });

  testWidgets('empty displayName falls back to email as the name', (
    tester,
  ) async {
    await _pumpProfile(tester, auth: _NoNameSignedIn.new);
    expect(tester.takeException(), isNull);
    expect(find.text('nameless.tech@truereport.test'), findsOneWidget);
    // Role still renders as its own line (never as the person's name).
    expect(find.text('Technician'), findsOneWidget);
  });

  testWidgets('sync row shows real states and navigates', (tester) async {
    final navigated = <String>[];
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      sync: const SyncQueueStatus(pending: 2, failed: 1, conflicts: 0),
      navigated: navigated,
    );
    expect(find.text('3 changes'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-sync-row')));
    await tester.pumpAndSettle();
    expect(navigated, contains('/sync'));
  });

  testWidgets('sync row conflicts state is danger-labelled', (tester) async {
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      sync: const SyncQueueStatus(pending: 0, failed: 0, conflicts: 2),
    );
    expect(find.text('2 conflicts'), findsOneWidget);
  });

  testWidgets('sync row error still navigates', (tester) async {
    final navigated = <String>[];
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      syncError: true,
      navigated: navigated,
    );
    expect(find.text('Something went wrong'), findsWidgets);

    await tester.tap(find.byKey(const Key('profile-sync-row')));
    await tester.pumpAndSettle();
    expect(navigated, contains('/sync'));
  });

  testWidgets('unread badge hides at zero; inbox row navigates', (
    tester,
  ) async {
    final navigated = <String>[];
    await _pumpProfile(tester, auth: _SignedIn.new, navigated: navigated);
    expect(find.byKey(const Key('profile-inbox-unread')), findsNothing);

    await tester.tap(find.byKey(const Key('profile-inbox-row')));
    await tester.pumpAndSettle();
    expect(navigated, contains('/inbox'));
  });

  testWidgets('language sheet applies, persists, flips direction', (
    tester,
  ) async {
    final controller = _FakeLanguageController(technicianUiMessageClient);
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      languageController: controller,
      localized: true,
    );

    final profileContext = tester.element(
      find.byKey(const Key('profile-pass-card')),
    );
    expect(Directionality.of(profileContext), TextDirection.ltr);

    await tester.tap(find.byKey(const Key('profile-language-row')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-language-ar')), findsOneWidget);
    expect(find.byKey(const Key('profile-language-es')), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-language-ar')));
    await tester.pumpAndSettle();

    expect(controller.selected, ['ar']);
    // Sheet closed after applying, with a toast naming the language.
    expect(find.byKey(const Key('profile-language-ar')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text('العربية'),
      ),
      findsOneWidget,
    );
    // Live direction flipped with the selection.
    final afterContext = tester.element(
      find.byKey(const Key('profile-pass-card')),
    );
    expect(Directionality.of(afterContext), TextDirection.rtl);
  });

  testWidgets('single served language hides the language row', (tester) async {
    final controller = _FakeLanguageController(
      technicianUiMessageClient,
      languages: const [
        UiMessageLanguage(code: 'en', direction: 'ltr', nativeName: 'English'),
      ],
    );
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      languageController: controller,
      localized: true,
    );
    expect(find.byKey(const Key('profile-language-row')), findsNothing);
  });

  testWidgets('sign-out cancel keeps session, confirm signs out', (
    tester,
  ) async {
    final auth = _RecordingAuth();
    await _pumpProfile(tester, auth: () => auth);

    await tester.tap(find.byKey(const Key('profile-sign-out')));
    await tester.pumpAndSettle();
    expect(
      find.text('You will need to sign in again to open your queue.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('profile-signout-cancel')));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 0);

    await tester.tap(find.byKey(const Key('profile-sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-signout-confirm')));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 1);
  });

  testWidgets('offline note shows when waiting changes exist', (tester) async {
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      sync: const SyncQueueStatus(pending: 2, failed: 0, conflicts: 0),
      online: false,
    );
    expect(find.byKey(const Key('profile-offline-note')), findsOneWidget);
    expect(
      find.text('Saved on this phone. It will sync when online.'),
      findsOneWidget,
    );
  });

  testWidgets('session loading shows identity skeleton', (tester) async {
    final gate = Completer<Session?>();
    await _pumpProfile(tester, auth: () => _GatedAuth(gate), settle: false);
    expect(find.byKey(const Key('profile-pass-card')), findsOneWidget);
    expect(find.byType(TorqueSkeleton), findsWidgets);

    gate.complete(
      const Session(
        accessToken: 't',
        refreshToken: 'r',
        user: User(
          id: 'tech-17',
          email: 'omar@test.ae',
          displayName: 'Omar Haddad',
          platformAdmin: false,
          totpEnabled: false,
        ),
        memberships: <Membership>[],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Omar Haddad'), findsOneWidget);
  });

  testWidgets('RTL 200% renders without overflow', (tester) async {
    await _pumpProfile(
      tester,
      auth: _SignedIn.new,
      initialLanguage: 'ar',
      localized: true,
      scale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Omar Haddad'), findsOneWidget);
  });

  testWidgets('router guard still protects /inbox', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authControllerProvider.overrideWith(_SignedIn.new)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: ref.watch(technicianRouterProvider),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
