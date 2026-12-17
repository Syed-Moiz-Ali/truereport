/// M3-07 platform billing console widget tests: directory + record rendering,
/// sub-role gating (OWNER/BILLING vs SUPPORT_RO), invoice actions, empty and
/// error states. Goldens live in billing_shots_test.dart.
library;

import 'package:dio/dio.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/features/billing/billing_console_page.dart';
import 'package:platform_admin_app/src/features/billing/billing_models.dart';
import 'package:platform_admin_app/src/features/billing/billing_providers.dart';
import 'package:platform_admin_app/src/features/billing/billing_record_page.dart';
import 'package:platform_admin_app/src/features/profile/profile_page.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

/// Platform sub-role session: the JWT role claim drives the same predicates
/// the server matcher mirrors.
String _claimOf(PlatformSubRole role) => switch (role) {
  PlatformSubRole.owner => 'PLATFORM_OWNER',
  PlatformSubRole.billing => 'PLATFORM_BILLING',
  PlatformSubRole.supportRo => 'PLATFORM_SUPPORT_RO',
};

/// Recording stub for the M3-03 invoice writes and the PDF read.
class RecordingBillingApi implements PlatformAdminApi {
  final List<String> issued = <String>[];
  final List<({String id, int amountMinor, String method, String? reference})>
  payments =
      <({String id, int amountMinor, String method, String? reference})>[];
  final List<({String id, String reason})> voids =
      <({String id, String reason})>[];
  final List<String> pdfCalls = <String>[];
  List<int> pdfBytes = const <int>[37, 80, 68, 70];

  @override
  Future<PlatformInvoiceDetail> issueInvoice(String id) async {
    issued.add(id);
    return fixtureInvoiceDetail;
  }

  @override
  Future<PlatformInvoiceDetail> recordInvoicePayment(
    String id, {
    required int amountMinor,
    required String method,
    String? reference,
  }) async {
    payments.add((
      id: id,
      amountMinor: amountMinor,
      method: method,
      reference: reference,
    ));
    return fixtureInvoiceDetail;
  }

  @override
  Future<PlatformInvoiceDetail> voidInvoice(String id, String reason) async {
    voids.add((id: id, reason: reason));
    return fixtureInvoiceDetail;
  }

  @override
  Future<List<int>> billingInvoicePdf(String id) async {
    pdfCalls.add(id);
    return pdfBytes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'Unexpected PlatformAdminApi call: ${invocation.memberName}',
  );
}

void main() {
  /// Billing data overrides. A test that wants a different state replaces the
  /// matching entry (Riverpod forbids overriding one provider twice in the
  /// same container).
  List<Override> billingOverrides({
    Override? plans,
    Override? subscriptions,
    Override? subscription,
    Override? invoices,
  }) => <Override>[
    plans ??
        billingPlansProvider.overrideWith((ref) async => fixtureBillingPlans),
    subscriptions ??
        billingSubscriptionsProvider.overrideWith(
          (ref, query) async => fixtureBillingPage,
        ),
    subscription ??
        billingSubscriptionProvider.overrideWith(
          (ref, organisationId) async => fixtureBillingSummary,
        ),
    invoices ??
        billingInvoicesProvider.overrideWith(
          (ref, organisationId) async => fixtureInvoicePage,
        ),
    billingInvoiceDetailProvider.overrideWith(
      (ref, id) async => fixtureInvoiceDetail,
    ),
  ];
  Future<void> pumpConsole(
    WidgetTester tester, {
    PlatformSubRole role = PlatformSubRole.owner,
    Override? subscriptions,
    Override? plans,
  }) {
    return pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        session: platformSessionWithSubRole(_claimOf(role)),
        extra: billingOverrides(subscriptions: subscriptions, plans: plans),
      ),
      child: const BillingConsolePage(),
    );
  }

  Future<void> pumpRecord(
    WidgetTester tester, {
    PlatformSubRole role = PlatformSubRole.owner,
    RecordingBillingApi? api,
    void Function(String filename, List<int> bytes)? onDownload,
    Override? invoices,
    Override? subscription,
    Size size = const Size(1440, 900),
  }) {
    return pumpShot(
      tester,
      size: size,
      overrides: platformBaseOverrides(
        session: platformSessionWithSubRole(_claimOf(role)),
        extra: <Override>[
          if (api != null) platformApiProvider.overrideWithValue(api),
          ...billingOverrides(invoices: invoices, subscription: subscription),
        ],
      ),
      child: BillingRecordPage(organisationId: 'org-1', onDownload: onDownload),
    );
  }

  testWidgets('console lists subscriptions with plan, status and meters', (
    tester,
  ) async {
    await pumpConsole(tester);

    expect(find.byKey(const Key('billing-console')), findsOneWidget);
    expect(find.byKey(const Key('billing-sub-row-org-1')), findsOneWidget);
    expect(find.byKey(const Key('billing-sub-row-org-2')), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.text('Gulf Star Auto'), findsOneWidget);
    expect(find.text('TRIALING'), findsWidgets);
    expect(find.text('SUSPENDED'), findsWidgets);
    // Quick meters are raw data: jobs/allowance and seats/allowance.
    expect(find.text('12/200'), findsOneWidget);
    expect(find.text('3/5'), findsOneWidget);
    expect(find.text('240/200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('console status filter re-queries with the selected status', (
    tester,
  ) async {
    final queries = <BillingDirectoryQuery>[];
    await pumpConsole(
      tester,
      subscriptions: billingSubscriptionsProvider.overrideWith((ref, query) {
        queries.add(query);
        return fixtureBillingPage;
      }),
    );

    await tester.tap(find.byKey(const Key('billing-filter-ACTIVE')));
    await tester.pumpAndSettle();

    expect(queries.last.status, 'ACTIVE');
    expect(queries.last.page, 0);

    await tester.tap(find.byKey(const Key('billing-filter-ALL')));
    await tester.pumpAndSettle();
    expect(queries.last.status, '');
  });

  testWidgets('console empty and error states render', (tester) async {
    await pumpConsole(
      tester,
      subscriptions: billingSubscriptionsProvider.overrideWith(
        (ref, query) async => PlatformBillingPage.fromJson(
          const <String, dynamic>{'items': <dynamic>[], 'total': 0},
        ),
      ),
    );
    expect(
      find.byKey(const Key('billing-subscriptions-empty')),
      findsOneWidget,
    );

    await pumpConsole(
      tester,
      subscriptions: billingSubscriptionsProvider.overrideWith(
        (ref, query) async => throw StateError('boom'),
      ),
    );
    expect(
      find.byKey(const Key('billing-subscriptions-error')),
      findsOneWidget,
    );
  });

  testWidgets('plans tab renders the seeded tiers read-only', (tester) async {
    await pumpConsole(tester);

    await tester.tap(find.text('Global templates'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('billing-plan-STARTER')), findsOneWidget);
    expect(find.byKey(const Key('billing-plan-GROWTH')), findsOneWidget);
    expect(find.byKey(const Key('billing-plan-ENTERPRISE')), findsOneWidget);
    expect(find.text('AED 149.00'), findsOneWidget);
    // Read-only: no edit/publish affordance on the catalogue.
    expect(find.byKey(const Key('billing-plan-edit')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('billing entry is in the profile ledger only for OWNER and '
      'BILLING', (tester) async {
    for (final role in PlatformSubRole.values) {
      await pumpShot(
        tester,
        size: const Size(1440, 2400),
        overrides: platformScreenOverrides(
          session: platformSessionWithSubRole(_claimOf(role)),
        ),
        child: const ProfilePage(),
      );
      final entry = find.byKey(const Key('profile-nav-billing'));
      if (role == PlatformSubRole.supportRo) {
        expect(entry, findsNothing, reason: '$role must not see billing');
      } else {
        expect(entry, findsOneWidget, reason: '$role sees billing');
      }
    }
  });

  testWidgets('record renders subscription detail, meters and invoices', (
    tester,
  ) async {
    await pumpRecord(tester);

    expect(find.byKey(const Key('billing-record')), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.text('Starter'), findsWidgets);
    expect(find.byKey(const Key('billing-meter-seats')), findsOneWidget);
    expect(find.byKey(const Key('billing-meter-jobs')), findsOneWidget);
    expect(find.byKey(const Key('billing-meter-deliveries')), findsOneWidget);
    expect(find.byKey(const Key('billing-meter-storage')), findsOneWidget);
    expect(find.text('INV-2026-000042'), findsOneWidget);
    expect(find.text('TRIALING'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invoice actions follow the sub-role matrix', (tester) async {
    // OWNER and BILLING both hold BILLING_WRITE (§J): issue a DRAFT, pay and
    // void an ISSUED invoice are visible. SUPPORT_RO sees none of them.
    for (final role in PlatformSubRole.values) {
      await pumpRecord(tester, role: role);
      final canBill = role != PlatformSubRole.supportRo;
      expect(
        find.byKey(const Key('invoice-issue-inv-1')),
        canBill ? findsOneWidget : findsNothing,
        reason: 'issue for $role',
      );
      expect(
        find.byKey(const Key('invoice-pay-inv-2')),
        canBill ? findsOneWidget : findsNothing,
        reason: 'pay for $role',
      );
      expect(
        find.byKey(const Key('invoice-void-inv-2')),
        canBill ? findsOneWidget : findsNothing,
        reason: 'void for $role',
      );
      // PDF is a read: every sub-role that reaches the page can export it.
      expect(find.byKey(const Key('invoice-pdf-inv-2')), findsOneWidget);
    }
  });

  testWidgets('issue calls the API once', (tester) async {
    final api = RecordingBillingApi();
    await pumpRecord(tester, api: api);

    await tester.tap(find.byKey(const Key('invoice-issue-inv-1')));
    await tester.pumpAndSettle();

    expect(api.issued, <String>['inv-1']);
  });

  testWidgets('payment sheet records the parsed amount and reference', (
    tester,
  ) async {
    final api = RecordingBillingApi();
    await pumpRecord(tester, api: api);

    await tester.tap(find.byKey(const Key('invoice-pay-inv-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('billing-payment-sheet')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('billing-payment-amount')),
      '149.50',
    );
    await tester.enterText(
      find.byKey(const Key('billing-payment-reference')),
      'BANK-1',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('billing-payment-submit')));
    await tester.pumpAndSettle();

    expect(api.payments.single.id, 'inv-2');
    expect(api.payments.single.amountMinor, 14950);
    expect(api.payments.single.method, 'MANUAL_TRANSFER');
    expect(api.payments.single.reference, 'BANK-1');
  });

  testWidgets('void sheet keeps the typed reason', (tester) async {
    final api = RecordingBillingApi();
    await pumpRecord(tester, api: api);

    await tester.tap(find.byKey(const Key('invoice-void-inv-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-reason-sheet')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('sheet-reason-field')),
      'duplicate charge',
    );
    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pumpAndSettle();

    expect(api.voids.single.id, 'inv-2');
    expect(api.voids.single.reason, 'duplicate charge');
  });

  testWidgets('pdf download hands the bytes to the saver', (tester) async {
    final api = RecordingBillingApi();
    String? savedName;
    List<int>? savedBytes;
    await pumpRecord(
      tester,
      api: api,
      onDownload: (filename, bytes) {
        savedName = filename;
        savedBytes = bytes;
      },
    );

    await tester.tap(find.byKey(const Key('invoice-pdf-inv-2')));
    await tester.pumpAndSettle();

    expect(api.pdfCalls, <String>['inv-2']);
    expect(savedName, 'INV-2026-000042.pdf');
    expect(savedBytes, api.pdfBytes);
  });

  testWidgets('record not-found and error states render', (tester) async {
    final options = RequestOptions(
      path: '/api/v1/platform/billing/subscriptions/org-1',
    );
    await pumpRecord(
      tester,
      subscription: billingSubscriptionProvider.overrideWith(
        (ref, organisationId) async => throw DioException(
          requestOptions: options,
          response: Response<dynamic>(requestOptions: options, statusCode: 404),
        ),
      ),
    );
    expect(find.byKey(const Key('billing-record-not-found')), findsOneWidget);

    await pumpRecord(
      tester,
      subscription: billingSubscriptionProvider.overrideWith(
        (ref, organisationId) async => throw StateError('boom'),
      ),
    );
    expect(find.byKey(const Key('billing-record-error')), findsOneWidget);
  });

  testWidgets('record invoice empty and error states render', (tester) async {
    await pumpRecord(
      tester,
      invoices: billingInvoicesProvider.overrideWith(
        (ref, organisationId) async => PlatformInvoicePage.fromJson(
          const <String, dynamic>{'items': <dynamic>[], 'total': 0},
        ),
      ),
    );
    expect(find.text('No data yet'), findsOneWidget);

    await pumpRecord(
      tester,
      invoices: billingInvoicesProvider.overrideWith(
        (ref, organisationId) async => throw StateError('boom'),
      ),
    );
    expect(find.byKey(const Key('billing-invoices-error')), findsOneWidget);
  });
}
