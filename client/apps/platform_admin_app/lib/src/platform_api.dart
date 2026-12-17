import 'package:api_client/api_client.dart';
import 'package:uuid/uuid.dart';

import 'features/billing/billing_models.dart';
import 'platform_models.dart';

abstract class PlatformAdminApi {
  Future<HierarchyResponse> hierarchy({String search = '', String status = ''});
  Future<HierarchyWorkshop> workshopDetail(String workshopId);
  Future<PlatformAccount> createUser({
    required String email,
    required String displayName,
    required String temporaryPassword,
    required String role,
    required String workshopId,
    String? bayAssignment,
    String? certifications,
  });
  Future<List<PlatformAccount>> platformAdmins();
  Future<PlatformAccount> createPlatformAdmin({
    required String email,
    required String displayName,
    required String temporaryPassword,
  });
  Future<PlatformAccount> disablePlatformAdmin(String userId, String reason);
  Future<HierarchyWorkshop> registerWorkshop({
    required String name,
    required String contactEmail,
    String? timezone,
  });
  Future<List<String>> timezones();
  Future<PlatformAccount> disableUser(String userId, String reason);
  Future<PlatformAccount> reactivateUser(String userId, String reason);
  Future<PlatformAccount> transferUser(
    String userId,
    String workshopId,
    String reason,
  );
  Future<PlatformAccount> resetUserPassword(String userId, String newPassword);
  Future<HierarchyWorkshop> updateWorkshop(
    String id, {
    String? name,
    String? location,
    String? contactEmail,
    String? timezone,
    List<String>? enabledLanguages,
    String? defaultLanguage,
  });
  Future<HierarchyWorkshop> deactivateWorkshop(String id, String reason);
  Future<HierarchyWorkshop> reactivateWorkshop(String id, String reason);

  // -------------------------------------------------- M3-07 billing console
  Future<List<PlatformBillingPlan>> billingPlans();
  Future<PlatformBillingPage> billingSubscriptions({
    String status = '',
    int page = 0,
    int size = 20,
  });
  Future<PlatformBillingSummary> billingSubscription(String organisationId);
  Future<PlatformInvoicePage> billingInvoices(
    String organisationId, {
    int page = 0,
    int size = 20,
  });
  Future<PlatformInvoiceDetail> billingInvoice(String id);
  Future<List<int>> billingInvoicePdf(String id);
  Future<PlatformInvoiceDetail> issueInvoice(String id);
  Future<PlatformInvoiceDetail> recordInvoicePayment(
    String id, {
    required int amountMinor,
    required String method,
    String? reference,
  });
  Future<PlatformInvoiceDetail> voidInvoice(String id, String reason);
}

class HttpPlatformAdminApi implements PlatformAdminApi {
  HttpPlatformAdminApi(this._api, this._endpoints);

  final ApiClient _api;
  final ApiEndpoints _endpoints;

  @override
  Future<HierarchyResponse> hierarchy({
    String search = '',
    String status = '',
  }) async {
    final data = await _api.getDynamic(
      _endpoints.hierarchy,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (status.trim().isNotEmpty) 'status': status.trim(),
      },
    );
    return HierarchyResponse.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<HierarchyWorkshop> workshopDetail(String workshopId) async {
    final data = await _api.getDynamic(
      _endpoints.workshopHierarchy(workshopId),
    );
    return HierarchyWorkshop.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> createUser({
    required String email,
    required String displayName,
    required String temporaryPassword,
    required String role,
    required String workshopId,
    String? bayAssignment,
    String? certifications,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.platformUsers,
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {
        'email': email,
        'displayName': displayName,
        'temporaryPassword': temporaryPassword,
        'role': role,
        'workshopId': workshopId,
        'bayAssignment': ?bayAssignment,
        'certifications': ?certifications,
      },
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<PlatformAccount>> platformAdmins() async {
    final data = await _api.getDynamic(_endpoints.platformAdmins);
    return (data as List<dynamic>? ?? <dynamic>[])
        .map((item) => PlatformAccount.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<PlatformAccount> createPlatformAdmin({
    required String email,
    required String displayName,
    required String temporaryPassword,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.platformAdmins,
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {
        'email': email,
        'displayName': displayName,
        'temporaryPassword': temporaryPassword,
      },
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> disablePlatformAdmin(
    String userId,
    String reason,
  ) async {
    final data = await _api.patchDynamic(
      _endpoints.disablePlatformAdmin(userId),
      body: {'reason': reason},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<HierarchyWorkshop> registerWorkshop({
    required String name,
    required String contactEmail,
    String? timezone,
  }) async {
    // Branch/location is no longer collected: a workshop is identified by its
    // name and contact email, and the branch column stays null.
    final data = await _api.postDynamic(
      _endpoints.platformWorkshops,
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {'name': name, 'contactEmail': contactEmail, 'timezone': ?timezone},
    );
    return HierarchyWorkshop.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<String>> timezones() async {
    final data = await _api.getDynamic(_endpoints.platformTimezones);
    return (data as List<dynamic>? ?? <dynamic>[])
        .map((item) => item as String)
        .toList(growable: false);
  }

  @override
  Future<PlatformAccount> disableUser(String userId, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.disableUser(userId),
      body: {'reason': reason},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> reactivateUser(String userId, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.reactivateUser(userId),
      body: {'reason': reason},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> transferUser(
    String userId,
    String workshopId,
    String reason,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.transferUser(userId),
      body: {'workshopId': workshopId, 'reason': reason},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<HierarchyWorkshop> updateWorkshop(
    String id, {
    String? name,
    String? location,
    String? contactEmail,
    String? timezone,
    List<String>? enabledLanguages,
    String? defaultLanguage,
  }) async {
    final data = await _api.putDynamic(
      _endpoints.platformWorkshop(id),
      body: {
        'name': ?name,
        'location': ?location,
        'contactEmail': ?contactEmail,
        'timezone': ?timezone,
        // L4-01 org language config; omitted fields keep the stored value.
        'enabledLanguages': ?enabledLanguages,
        'defaultLanguage': ?defaultLanguage,
      },
    );
    return HierarchyWorkshop.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> resetUserPassword(
    String userId,
    String newPassword,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.platformPasswordReset(userId),
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {'newPassword': newPassword},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<HierarchyWorkshop> deactivateWorkshop(String id, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.deactivatePlatformWorkshop(id),
      body: {'reason': reason},
    );
    return HierarchyWorkshop.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<HierarchyWorkshop> reactivateWorkshop(String id, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.reactivatePlatformWorkshop(id),
      body: {'reason': reason},
    );
    return HierarchyWorkshop.fromJson(data as Map<String, dynamic>);
  }

  // -------------------------------------------------- M3-07 billing console

  @override
  Future<List<PlatformBillingPlan>> billingPlans() async {
    final data = await _api.getDynamic(_endpoints.platformBillingPlans);
    return (data as List<dynamic>? ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(PlatformBillingPlan.fromJson)
        .toList(growable: false);
  }

  @override
  Future<PlatformBillingPage> billingSubscriptions({
    String status = '',
    int page = 0,
    int size = 20,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.platformBillingSubscriptions,
      query: {
        if (status.trim().isNotEmpty) 'status': status.trim().toUpperCase(),
        'page': page,
        'size': size,
      },
    );
    return PlatformBillingPage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformBillingSummary> billingSubscription(
    String organisationId,
  ) async {
    final data = await _api.getDynamic(
      _endpoints.platformBillingSubscription(organisationId),
    );
    return PlatformBillingSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformInvoicePage> billingInvoices(
    String organisationId, {
    int page = 0,
    int size = 20,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.platformBillingInvoices,
      query: {'organisationId': organisationId, 'page': page, 'size': size},
    );
    return PlatformInvoicePage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformInvoiceDetail> billingInvoice(String id) async {
    final data = await _api.getDynamic(_endpoints.platformBillingInvoice(id));
    return PlatformInvoiceDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> billingInvoicePdf(String id) {
    return _api.getBytes(_endpoints.platformBillingInvoicePdf(id));
  }

  @override
  Future<PlatformInvoiceDetail> issueInvoice(String id) async {
    final data = await _api.postDynamic(
      _endpoints.platformBillingInvoiceIssue(id),
      headers: {'Idempotency-Key': const Uuid().v7()},
    );
    return PlatformInvoiceDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformInvoiceDetail> recordInvoicePayment(
    String id, {
    required int amountMinor,
    required String method,
    String? reference,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.platformBillingInvoicePayments(id),
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {
        'amountMinor': amountMinor,
        'method': method,
        'reference': ?reference,
      },
    );
    return PlatformInvoiceDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformInvoiceDetail> voidInvoice(String id, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.platformBillingInvoiceVoid(id),
      body: {'reason': reason},
    );
    return PlatformInvoiceDetail.fromJson(data as Map<String, dynamic>);
  }
}
