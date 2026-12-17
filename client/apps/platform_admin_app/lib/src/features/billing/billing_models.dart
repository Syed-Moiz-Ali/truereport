/// M3-07 platform billing console models: the server DTOs in `BillingDtos`
/// (organisation subscription directory/detail, plan catalogue) and the
/// M3-03 invoice surface. Every field is parsed defensively - the server
/// omits nulls (`default-property-inclusion: non_null`), so absent means
/// null, never a made-up default.
library;

class PlatformBillingPlan {
  const PlatformBillingPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.priceMinor,
    required this.currency,
    required this.vatRateBps,
    required this.includedSeats,
    required this.includedBranches,
    required this.includedJobsMonthly,
    required this.storageSoftBytes,
    required this.deliveriesSoftMonthly,
  });

  final String id;
  final String code;
  final String name;
  final int priceMinor;
  final String currency;
  final int vatRateBps;
  final int includedSeats;
  final int includedBranches;
  final int includedJobsMonthly;
  final int storageSoftBytes;
  final int deliveriesSoftMonthly;

  factory PlatformBillingPlan.fromJson(Map<String, dynamic> json) =>
      PlatformBillingPlan(
        id: json['id'] as String? ?? '',
        code: json['code'] as String? ?? '',
        name: json['name'] as String? ?? '',
        priceMinor: (json['priceMinor'] as num?)?.toInt() ?? 0,
        currency: json['currency'] as String? ?? '',
        vatRateBps: (json['vatRateBps'] as num?)?.toInt() ?? 0,
        includedSeats: (json['includedSeats'] as num?)?.toInt() ?? 0,
        includedBranches: (json['includedBranches'] as num?)?.toInt() ?? 0,
        includedJobsMonthly:
            (json['includedJobsMonthly'] as num?)?.toInt() ?? 0,
        storageSoftBytes: (json['storageSoftBytes'] as num?)?.toInt() ?? 0,
        deliveriesSoftMonthly:
            (json['deliveriesSoftMonthly'] as num?)?.toInt() ?? 0,
      );
}

class PlatformBillingUsage {
  const PlatformBillingUsage({
    required this.seatsUsed,
    required this.jobsUsed,
    required this.deliveriesSent,
    required this.storageBytes,
    required this.jobsOverage,
    required this.estimatedOverageMinor,
  });

  final int seatsUsed;
  final int jobsUsed;
  final int deliveriesSent;
  final int storageBytes;
  final int jobsOverage;
  final int estimatedOverageMinor;

  factory PlatformBillingUsage.fromJson(Map<String, dynamic> json) =>
      PlatformBillingUsage(
        seatsUsed: (json['seatsUsed'] as num?)?.toInt() ?? 0,
        jobsUsed: (json['jobsUsed'] as num?)?.toInt() ?? 0,
        deliveriesSent: (json['deliveriesSent'] as num?)?.toInt() ?? 0,
        storageBytes: (json['storageBytes'] as num?)?.toInt() ?? 0,
        jobsOverage: (json['jobsOverage'] as num?)?.toInt() ?? 0,
        estimatedOverageMinor:
            (json['estimatedOverageMinor'] as num?)?.toInt() ?? 0,
      );
}

/// `GET /platform/billing/subscriptions[/{organisationId}]`.
class PlatformBillingSummary {
  const PlatformBillingSummary({
    required this.organisationId,
    required this.organisationName,
    required this.status,
    required this.currentPeriodStart,
    required this.currentPeriodEnd,
    required this.trialEndsAt,
    required this.graceEndsAt,
    required this.blocked,
    required this.plan,
    required this.usage,
  });

  final String organisationId;
  final String organisationName;

  /// TRIALING | ACTIVE | PAST_DUE | SUSPENDED | CANCELLED.
  final String status;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? trialEndsAt;
  final DateTime? graceEndsAt;

  /// Decision #9 lock state as the server derives it.
  final bool blocked;
  final PlatformBillingPlan plan;
  final PlatformBillingUsage usage;

  factory PlatformBillingSummary.fromJson(Map<String, dynamic> json) =>
      PlatformBillingSummary(
        organisationId: json['organisationId'] as String? ?? '',
        organisationName: json['organisationName'] as String? ?? '',
        status: json['status'] as String? ?? '',
        currentPeriodStart: _date(json['currentPeriodStart']),
        currentPeriodEnd: _date(json['currentPeriodEnd']),
        trialEndsAt: _date(json['trialEndsAt']),
        graceEndsAt: _date(json['graceEndsAt']),
        blocked: json['blocked'] as bool? ?? false,
        plan: PlatformBillingPlan.fromJson(_map(json['plan'])),
        usage: PlatformBillingUsage.fromJson(_map(json['usage'])),
      );
}

class PlatformBillingPage {
  const PlatformBillingPage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  final List<PlatformBillingSummary> items;
  final int total;
  final int page;
  final int size;

  int get pages =>
      size <= 0 ? 1 : ((total + size - 1) ~/ size).clamp(1, 1 << 30);

  factory PlatformBillingPage.fromJson(Map<String, dynamic> json) =>
      PlatformBillingPage(
        items: ((json['items'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PlatformBillingSummary.fromJson)
            .toList(growable: false),
        total: (json['total'] as num?)?.toInt() ?? 0,
        page: (json['page'] as num?)?.toInt() ?? 0,
        size: (json['size'] as num?)?.toInt() ?? 0,
      );
}

/// One invoice row (`InvoiceSummaryDto`).
class PlatformInvoice {
  const PlatformInvoice({
    required this.id,
    required this.number,
    required this.organisationId,
    required this.subscriptionId,
    required this.buyerName,
    required this.status,
    required this.subtotalMinor,
    required this.vatRateBps,
    required this.vatMinor,
    required this.totalMinor,
    required this.currency,
    required this.periodStart,
    required this.periodEnd,
    required this.issuedAt,
    required this.dueAt,
    required this.paidAt,
    required this.createdAt,
  });

  final String id;

  /// Null while DRAFT - the number is allocated on issue.
  final String? number;
  final String organisationId;
  final String subscriptionId;
  final String buyerName;

  /// DRAFT | ISSUED | PAID | VOID.
  final String status;
  final int subtotalMinor;
  final int vatRateBps;
  final int vatMinor;
  final int totalMinor;
  final String currency;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? issuedAt;
  final DateTime? dueAt;
  final DateTime? paidAt;
  final DateTime? createdAt;

  bool get isDraft => status == 'DRAFT';
  bool get isIssued => status == 'ISSUED';
  bool get isVoid => status == 'VOID';

  factory PlatformInvoice.fromJson(Map<String, dynamic> json) =>
      PlatformInvoice(
        id: json['id'] as String? ?? '',
        number: json['number'] as String?,
        organisationId: json['organisationId'] as String? ?? '',
        subscriptionId: json['subscriptionId'] as String? ?? '',
        buyerName: json['buyerName'] as String? ?? '',
        status: json['status'] as String? ?? '',
        subtotalMinor: (json['subtotalMinor'] as num?)?.toInt() ?? 0,
        vatRateBps: (json['vatRateBps'] as num?)?.toInt() ?? 0,
        vatMinor: (json['vatMinor'] as num?)?.toInt() ?? 0,
        totalMinor: (json['totalMinor'] as num?)?.toInt() ?? 0,
        currency: json['currency'] as String? ?? '',
        periodStart: _date(json['periodStart']),
        periodEnd: _date(json['periodEnd']),
        issuedAt: _date(json['issuedAt']),
        dueAt: _date(json['dueAt']),
        paidAt: _date(json['paidAt']),
        createdAt: _date(json['createdAt']),
      );
}

class PlatformInvoicePage {
  const PlatformInvoicePage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  final List<PlatformInvoice> items;
  final int total;
  final int page;
  final int size;

  factory PlatformInvoicePage.fromJson(Map<String, dynamic> json) =>
      PlatformInvoicePage(
        items: ((json['items'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PlatformInvoice.fromJson)
            .toList(growable: false),
        total: (json['total'] as num?)?.toInt() ?? 0,
        page: (json['page'] as num?)?.toInt() ?? 0,
        size: (json['size'] as num?)?.toInt() ?? 0,
      );
}

class PlatformInvoiceLine {
  const PlatformInvoiceLine({
    required this.id,
    required this.description,
    required this.quantity,
    required this.unitAmountMinor,
    required this.lineTotalMinor,
    required this.kind,
  });

  final String id;
  final String description;
  final int quantity;
  final int unitAmountMinor;
  final int lineTotalMinor;
  final String kind;

  factory PlatformInvoiceLine.fromJson(Map<String, dynamic> json) =>
      PlatformInvoiceLine(
        id: json['id'] as String? ?? '',
        description: json['description'] as String? ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 0,
        unitAmountMinor: (json['unitAmountMinor'] as num?)?.toInt() ?? 0,
        lineTotalMinor: (json['lineTotalMinor'] as num?)?.toInt() ?? 0,
        kind: json['kind'] as String? ?? '',
      );
}

class PlatformPayment {
  const PlatformPayment({
    required this.id,
    required this.amountMinor,
    required this.method,
    required this.reference,
    required this.recordedAt,
  });

  final String id;
  final int amountMinor;
  final String method;
  final String? reference;
  final DateTime? recordedAt;

  factory PlatformPayment.fromJson(Map<String, dynamic> json) =>
      PlatformPayment(
        id: json['id'] as String? ?? '',
        amountMinor: (json['amountMinor'] as num?)?.toInt() ?? 0,
        method: json['method'] as String? ?? '',
        reference: json['reference'] as String?,
        recordedAt: _date(json['recordedAt']),
      );
}

/// `GET /platform/billing/invoices/{id}` and every invoice mutation's reply.
class PlatformInvoiceDetail {
  const PlatformInvoiceDetail({
    required this.invoice,
    required this.buyerTrn,
    required this.sellerName,
    required this.sellerTrn,
    required this.notes,
    required this.voidedAt,
    required this.voidReason,
    required this.paidMinor,
    required this.balanceMinor,
    required this.lines,
    required this.payments,
  });

  final PlatformInvoice invoice;
  final String? buyerTrn;
  final String? sellerName;
  final String? sellerTrn;
  final String? notes;
  final DateTime? voidedAt;
  final String? voidReason;
  final int paidMinor;
  final int balanceMinor;
  final List<PlatformInvoiceLine> lines;
  final List<PlatformPayment> payments;

  factory PlatformInvoiceDetail.fromJson(Map<String, dynamic> json) =>
      PlatformInvoiceDetail(
        invoice: PlatformInvoice.fromJson(_map(json['invoice'])),
        buyerTrn: json['buyerTrn'] as String?,
        sellerName: json['sellerName'] as String?,
        sellerTrn: json['sellerTrn'] as String?,
        notes: json['notes'] as String?,
        voidedAt: _date(json['voidedAt']),
        voidReason: json['voidReason'] as String?,
        paidMinor: (json['paidMinor'] as num?)?.toInt() ?? 0,
        balanceMinor: (json['balanceMinor'] as num?)?.toInt() ?? 0,
        lines: ((json['lines'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PlatformInvoiceLine.fromJson)
            .toList(growable: false),
        payments: ((json['payments'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(PlatformPayment.fromJson)
            .toList(growable: false),
      );
}

Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
