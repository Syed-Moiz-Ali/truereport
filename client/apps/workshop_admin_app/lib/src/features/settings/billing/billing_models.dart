/// M3-06 customer billing models: the workshop app's read-only view of the
/// organisation's subscription, meters and invoices (server DTOs in
/// `BillingDtos`). Every field is parsed defensively - the server omits nulls
/// (`default-property-inclusion: non_null`), so absent means null, never a
/// made-up default.
library;

class BillingPlan {
  const BillingPlan({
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

  factory BillingPlan.fromJson(Map<String, dynamic> json) => BillingPlan(
    id: json['id'] as String? ?? '',
    code: json['code'] as String? ?? '',
    name: json['name'] as String? ?? '',
    priceMinor: (json['priceMinor'] as num?)?.toInt() ?? 0,
    currency: json['currency'] as String? ?? '',
    vatRateBps: (json['vatRateBps'] as num?)?.toInt() ?? 0,
    includedSeats: (json['includedSeats'] as num?)?.toInt() ?? 0,
    includedBranches: (json['includedBranches'] as num?)?.toInt() ?? 0,
    includedJobsMonthly: (json['includedJobsMonthly'] as num?)?.toInt() ?? 0,
    storageSoftBytes: (json['storageSoftBytes'] as num?)?.toInt() ?? 0,
    deliveriesSoftMonthly:
        (json['deliveriesSoftMonthly'] as num?)?.toInt() ?? 0,
  );
}

class BillingUsage {
  const BillingUsage({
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

  factory BillingUsage.fromJson(Map<String, dynamic> json) => BillingUsage(
    seatsUsed: (json['seatsUsed'] as num?)?.toInt() ?? 0,
    jobsUsed: (json['jobsUsed'] as num?)?.toInt() ?? 0,
    deliveriesSent: (json['deliveriesSent'] as num?)?.toInt() ?? 0,
    storageBytes: (json['storageBytes'] as num?)?.toInt() ?? 0,
    jobsOverage: (json['jobsOverage'] as num?)?.toInt() ?? 0,
    estimatedOverageMinor:
        (json['estimatedOverageMinor'] as num?)?.toInt() ?? 0,
  );
}

/// `GET /org/billing`: plan, lifecycle state, deadlines and meters.
class BillingSummary {
  const BillingSummary({
    required this.organisationId,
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

  /// TRIALING | ACTIVE | PAST_DUE | SUSPENDED | CANCELLED.
  final String status;
  final DateTime? currentPeriodStart;
  final DateTime? currentPeriodEnd;
  final DateTime? trialEndsAt;
  final DateTime? graceEndsAt;

  /// Decision #9 lock state: what the enforcement points would decide now.
  final bool blocked;
  final BillingPlan plan;
  final BillingUsage usage;

  factory BillingSummary.fromJson(Map<String, dynamic> json) => BillingSummary(
    organisationId: json['organisationId'] as String? ?? '',
    status: json['status'] as String? ?? '',
    currentPeriodStart: _date(json['currentPeriodStart']),
    currentPeriodEnd: _date(json['currentPeriodEnd']),
    trialEndsAt: _date(json['trialEndsAt']),
    graceEndsAt: _date(json['graceEndsAt']),
    blocked: json['blocked'] as bool? ?? false,
    plan: BillingPlan.fromJson(_map(json['plan'])),
    usage: BillingUsage.fromJson(_map(json['usage'])),
  );
}

/// One invoice row from `GET /org/billing/invoices`.
class BillingInvoice {
  const BillingInvoice({
    required this.id,
    required this.number,
    required this.status,
    required this.totalMinor,
    required this.vatMinor,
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

  /// DRAFT | ISSUED | PAID | VOID.
  final String status;
  final int totalMinor;
  final int vatMinor;
  final String currency;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? issuedAt;
  final DateTime? dueAt;
  final DateTime? paidAt;
  final DateTime? createdAt;

  bool get payable => status == 'ISSUED';

  factory BillingInvoice.fromJson(Map<String, dynamic> json) => BillingInvoice(
    id: json['id'] as String? ?? '',
    number: json['number'] as String?,
    status: json['status'] as String? ?? '',
    totalMinor: (json['totalMinor'] as num?)?.toInt() ?? 0,
    vatMinor: (json['vatMinor'] as num?)?.toInt() ?? 0,
    currency: json['currency'] as String? ?? '',
    periodStart: _date(json['periodStart']),
    periodEnd: _date(json['periodEnd']),
    issuedAt: _date(json['issuedAt']),
    dueAt: _date(json['dueAt']),
    paidAt: _date(json['paidAt']),
    createdAt: _date(json['createdAt']),
  );
}

class BillingInvoicePage {
  const BillingInvoicePage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  final List<BillingInvoice> items;
  final int total;
  final int page;
  final int size;

  factory BillingInvoicePage.fromJson(Map<String, dynamic> json) =>
      BillingInvoicePage(
        items: ((json['items'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(BillingInvoice.fromJson)
            .toList(growable: false),
        total: (json['total'] as num?)?.toInt() ?? 0,
        page: (json['page'] as num?)?.toInt() ?? 0,
        size: (json['size'] as num?)?.toInt() ?? 0,
      );
}

Map<String, dynamic> _map(Object? value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
