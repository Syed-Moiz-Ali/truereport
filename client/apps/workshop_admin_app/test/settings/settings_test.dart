import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';

const Map<String, String> _en = <String, String>{
  'settings': 'Settings',
  'settingsSubtitle': 'Account, language, and session',
  'settingsWorkshop': 'Workshop',
  'settingsAccount': 'Account',
  'settingsLanguage': 'Language',
  'settingsSession': 'Session',
  'settingsSignOutBody': 'Sign out of this device.',
  'settingsSignOutConfirm': 'Sign out of your account?',
  'signOut': 'Sign out',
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
  'requiredField': 'Required',
  'passwordPolicy': 'Use 12+ chars with upper, lower, digit, and symbol',
  'staffPasswordTooShort': 'At least 12 characters',
  'staffPasswordTooLong': 'Too long',
  'staffPasswordNeedUpper': 'Needs uppercase',
  'staffPasswordNeedLower': 'Needs lowercase',
  'staffPasswordNeedDigit': 'Needs digit',
  'staffPasswordNeedSymbol': 'Needs symbol',
  'staffPasswordMismatch': 'Passwords do not match',
  'passwordMismatch': 'Passwords do not match',
  'staffPasswordStrengthWeak': 'Weak',
  'staffPasswordStrengthFair': 'Fair',
  'staffPasswordStrengthStrong': 'Strong',
  'passwordCurrentInvalid': 'Current password is incorrect',
  'passwordUnchanged': 'New password must differ from current',
  'passwordUpdated': 'Password updated',
  'delivery': 'Delivery',
  'channelEmail': 'Email',
  'channelSms': 'SMS',
  'channelWhatsapp': 'WhatsApp',
  'deliveryEnabled': 'Enabled',
  'deliveryDisabled': 'Not configured',
  'deliveryRestricted': 'Restricted to {count} approved recipients',
  'deliveryLastOutcome': 'Last delivery: {status} · {channel} · {time}',
  'deliveryStatusQueued': 'Queued',
  'deliveryStatusSent': 'Sent',
  'deliveryStatusDelivered': 'Delivered',
  'deliveryStatusFailed': 'Failed',
  'deliveryStatusRetryPending': 'Retry pending',
  'deliveryStatusDeadLetter': 'Dead letter',
  'dashAgoMinutes': '{count} min ago',
  'dashAgoHours': '{count} h ago',
  'dashAgoDays': '{count} d ago',
  'actionFailed': 'Action failed',
  'settingsPreferences': 'Preferences',
  'roleTechnician': 'Technician',
  'jobsCreateTitle': 'Create job',
  'disabled': 'Disabled',
  'contentSaved': 'Content saved',
};

/// JC-04: records branch creation-switch writes and serves the stored value.
class _RecordingCreationApi implements AdminApi {
  bool technicianCreateJobs = true;
  Object? error;
  final List<bool> calls = <bool>[];

  @override
  Future<WorkshopSettings> workshopSettings() async =>
      WorkshopSettings(technicianCreateJobs: technicianCreateJobs);

  @override
  Future<WorkshopSettings> updateTechnicianCreateJobs(bool enabled) async {
    calls.add(enabled);
    if (error != null) throw error!;
    technicianCreateJobs = enabled;
    return WorkshopSettings(technicianCreateJobs: enabled);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

class _TrackingAuthController extends TestAuthController {
  _TrackingAuthController({this.changeError}) : super(fixtureSession);

  Object? changeError;
  int changeCalls = 0;
  int signOutCalls = 0;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    changeCalls++;
    if (changeError != null) throw changeError!;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    await super.signOut();
  }
}

class _LanguageSelectionTracker {
  final List<String> selectedHistory = <String>[];
}

/// Fixed L4-01 scope so the language card can be tested without a server.
class _ScopedLanguageScopeController extends BundledLanguageScopeController {
  _ScopedLanguageScopeController(this._scope);

  final BundledLanguageScope _scope;

  @override
  BundledLanguageScope build() => _scope;
}

Future<void> _pumpSettings(
  WidgetTester tester, {
  required _TrackingAuthController auth,
  required _LanguageSelectionTracker lang,
  Size size = const Size(1280, 900),
  DeliveryReadiness? readiness,
  Override? workshopSettings,
  List<Override> extra = const <Override>[],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final overrides = <Override>[
    ...workshopOverrides(
      deliveryReadinessOverride: readiness == null
          ? null
          : deliveryReadinessProvider.overrideWith((_) async => readiness),
      workshopSettingsOverride: workshopSettings,
    ),
    // L2-02: the settings card switches the bundled locale; the tracking
    // fake records the best-effort /i18n/me sync calls the bundled
    // controller makes (see workshopAppScope). Same scope as the bundled
    // locale override in workshopOverrides, so the controller's ref sees it.
    bundledLanguageSyncProvider.overrideWithValue((code) async {
      lang.selectedHistory.add(code);
    }),
    ...extra,
  ];
  // Replace auth via nested ProviderScope so workshopOverrides stays intact.
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: ProviderScope(
        overrides: [authControllerProvider.overrideWith(() => auth)],
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_en),
          child: MaterialApp(
            theme: wsTheme(),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            home: const Scaffold(body: WorkshopSettingsPage()),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('record plate displays session and language switches locale', (
    tester,
  ) async {
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    expect(find.text('Al Rashid Motors — Dubai'), findsOneWidget);
    expect(find.text('Nora Al Mansoor'), findsOneWidget);
    expect(
      find.textContaining('nora.almansoor@alrashidmotors.ae'),
      findsOneWidget,
    );
    expect(find.text('Workshop Admin'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-language-ar')));
    await tester.pumpAndSettle();
    expect(lang.selectedHistory, ['ar']);
  });

  testWidgets('language card lists only the organisation subset', (
    tester,
  ) async {
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(
      tester,
      auth: auth,
      lang: lang,
      extra: <Override>[
        bundledLanguageScopeProvider.overrideWith(
          () => _ScopedLanguageScopeController(
            const BundledLanguageScope(
              allowedCodes: <String>['en', 'ar'],
              defaultCode: 'ar',
            ),
          ),
        ),
      ],
    );

    expect(find.byKey(const Key('settings-language-en')), findsOneWidget);
    expect(find.byKey(const Key('settings-language-ar')), findsOneWidget);
    expect(find.byKey(const Key('settings-language-es')), findsNothing);
    expect(find.byKey(const Key('settings-language-fr')), findsNothing);
  });

  testWidgets('language card keeps every bundled language without a scope', (
    tester,
  ) async {
    // No /i18n/me scope (offline or failed read): never lock users out.
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    for (final code in bundledSupportedLanguageCodes) {
      expect(find.byKey(Key('settings-language-$code')), findsOneWidget);
    }
  });

  testWidgets(
    'delivery card shows channels, restriction counts, last outcome; hides when unconfigured',
    (tester) async {
      final auth = _TrackingAuthController();
      final lang = _LanguageSelectionTracker();
      await _pumpSettings(
        tester,
        auth: auth,
        lang: lang,
        readiness: const DeliveryReadiness(
          emailEnabled: true,
          smsEnabled: false,
          whatsappEnabled: true,
          allowlistEnforced: true,
          emailRecipientCount: 2,
          phoneRecipientCount: 1,
          lastOutcome: DeliveryLastOutcome(
            status: 'SENT',
            channel: 'EMAIL',
            createdAt: '2026-12-13T10:00:00Z',
          ),
        ),
      );

      expect(find.byKey(const Key('settings-delivery-card')), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('SMS'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Enabled'), findsNWidgets(2));
      expect(find.text('Not configured'), findsOneWidget);
      expect(find.text('Restricted to 2 approved recipients'), findsOneWidget);
      expect(
        find.text('Restricted to 1 approved recipients'),
        findsNWidgets(2),
      );
      expect(
        find.byKey(const Key('settings-delivery-last-outcome')),
        findsOneWidget,
      );
      // Counts only: no allowlist values exist in the payload to leak.
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-delivery-card')),
          matching: find.textContaining('@'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('delivery card hides when readiness is unavailable', (
    tester,
  ) async {
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    expect(find.byKey(const Key('settings-delivery-card')), findsNothing);
  });

  testWidgets('password validation, mismatch, server error, and success', (
    tester,
  ) async {
    final auth = _TrackingAuthController(
      changeError: const AppFailure(
        code: 'PASSWORD_CURRENT_INVALID',
        messageKey: 'passwordCurrentInvalid',
        statusCode: 400,
      ),
    );
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    // Empty submit shows Required.
    await tester.ensureVisible(find.byKey(const Key('settings-password-save')));
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsNWidgets(3));
    expect(auth.changeCalls, 0);

    // Mismatch prevents submit.
    await tester.enterText(
      find.byKey(const Key('change-password-current')),
      'OldPass!1234',
    );
    await tester.enterText(
      find.byKey(const Key('change-password-new')),
      'NewStrong!1234',
    );
    await tester.enterText(
      find.byKey(const Key('change-password-confirm')),
      'Different!1234',
    );
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(auth.changeCalls, 0);

    // Server error shows inline error banner.
    await tester.enterText(
      find.byKey(const Key('change-password-confirm')),
      'NewStrong!1234',
    );
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(auth.changeCalls, 1);
    expect(find.text('Current password is incorrect'), findsOneWidget);

    // Success clears fields and shows success banner.
    auth.changeError = null;
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(auth.changeCalls, 2);
    expect(find.text('Password updated'), findsOneWidget);
  });

  testWidgets('creation switch loads, saves, and reports failures', (
    tester,
  ) async {
    final api = _RecordingCreationApi();
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(
      tester,
      auth: auth,
      lang: lang,
      workshopSettings: workshopSettingsProvider.overrideWith(
        (ref) async =>
            WorkshopSettings(technicianCreateJobs: api.technicianCreateJobs),
      ),
      extra: <Override>[adminApiProvider.overrideWithValue(api)],
    );

    expect(find.byKey(const Key('settings-create-jobs-card')), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-create-jobs-switch')));
    await tester.pumpAndSettle();

    api.error = Exception('fail');
    await tester.ensureVisible(
      find.byKey(const Key('settings-create-jobs-save')),
    );
    await tester.tap(find.byKey(const Key('settings-create-jobs-save')));
    await tester.pumpAndSettle();
    expect(api.calls, <bool>[false]);
    expect(find.byKey(const Key('settings-create-jobs-error')), findsOneWidget);

    api.error = null;
    await tester.tap(find.byKey(const Key('settings-create-jobs-save')));
    await tester.pumpAndSettle();
    expect(api.calls, <bool>[false, false]);
    expect(api.technicianCreateJobs, isFalse);
    expect(
      find.byKey(const Key('settings-create-jobs-success')),
      findsOneWidget,
    );
  });

  testWidgets('creation switch hides when the setting is unavailable', (
    tester,
  ) async {
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    expect(find.byKey(const Key('settings-create-jobs-card')), findsNothing);
  });

  testWidgets('sign out opens confirm sheet and calls signOut', (tester) async {
    final auth = _TrackingAuthController();
    final lang = _LanguageSelectionTracker();
    await _pumpSettings(tester, auth: auth, lang: lang);

    // L2-02: the language card now lists all 4 bundled languages, pushing
    // the session card below the fold; scroll it into view first.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -800));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('settings-sign-out')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-sign-out')));
    await tester.pumpAndSettle();
    expect(find.text('Sign out of your account?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-sign-out-confirm')));
    await tester.pumpAndSettle();
    expect(auth.signOutCalls, 1);
  });
}
