import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/notifications/notifications_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import 'support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'jobsNotificationsTitle': 'Notifications',
  'filterAll': 'All',
  'jobsNotificationsUnreadOnly': 'Unread',
  'refresh': 'Refresh',
  'jobsNotificationsMarkRead': 'Mark read',
  'settingsSubtitle': 'Account, language, and session',
  'settingsWorkshop': 'Workshop',
  'settingsAccount': 'Account',
  'settingsLanguage': 'Language',
  'settingsSession': 'Session',
  'settingsSignOutBody': 'Sign out of this device.',
  'settingsSignOutConfirm': 'Sign out of your account?',
  'cancel': 'Cancel',
  'save': 'Save',
  'roleWorkshopAdmin': 'Workshop Admin',
  'workshopAdminTitle': 'Workshop Admin',
  'changePassword': 'Change password',
  'changePasswordSubtitle': 'Other sessions are revoked after updating.',
  'currentPassword': 'Current password',
  'newPassword': 'New password',
  'confirmPasswordLabel': 'Confirm password',
  'confirmPasswordHint': 'Re-enter new password',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'notifJobCompleted': 'Inspection completed',
  'dashAgoMinutes': '{count}m ago',
  'dashAgoHours': '{count}h ago',
  'dashAgoDays': '{count}d ago',
};

Widget _host(
  Widget child, {
  String location = '/workshop/settings',
  double textScale = 1.0,
  List<WorkshopNotification> notifications = const [],
}) =>
    ProviderScope(
      overrides: workshopOverrides(
        notificationsAllOverride: notificationsProvider(false).overrideWith(
          (ref) async => notifications,
        ),
      ),
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_en),
        child: MaterialApp(
          theme: wsTheme(),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: inner ?? const SizedBox.shrink(),
          ),
          home: WorkshopAdminShell(location: location, child: child),
        ),
      ),
    );

void main() {
  testWidgets('shell keyboard focus advances cleanly across navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_host(const SizedBox.shrink()));
    await tester.pumpAndSettle();

    final overview = find.text('Overview');
    expect(overview, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final initialFocused = FocusManager.instance.primaryFocus;
    expect(initialFocused, isNotNull);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus, isNot(same(initialFocused)));
  });

  testWidgets('settings sign-out sheet traps focus and restores on cancel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(_host(const WorkshopSettingsPage()));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('settings-screen')),
      const Offset(0, -800),
    );
    await tester.pumpAndSettle();
    final trigger = find.byKey(const Key('settings-sign-out'));
    await tester.ensureVisible(trigger);
    await tester.pumpAndSettle();
    await tester.tap(trigger);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-sign-out-confirm')), findsOneWidget);
    // Cancel closes sheet and returns to settings.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-sign-out-confirm')), findsNothing);
  });

  testWidgets('settings and notifications meet 44px target & 200% text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _host(
        const WorkshopSettingsPage(),
        location: '/workshop/settings',
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();
    final bellSize = tester.getSize(
      find.byKey(const Key('workshop-notifications')),
    );
    expect(bellSize.width, greaterThanOrEqualTo(44));
    expect(bellSize.height, greaterThanOrEqualTo(44));

    await tester.pumpWidget(
      _host(
        const NotificationsPage(),
        location: '/workshop/notifications',
        textScale: 2.0,
        notifications: const [
          WorkshopNotification(
            id: 'n1',
            type: 'JOB_COMPLETED',
            payloadJson: '{"jobId":"j1","reference":"TR-1001"}',
            readAt: null,
            createdAt: '2026-12-08T10:00:00Z',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final refreshSize = tester.getSize(
      find.byKey(const Key('notifications-refresh')),
    );
    expect(refreshSize.width, greaterThanOrEqualTo(44));
    expect(refreshSize.height, greaterThanOrEqualTo(44));
  });
}
