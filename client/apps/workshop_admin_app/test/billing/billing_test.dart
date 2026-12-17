import 'package:auth/auth.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/billing_fixtures.dart';
import '../support/overrides.dart';

Session _session(
  Role role, {
  List<OrganisationMembership> organisations = const <OrganisationMembership>[],
}) {
  return Session(
    accessToken: 'token',
    refreshToken: 'refresh',
    user: const User(
      id: 'u-1',
      email: 'nora@example.ae',
      displayName: 'Nora Al Mansoor',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      const Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Rashid Motors',
        role: Role.workshopAdmin,
      ),
    ],
    organisations: organisations,
    activeOrganisationId: organisations.isEmpty ? null : organisations.first.id,
    activeWorkshopId: 'ws-1',
  );
}

Role _roleOf(String apiRole) => Role.fromApi(apiRole);

OrganisationMembership _orgMember(String role) => OrganisationMembership(
  id: 'org-1',
  name: 'Al Rashid Motors Group',
  role: _roleOf(role),
);

/// Records the PDF fetch and lets a test force a failure.
class _RecordingBillingApi implements AdminApi {
  final List<String> pdfCalls = <String>[];
  Object? pdfError;

  @override
  Future<List<int>> billingInvoicePdf(String id) async {
    pdfCalls.add(id);
    if (pdfError != null) throw pdfError!;
    return const <int>[37, 80, 68, 70];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

Future<void> _pumpBilling(
  WidgetTester tester, {
  BillingSummary? summary,
  BillingInvoicePage? invoices,
  Object? summaryError,
  Object? invoicesError,
  AdminApi? api,
  Future<String> Function(List<int> bytes, String filename)? onSavePdf,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: <Override>[
        authControllerProvider.overrideWith(
          () => TestAuthController(fixtureSession),
        ),
        billingSummaryProvider.overrideWith((ref) async {
          if (summaryError != null) throw summaryError;
          return summary ?? billingSummaryFixture();
        }),
        billingInvoicesProvider.overrideWith((ref) async {
          if (invoicesError != null) throw invoicesError;
          return invoices ?? billingInvoicesFixture();
        }),
        if (api != null) adminApiProvider.overrideWithValue(api),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(billingMessagesEn),
        child: MaterialApp(
          theme: wsTheme(),
          home: Scaffold(
            body: WorkshopBillingPage(onBack: () {}, onSavePdf: onSavePdf),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpSettings(WidgetTester tester, Session session) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: workshopOverrides(session: session),
      child: UiStringsScope(
        strings: UiStrings.fromMessages(<String, String>{
          ...billingMessagesEn,
          'settings': 'Settings',
          'roleOrgOwner': 'Organisation Owner',
          'roleOrgAdmin': 'Organisation Admin',
          'roleAreaManager': 'Area Manager',
          'roleWorkshopAdmin': 'Workshop Admin',
        }),
        child: MaterialApp(
          theme: wsTheme(),
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const Scaffold(body: WorkshopSettingsPage()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('settings entry visibility', () {
    testWidgets('ORG_OWNER and ORG_ADMIN see the billing entry', (
      tester,
    ) async {
      await _pumpSettings(
        tester,
        _session(Role.orgOwner, organisations: [_orgMember('ORG_OWNER')]),
      );
      expect(find.byKey(const Key('settings-billing-card')), findsOneWidget);

      await _pumpSettings(
        tester,
        _session(Role.orgAdmin, organisations: [_orgMember('ORG_ADMIN')]),
      );
      expect(find.byKey(const Key('settings-billing-card')), findsOneWidget);
    });

    testWidgets('WORKSHOP_ADMIN, AREA_MANAGER and TECHNICIAN get no entry', (
      tester,
    ) async {
      for (final session in <Session>[
        _session(Role.workshopAdmin),
        _session(Role.areaManager, organisations: [_orgMember('AREA_MANAGER')]),
        _session(Role.technician),
      ]) {
        await _pumpSettings(tester, session);
        expect(
          find.byKey(const Key('settings-billing-card')),
          findsNothing,
          reason: 'role ${session.role}',
        );
      }
    });
  });

  group('billing page', () {
    testWidgets('plan card renders name, monthly price, status and period', (
      tester,
    ) async {
      await _pumpBilling(tester, summary: billingSummaryFixture());
      expect(find.byKey(const Key('billing-plan-card')), findsOneWidget);
      expect(find.text('Growth'), findsOneWidget);
      expect(find.textContaining('AED 449.00'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('billing-plan-card')),
          matching: find.textContaining('Dec 1, 2026'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('trial deadline renders next to the trial state', (
      tester,
    ) async {
      await _pumpBilling(
        tester,
        summary: billingSummaryFixture(
          status: 'TRIALING',
          trialEndsAt: billingTrialEnd,
        ),
      );
      expect(find.textContaining('Dec 24, 2026'), findsOneWidget);
    });

    testWidgets('past-due shows the grace deadline and warning state', (
      tester,
    ) async {
      await _pumpBilling(
        tester,
        summary: billingSummaryFixture(
          status: 'PAST_DUE',
          graceEndsAt: DateTime(2027, 1, 7),
        ),
      );
      expect(find.textContaining('Jan 7, 2027'), findsOneWidget);
      expect(find.text('Issues found'), findsOneWidget);
    });

    testWidgets('suspended summary shows the locked banner and blocked pill', (
      tester,
    ) async {
      await _pumpBilling(
        tester,
        summary: billingSummaryFixture(status: 'SUSPENDED', blocked: true),
      );
      expect(find.byKey(const Key('billing-suspended-banner')), findsOneWidget);
      expect(find.text('Locked by platform'), findsOneWidget);
      expect(find.text('Blocked'), findsOneWidget);
    });

    testWidgets('usage meters show used against the plan allowances', (
      tester,
    ) async {
      await _pumpBilling(
        tester,
        summary: billingSummaryFixture(seatsUsed: 7, jobsUsed: 120),
      );
      expect(find.textContaining('7 / 25'), findsOneWidget);
      expect(find.textContaining('120 / 1000'), findsOneWidget);
    });

    testWidgets('invoices list shows number, period, amount and status', (
      tester,
    ) async {
      await _pumpBilling(tester, invoices: billingInvoicesFixture());
      expect(find.text('INV-2026-000123'), findsOneWidget);
      expect(find.text('INV-2026-000122'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      expect(find.text('Pending approval'), findsOneWidget);
      expect(find.text('Finalized'), findsOneWidget);
      expect(find.textContaining('AED 156.45'), findsOneWidget);
      expect(find.textContaining('AED 149.00'), findsOneWidget);
    });

    testWidgets('empty invoices show the empty state', (tester) async {
      await _pumpBilling(tester, invoices: billingInvoicesFixture(empty: true));
      expect(find.text('No documents yet'), findsOneWidget);
      expect(find.byIcon(Icons.download_outlined), findsNothing);
    });

    testWidgets('download fetches the PDF and the saver records it', (
      tester,
    ) async {
      final api = _RecordingBillingApi();
      final saved = <String>[];
      await _pumpBilling(
        tester,
        api: api,
        onSavePdf: (List<int> bytes, String filename) async {
          saved.add(filename);
          return filename;
        },
      );
      await tester.tap(find.byKey(const Key('billing-invoice-download-inv-1')));
      await tester.pumpAndSettle();
      expect(api.pdfCalls, <String>['inv-1']);
      expect(saved, <String>['INV-2026-000123.pdf']);
    });

    testWidgets('download failure surfaces the action-failed message', (
      tester,
    ) async {
      final api = _RecordingBillingApi()..pdfError = Exception('fail');
      await _pumpBilling(
        tester,
        api: api,
        onSavePdf: (List<int> bytes, String filename) async => filename,
      );
      await tester.tap(find.byKey(const Key('billing-invoice-download-inv-1')));
      await tester.pumpAndSettle();
      expect(find.text('Action failed'), findsOneWidget);
    });

    testWidgets('summary and invoices errors provide retry states', (
      tester,
    ) async {
      await _pumpBilling(
        tester,
        summaryError: Exception('summary down'),
        invoicesError: Exception('invoices down'),
      );
      expect(find.byKey(const Key('billing-summary-error')), findsOneWidget);
      expect(find.byKey(const Key('billing-invoices-error')), findsOneWidget);
      expect(find.text('Retry'), findsNWidgets(2));
    });
  });
}
