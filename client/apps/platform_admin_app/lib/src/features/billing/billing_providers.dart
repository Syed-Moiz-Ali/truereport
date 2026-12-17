/// M3-07 platform billing console providers.
///
/// Subscriptions are keyed by the status filter ('' = all), the record by
/// organisation id, and invoices by organisation id. Invoice mutations live
/// on [PlatformAdminApi]; the record page invalidates these after each write.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform_providers.dart';
import 'billing_models.dart';

/// `GET /platform/billing/plans` - seeded tiers, read-only in this card.
final billingPlansProvider =
    FutureProvider.autoDispose<List<PlatformBillingPlan>>((ref) {
      return ref.watch(platformApiProvider).billingPlans();
    });

/// `GET /platform/billing/subscriptions?status=` - paged directory.
final billingSubscriptionsProvider = FutureProvider.autoDispose
    .family<PlatformBillingPage, BillingDirectoryQuery>((ref, query) {
      return ref
          .watch(platformApiProvider)
          .billingSubscriptions(
            status: query.status,
            page: query.page,
            size: query.size,
          );
    });

/// `GET /platform/billing/subscriptions/{organisationId}`.
final billingSubscriptionProvider = FutureProvider.autoDispose
    .family<PlatformBillingSummary, String>((ref, organisationId) {
      return ref.watch(platformApiProvider).billingSubscription(organisationId);
    });

/// `GET /platform/billing/invoices?organisationId=`.
final billingInvoicesProvider = FutureProvider.autoDispose
    .family<PlatformInvoicePage, String>((ref, organisationId) {
      return ref
          .watch(platformApiProvider)
          .billingInvoices(organisationId, size: 50);
    });

/// `GET /platform/billing/invoices/{id}` (detail with balance and payments).
final billingInvoiceDetailProvider = FutureProvider.autoDispose
    .family<PlatformInvoiceDetail, String>((ref, id) {
      return ref.watch(platformApiProvider).billingInvoice(id);
    });

@immutable
class BillingDirectoryQuery {
  const BillingDirectoryQuery({
    this.status = '',
    this.page = 0,
    this.size = 20,
  });

  final String status;
  final int page;
  final int size;

  @override
  bool operator ==(Object other) =>
      other is BillingDirectoryQuery &&
      other.status == status &&
      other.page == page &&
      other.size == size;

  @override
  int get hashCode => Object.hash(status, page, size);
}
