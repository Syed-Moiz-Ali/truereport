import 'package:api_client/api_client.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

abstract class AdminApi {
  Future<PlatformAccount> createTechnician({
    required String email,
    required String displayName,
    required String initialPassword,
  });

  Future<PlatformAccount> resetTechnicianPassword(
    String userId,
    String newPassword,
  );

  Future<StaffMember> setTechnicianEnabled(
    String userId,
    bool enabled,
    String reason,
  );

  /// JC-04: branch switch for technician job creation.
  Future<WorkshopSettings> workshopSettings();

  Future<WorkshopSettings> updateTechnicianCreateJobs(bool enabled);

  /// M3-06: the organisation's plan, state and meters (read-only).
  Future<BillingSummary> billingSummary();

  /// M3-06: the organisation's invoices, newest first (read-only).
  Future<BillingInvoicePage> billingInvoices({int page = 0, int size = 20});

  /// M3-06: authenticated invoice PDF bytes (org-scoped on the server).
  Future<List<int>> billingInvoicePdf(String id);

  /// M5-03: organisation API keys (metadata only, M5-02 §F).
  Future<List<OrgApiKey>> apiKeys();

  /// M5-03: creates a key; the raw secret is in the response exactly once.
  Future<CreatedOrgApiKey> createApiKey({
    required String name,
    required List<String> scopes,
    String? workshopId,
    DateTime? expiresAt,
  });

  /// M5-03: revokes a key (idempotent on the server).
  Future<OrgApiKey> revokeApiKey(String id);

  /// M5-04: organisation outbound webhooks (metadata only, never the secret).
  Future<List<OrgWebhook>> webhooks();

  /// M5-04: creates a subscription; the signing secret is returned once.
  Future<CreatedOrgWebhook> createWebhook({
    required String url,
    required List<String> events,
    String? description,
  });

  /// M5-04: deactivates a subscription (delivery history stays readable).
  Future<void> deleteWebhook(String id);

  /// M5-04: sends one signed ping and returns the attempt outcome.
  Future<WebhookTestResult> testWebhook(String id);

  /// M5-04: the delivery log of one subscription, newest first.
  Future<WebhookDeliveryPage> webhookDeliveries(
    String id, {
    int page = 0,
    int size = 20,
  });

  /// JC-04: per-technician override; null clears it (inherit the branch).
  Future<StaffMember> setTechnicianCanCreateJobs(
    String userId,
    bool? canCreateJobs,
  );

  /// M2-06: branches the transfer cockpit may offer as a destination.
  Future<List<TransferBranch>> transferBranches();

  /// M2-06: outstanding-work review before a transfer.
  Future<TransferSummary> transferSummary(String userId);

  /// M2-06: moves a technician to another branch (reason required).
  Future<PlatformAccount> transferStaff(
    String userId,
    String workshopId,
    String reason,
  );

  Future<List<Category>> categories();

  Future<Category> createCategory(String slug, String labelEn, String labelAr);

  Future<Category> updateCategory(
    String id,
    String slug,
    String labelEn,
    String labelAr,
    int sortOrder,
    String status,
  );

  Future<Category> retireCategory(String id);

  Future<List<ItemSummary>> items({
    String search = '',
    String categoryId = '',
    String status = '',
  });

  Future<ItemDetail> itemDetail(String id);

  Future<ItemDetail> createItem(NewItem item);

  Future<ItemDetail> createDraft(String itemId);

  Future<ItemVersion> updateTranslation(
    String itemId,
    String versionId,
    String locale,
    String label,
    String instruction,
  );

  Future<ItemVersion> updateRules(
    String itemId,
    String versionId,
    ItemRules rules,
  );

  Future<ItemVersion> publish(String itemId, String versionId);

  Future<ItemSummary> retireItem(String itemId);

  Future<List<Reason>> reasons();

  Future<Reason> createReason(String code, String labelEn, String labelAr);

  Future<List<Equipment>> equipment();

  Future<Equipment> createEquipment(
    String code,
    String labelEn,
    String labelAr,
  );

  Future<List<Dropdown>> dropdowns();

  Future<Dropdown> createDropdown(String code, String labelEn, String labelAr);

  Future<DropdownValue> addDropdownValue(
    String dropdownId,
    String code,
    String labelEn,
    String labelAr,
  );

  Future<List<GuideImage>> guideImages();

  Future<GuideImage> uploadGuideImage({
    required List<int> bytes,
    required String filename,
    required String altEn,
    required String altAr,
    String? licenceNote,
  });

  Future<List<int>> guideImageBytes(String id);

  Future<GuideImage> retireGuideImage(String id);

  Future<List<StaffMember>> staff();

  Future<List<Category>> workshopCategories();

  Future<List<PublishedItem>> publishedItems({
    String search = '',
    String categoryId = '',
  });

  Future<List<TemplateSummary>> templates({bool includePlatform = true});

  Future<TemplateDetail> templateDetail(String id);

  Future<TemplateDetail> createTemplate({
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
  });

  Future<TemplateDetail> cloneTemplate(String id);

  Future<TemplateDetail> saveTemplateDraft({
    required String id,
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
    List<TemplateCategoryDraft>? categories,
    required List<TemplateItemDraft> items,
  });

  Future<TemplateDetail> createTemplateDraft(String id);

  Future<TemplateDetail> publishTemplate(String id);

  Future<ReportAdmin> report(String jobId);

  Future<ReportAdmin> retryReport(String jobId, {String? language});

  Future<ReportLinkResult> activateReportLink(String jobId);

  Future<ReportLinkResult> revokeReportLink(
    String jobId,
    String reasonCode,
    String? note,
  );

  Future<ReportLinkResult> setPdfDownload(String jobId, bool enabled);

  Future<List<int>> reportPdf(String jobId);

  Future<List<ReportDelivery>> deliveries(String jobId);

  /// Server capability for customer delivery channels.
  Future<List<DeliveryChannelOption>> deliveryChannels();

  /// FIX.4/IMP-47 readiness (counts only; optional per-job verdicts).
  Future<DeliveryReadiness> deliveryReadiness({String? jobId});

  /// Live language registry for customer delivery language.
  Future<List<WorkshopLanguage>> i18nLanguages();

  /// Best-effort UI language preference sync (L2-02): PUTs the existing
  /// `/i18n/me` endpoint; callers ignore failures (local switch stands).
  Future<void> setMeLanguage(String code);

  Future<ReportDelivery> sendDelivery(
    String jobId, {
    required String channel,
    required String language,
    required String idempotencyKey,
  });

  Future<ReportDelivery> retryDelivery(
    String jobId,
    String deliveryId, {
    required String idempotencyKey,
  });

  Future<List<TemplateVersionOption>> templateVersionOptions();

  Future<TemplateVersionView> templateVersion(String id, String versionId);

  Future<TemplateDetail> retireTemplate(String id);

  Future<List<AvailableTemplate>> availableTemplates();

  Future<JobTemplateDetail> templateVersionDetail(String versionId);

  Future<JobPage> cleanJobs({
    int page = 0,
    int size = 20,
    String status = '',
    String search = '',
    String from = '',
    String to = '',
  });

  Future<CleanJob> cleanJob(String id);

  Future<CleanJob> createCleanJob(NewCleanJob job);
  Future<CleanJob> rescheduleCleanJob(
    String jobId,
    String? scheduledAt,
    String reason,
    int version,
    int durationMinutes,
  );
  Future<CleanJob> unassignCleanJob(String jobId, String reason, int version);

  Future<CleanJob> updateCleanJob(String id, UpdateCleanJob job);

  Future<CleanJob> assignCleanJob(
    String jobId,
    String technicianId,
    String? reason, {
    int? version,
  });

  Future<CleanJob> cancelCleanJob(String jobId, String reason, {int? version});

  Future<CleanJob> updateJobConsent(
    String jobId, {
    required bool consentGranted,
    int? version,
    String? reason,
  });

  Future<List<JobAssignment>> jobAssignments(String jobId);

  Future<JobReview> jobReview(String jobId);

  Future<List<SubmissionRevision>> jobSubmissions(String jobId);

  Future<List<int>> reviewEvidenceBytes(String jobId, String evidenceId);

  /// R2-02: shares or hides one DOCUMENT evidence file on the customer report.
  Future<void> setEvidenceCustomerVisibility(
    String jobId,
    String evidenceId, {
    required bool customerVisible,
  });

  Future<List<int>> jobSignatureBytes(String jobId);

  Future<PublishChecklist> publishChecklist(String jobId);

  Future<CleanJob> approveJob(
    String jobId, {
    String? reason,
    String? safetyCapReason,
    int? version,
  });

  Future<CleanJob> rejectJob(
    String jobId,
    String reason, {
    int? version,
    Map<String, String> itemComments = const {},
  });

  Future<CleanJob> reopenJob(String jobId, String reason, {int? version});
  Future<CleanJob> recordJobReceipt(String jobId, String reason, int version);
  Future<CleanJob> closeJob(String jobId, String reason, int version);
  Future<List<JobHistoryEvent>> jobHistory(String jobId, {int page = 0});

  Future<PublicLink> publishJob(String jobId, {bool? pdfDownloadEnabled});

  Future<PublicLink> unpublishJob(String jobId, String reason);

  Future<PublicLink> rotateJobToken(String jobId);

  Future<PublicLink> revokeJob(String jobId, String reason);

  Future<PublicLink> publicLink(String jobId);

  Future<List<int>> jobQr(String jobId);

  Future<List<JobDocument>> jobDocuments(String jobId);

  Future<List<JobDocument>> retryJobDocument(String jobId, String type);

  Future<List<WorkshopNotification>> notifications({bool unreadOnly = false});

  Future<WorkshopNotification> readNotification(String id);

  Future<CleanJobCounts> cleanJobCounts();

  Future<WorkshopDashboard> workshopDashboard({int days = 14});
}

class TemplateCategoryDraft {
  const TemplateCategoryDraft({
    required this.categoryId,
    required this.sortOrder,
    this.included = true,
  });

  final String categoryId;
  final int sortOrder;
  final bool included;

  Map<String, dynamic> toJson() => {
    'categoryId': categoryId,
    'sortOrder': sortOrder,
    'included': included,
  };
}

class TemplateItemDraft {
  const TemplateItemDraft({
    required this.masterItemVersionId,
    required this.sortOrder,
  });

  final String masterItemVersionId;
  final int sortOrder;

  Map<String, dynamic> toJson() => {
    'masterItemVersionId': masterItemVersionId,
    'sortOrder': sortOrder,
  };
}

class NewItem {
  const NewItem({
    required this.stableCode,
    required this.categoryId,
    required this.labelEn,
    required this.labelAr,
    required this.instructionEn,
    required this.instructionAr,
    required this.resultOptions,
    required this.reasonCodes,
    required this.equipmentIds,
    required this.noteRequirement,
    required this.evidenceRequirement,
    required this.minPhotos,
    required this.sampleData,
    this.severityPolicy = '{}',
    this.applicability = '{}',
    this.guideImageId,
  });

  final String stableCode;
  final String categoryId;
  final String labelEn;
  final String labelAr;
  final String instructionEn;
  final String instructionAr;
  final List<String> resultOptions;
  final List<String> reasonCodes;
  final List<String> equipmentIds;
  final String noteRequirement;
  final String evidenceRequirement;
  final int minPhotos;
  final bool sampleData;
  final String severityPolicy;
  final String applicability;
  final String? guideImageId;

  Map<String, dynamic> toJson() => {
    'stableCode': stableCode,
    'categoryId': categoryId,
    'labelEn': labelEn,
    'labelAr': labelAr,
    'instructionEn': instructionEn,
    'instructionAr': instructionAr,
    'sampleData': sampleData,
    'resultOptions': resultOptions,
    'severityPolicy': severityPolicy,
    'applicability': applicability,
    'reasonCodes': reasonCodes,
    'noteRequirement': noteRequirement,
    'evidenceRequirement': evidenceRequirement,
    'minPhotos': minPhotos,
    'equipmentIds': equipmentIds,
    'guideImageId': guideImageId,
  };
}

class ItemRules {
  const ItemRules({
    required this.resultOptions,
    required this.reasonCodes,
    required this.equipmentIds,
    required this.noteRequirement,
    required this.evidenceRequirement,
    required this.minPhotos,
    this.severityPolicy = '{}',
    this.applicability = '{}',
    this.guideImageId,
  });

  final List<String> resultOptions;
  final List<String> reasonCodes;
  final List<String> equipmentIds;
  final String noteRequirement;
  final String evidenceRequirement;
  final int minPhotos;
  final String severityPolicy;
  final String applicability;
  final String? guideImageId;

  Map<String, dynamic> toJson() => {
    'resultOptions': resultOptions,
    'severityPolicy': severityPolicy,
    'applicability': applicability,
    'reasonCodes': reasonCodes,
    'noteRequirement': noteRequirement,
    'evidenceRequirement': evidenceRequirement,
    'minPhotos': minPhotos,
    'equipmentIds': equipmentIds,
    'guideImageId': guideImageId,
  };
}

class HttpAdminApi implements AdminApi {
  HttpAdminApi(this._api, this._endpoints);

  final ApiClient _api;
  final ApiEndpoints _endpoints;
  final Map<String, String> _publishRetryKeys = {};

  @override
  Future<PlatformAccount> createTechnician({
    required String email,
    required String displayName,
    required String initialPassword,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopTechnicians,
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {
        'email': email,
        'displayName': displayName,
        'initialPassword': initialPassword,
      },
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> resetTechnicianPassword(
    String userId,
    String newPassword,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.workshopTechnicianPasswordReset(userId),
      headers: {'Idempotency-Key': const Uuid().v7()},
      body: {'newPassword': newPassword},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<StaffMember> setTechnicianEnabled(
    String userId,
    bool enabled,
    String reason,
  ) async {
    final action = enabled ? 'reactivate' : 'disable';
    final data = await _api.postDynamic(
      '${_endpoints.workshopStaff.replaceFirst('/staff', '/technicians')}/$userId/$action',
      body: {'reason': reason},
    );
    return StaffMember.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<WorkshopSettings> workshopSettings() async {
    final data = await _api.getDynamic(_endpoints.workshopSettings);
    return WorkshopSettings.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<WorkshopSettings> updateTechnicianCreateJobs(bool enabled) async {
    final data = await _api.putDynamic(
      _endpoints.workshopSettings,
      body: {'technicianCreateJobs': enabled},
    );
    return WorkshopSettings.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<BillingSummary> billingSummary() async {
    final data = await _api.getDynamic(_endpoints.orgBilling);
    return BillingSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<BillingInvoicePage> billingInvoices({
    int page = 0,
    int size = 20,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.orgBillingInvoices,
      query: {'page': page, 'size': size},
    );
    return BillingInvoicePage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> billingInvoicePdf(String id) {
    return _api.getBytes(_endpoints.orgBillingInvoicePdf(id));
  }

  @override
  Future<List<OrgApiKey>> apiKeys() async {
    final data = await _api.getDynamic(_endpoints.orgApiKeys);
    return (data as List<dynamic>)
        .map((item) => OrgApiKey.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<CreatedOrgApiKey> createApiKey({
    required String name,
    required List<String> scopes,
    String? workshopId,
    DateTime? expiresAt,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.orgApiKeys,
      body: {
        'name': name,
        'scopes': scopes,
        'workshopId': ?workshopId,
        // ISO-8601 with an explicit zone: the server stores the UTC instant
        // (InstantTimes.parseStoredUtc). Never a bare wall clock.
        if (expiresAt != null) 'expiresAt': expiresAt.toUtc().toIso8601String(),
      },
    );
    return CreatedOrgApiKey.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<OrgApiKey> revokeApiKey(String id) async {
    final data = await _api.postDynamic(_endpoints.orgApiKeyRevoke(id));
    return OrgApiKey.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<OrgWebhook>> webhooks() async {
    final data = await _api.getDynamic(_endpoints.orgWebhooks);
    return (data as List<dynamic>)
        .map((item) => OrgWebhook.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<CreatedOrgWebhook> createWebhook({
    required String url,
    required List<String> events,
    String? description,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.orgWebhooks,
      body: {'url': url, 'events': events, 'description': ?description},
    );
    return CreatedOrgWebhook.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> deleteWebhook(String id) async {
    await _api.deleteDynamic(_endpoints.orgWebhook(id));
  }

  @override
  Future<WebhookTestResult> testWebhook(String id) async {
    final data = await _api.postDynamic(_endpoints.orgWebhookTest(id));
    return WebhookTestResult.fromJson(
      data is Map<String, dynamic> ? data : const <String, dynamic>{},
    );
  }

  @override
  Future<WebhookDeliveryPage> webhookDeliveries(
    String id, {
    int page = 0,
    int size = 20,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.orgWebhookDeliveries(id),
      query: {'page': page, 'size': size},
    );
    return WebhookDeliveryPage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<StaffMember> setTechnicianCanCreateJobs(
    String userId,
    bool? canCreateJobs,
  ) async {
    final data = await _api.putDynamic(
      _endpoints.workshopTechnicianCreateJobs(userId),
      body: {'canCreateJobs': canCreateJobs},
    );
    return StaffMember.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<TransferBranch>> transferBranches() async {
    final data = await _api.getDynamic(_endpoints.orgBranches);
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(TransferBranch.fromJson)
        .toList(growable: false);
  }

  @override
  Future<TransferSummary> transferSummary(String userId) async {
    final data = await _api.getDynamic(
      _endpoints.orgStaffTransferSummary(userId),
    );
    return TransferSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PlatformAccount> transferStaff(
    String userId,
    String workshopId,
    String reason,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.orgStaffTransfer(userId),
      body: {'workshopId': workshopId, 'reason': reason},
    );
    return PlatformAccount.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Category>> categories() async {
    final data = await _api.getDynamic(_endpoints.categories);
    return (data as List<dynamic>)
        .map((item) => Category.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Category> createCategory(
    String slug,
    String labelEn,
    String labelAr,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.categories,
      body: {
        'slug': slug,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': 0,
      },
    );
    return Category.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Category> updateCategory(
    String id,
    String slug,
    String labelEn,
    String labelAr,
    int sortOrder,
    String status,
  ) async {
    final data = await _api.putDynamic(
      _endpoints.category(id),
      body: {
        'slug': slug,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': sortOrder,
        'status': status,
      },
    );
    return Category.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Category> retireCategory(String id) async {
    final data = await _api.postDynamic(_endpoints.retireCategory(id));
    return Category.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<ItemSummary>> items({
    String search = '',
    String categoryId = '',
    String status = '',
  }) async {
    final data = await _api.getDynamic(
      _endpoints.items,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (categoryId.isNotEmpty) 'categoryId': categoryId,
        if (status.isNotEmpty) 'status': status,
      },
    );
    return (data as List<dynamic>)
        .map((item) => ItemSummary.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<ItemDetail> itemDetail(String id) async {
    final data = await _api.getDynamic(_endpoints.item(id));
    return ItemDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemDetail> createItem(NewItem item) async {
    final data = await _api.postDynamic(_endpoints.items, body: item.toJson());
    return ItemDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemDetail> createDraft(String itemId) async {
    final data = await _api.postDynamic(_endpoints.itemVersions(itemId));
    return ItemDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemVersion> updateTranslation(
    String itemId,
    String versionId,
    String locale,
    String label,
    String instruction,
  ) async {
    final data = await _api.putDynamic(
      _endpoints.itemVersionTranslation(itemId, versionId, locale),
      body: {'label': label, 'instruction': instruction},
    );
    return ItemVersion.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemVersion> updateRules(
    String itemId,
    String versionId,
    ItemRules rules,
  ) async {
    final data = await _api.putDynamic(
      _endpoints.itemVersionRules(itemId, versionId),
      body: rules.toJson(),
    );
    return ItemVersion.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemVersion> publish(String itemId, String versionId) async {
    final data = await _api.postDynamic(
      _endpoints.publishItemVersion(itemId, versionId),
    );
    return ItemVersion.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ItemSummary> retireItem(String itemId) async {
    final data = await _api.postDynamic(_endpoints.retireItem(itemId));
    return ItemSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Reason>> reasons() async {
    final data = await _api.getDynamic(_endpoints.reasons);
    return (data as List<dynamic>)
        .map((item) => Reason.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Reason> createReason(
    String code,
    String labelEn,
    String labelAr,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.reasons,
      body: {
        'code': code,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': 0,
      },
    );
    return Reason.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Equipment>> equipment() async {
    final data = await _api.getDynamic(_endpoints.equipment);
    return (data as List<dynamic>)
        .map((item) => Equipment.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Equipment> createEquipment(
    String code,
    String labelEn,
    String labelAr,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.equipment,
      body: {
        'code': code,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': 0,
      },
    );
    return Equipment.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Dropdown>> dropdowns() async {
    final data = await _api.getDynamic(_endpoints.dropdowns);
    return (data as List<dynamic>)
        .map((item) => Dropdown.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<Dropdown> createDropdown(
    String code,
    String labelEn,
    String labelAr,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.dropdowns,
      body: {
        'code': code,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': 0,
      },
    );
    return Dropdown.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<DropdownValue> addDropdownValue(
    String dropdownId,
    String code,
    String labelEn,
    String labelAr,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.dropdownValues(dropdownId),
      body: {
        'code': code,
        'labelEn': labelEn,
        'labelAr': labelAr,
        'sortOrder': 0,
      },
    );
    return DropdownValue.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<GuideImage>> guideImages() async {
    final data = await _api.getDynamic(_endpoints.guideImages);
    return (data as List<dynamic>)
        .map((item) => GuideImage.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<GuideImage> uploadGuideImage({
    required List<int> bytes,
    required String filename,
    required String altEn,
    required String altAr,
    String? licenceNote,
  }) async {
    final form = FormData();
    form.files.add(
      MapEntry('file', MultipartFile.fromBytes(bytes, filename: filename)),
    );
    form.fields.add(MapEntry('altEn', altEn));
    form.fields.add(MapEntry('altAr', altAr));
    if (licenceNote != null && licenceNote.isNotEmpty) {
      form.fields.add(MapEntry('licenceNote', licenceNote));
    }
    final data = await _api.postForm(_endpoints.guideImages, form);
    return GuideImage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> guideImageBytes(String id) =>
      _api.getBytes(_endpoints.guideImageContent(id));

  @override
  Future<GuideImage> retireGuideImage(String id) async {
    final data = await _api.postDynamic(_endpoints.retireGuideImage(id));
    return GuideImage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<StaffMember>> staff() async {
    final data = await _api.getDynamic(_endpoints.workshopStaff);
    return (data as List<dynamic>)
        .map((item) => StaffMember.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Legacy `inspection_jobs` archive only.
  ///
  @override
  Future<List<Category>> workshopCategories() async {
    final data = await _api.getDynamic(_endpoints.workshopMasterCategories);
    return (data as List<dynamic>)
        .map((item) => Category.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<PublishedItem>> publishedItems({
    String search = '',
    String categoryId = '',
  }) async {
    final data = await _api.getDynamic(
      _endpoints.workshopMasterItems,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (categoryId.isNotEmpty) 'categoryId': categoryId,
      },
    );
    return (data as List<dynamic>)
        .map((item) => PublishedItem.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<TemplateSummary>> templates({bool includePlatform = true}) async {
    final data = await _api.getDynamic(
      _endpoints.workshopTemplates,
      query: {if (includePlatform) 'includePlatform': 'true'},
    );
    return (data as List<dynamic>)
        .map((item) => TemplateSummary.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<TemplateDetail> templateDetail(String id) async {
    final data = await _api.getDynamic(_endpoints.workshopTemplate(id));
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> createTemplate({
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopTemplates,
      body: {
        'name': name,
        'description': description,
        'serviceType': serviceType,
        'vehicleType': vehicleType,
      },
    );
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> cloneTemplate(String id) async {
    final data = await _api.postDynamic(_endpoints.cloneWorkshopTemplate(id));
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> saveTemplateDraft({
    required String id,
    required String name,
    String? description,
    required String serviceType,
    String? vehicleType,
    List<TemplateCategoryDraft>? categories,
    required List<TemplateItemDraft> items,
  }) async {
    final data = await _api.putDynamic(
      _endpoints.workshopTemplateDraft(id),
      body: {
        'name': name,
        'description': description,
        'serviceType': serviceType,
        'vehicleType': vehicleType,
        if (categories != null)
          'categories': categories.map((cat) => cat.toJson()).toList(),
        'items': items.map((item) => item.toJson()).toList(),
      },
    );
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> createTemplateDraft(String id) async {
    final data = await _api.postDynamic(_endpoints.workshopTemplateDraft(id));
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> publishTemplate(String id) async {
    final data = await _api.postDynamic(_endpoints.publishWorkshopTemplate(id));
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportAdmin> report(String jobId) async {
    final data = await _api.getDynamic(_endpoints.workshopReport(jobId));
    return ReportAdmin.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportAdmin> retryReport(String jobId, {String? language}) async {
    final data = await _api.postDynamic(
      _endpoints.workshopReportRetry(jobId),
      body: language == null ? null : <String, dynamic>{'language': language},
    );
    return ReportAdmin.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportLinkResult> activateReportLink(String jobId) async {
    final data = await _api.postDynamic(
      _endpoints.workshopReportLink(jobId),
      body: const <String, dynamic>{},
    );
    return ReportLinkResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportLinkResult> revokeReportLink(
    String jobId,
    String reasonCode,
    String? note,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.workshopReportLinkRevoke(jobId),
      body: {'reasonCode': reasonCode, 'note': note},
    );
    return ReportLinkResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportLinkResult> setPdfDownload(String jobId, bool enabled) async {
    final data = await _api.putDynamic(
      _endpoints.workshopReportPdfSetting(jobId),
      body: {'enabled': enabled},
    );
    return ReportLinkResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> reportPdf(String jobId) {
    return _api.getBytes(_endpoints.workshopReportPdf(jobId));
  }

  @override
  Future<List<ReportDelivery>> deliveries(String jobId) async {
    final data = await _api.getDynamic(_endpoints.workshopJobDeliveries(jobId));
    return (data as List<dynamic>)
        .map((item) => ReportDelivery.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<DeliveryChannelOption>> deliveryChannels() async {
    final data = await _api.getDynamic(
      _endpoints.absolute('/api/v1/workshop/delivery-channels'),
    );
    if (data is! Map) return const <DeliveryChannelOption>[];
    final channels = data['channels'];
    if (channels is! List) return const <DeliveryChannelOption>[];
    return channels
        .whereType<Map<String, dynamic>>()
        .map(DeliveryChannelOption.fromJson)
        .toList(growable: false);
  }

  @override
  Future<DeliveryReadiness> deliveryReadiness({String? jobId}) async {
    final data = await _api.getDynamic(
      _endpoints.absolute('/api/v1/workshop/delivery/readiness'),
      query: {if (jobId != null && jobId.isNotEmpty) 'jobId': jobId},
    );
    return DeliveryReadiness.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<WorkshopLanguage>> i18nLanguages() async {
    final data = await _api.getDynamic(_endpoints.i18nLanguages);
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(WorkshopLanguage.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> setMeLanguage(String code) async {
    await _api.putDynamic(_endpoints.i18nMe, body: {'language': code});
  }

  @override
  Future<ReportDelivery> sendDelivery(
    String jobId, {
    required String channel,
    required String language,
    required String idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobDeliveries(jobId),
      headers: {'Idempotency-Key': idempotencyKey},
      body: {'channel': channel, 'language': language},
    );
    return ReportDelivery.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<ReportDelivery> retryDelivery(
    String jobId,
    String deliveryId, {
    required String idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobDeliveryRetry(jobId, deliveryId),
      headers: {'Idempotency-Key': idempotencyKey},
    );
    return ReportDelivery.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<TemplateVersionOption>> templateVersionOptions() async {
    final data = await _api.getDynamic(_endpoints.workshopTemplateVersions);
    return (data as List<dynamic>)
        .map(
          (item) =>
              TemplateVersionOption.fromJson(item as Map<String, dynamic>),
        )
        .toList(growable: false);
  }

  @override
  Future<TemplateVersionView> templateVersion(
    String id,
    String versionId,
  ) async {
    final data = await _api.getDynamic(
      _endpoints.workshopTemplateVersion(id, versionId),
    );
    return TemplateVersionView.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<TemplateDetail> retireTemplate(String id) async {
    final data = await _api.postDynamic(_endpoints.retireWorkshopTemplate(id));
    return TemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<AvailableTemplate>> availableTemplates() async {
    final data = await _api.getDynamic(_endpoints.workshopAvailableTemplates);
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AvailableTemplate.fromJson)
        .toList(growable: false);
  }

  @override
  Future<JobTemplateDetail> templateVersionDetail(String versionId) async {
    final data = await _api.getDynamic(
      _endpoints.workshopTemplateDetail(versionId),
    );
    return JobTemplateDetail.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<JobPage> cleanJobs({
    int page = 0,
    int size = 20,
    String status = '',
    String search = '',
    String from = '',
    String to = '',
  }) async {
    final data = await _api.getDynamic(
      _endpoints.workshopCleanJobs,
      query: {
        'page': page,
        'size': size,
        if (status.isNotEmpty) 'status': status,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (from.isNotEmpty) 'from': from,
        if (to.isNotEmpty) 'to': to,
      },
    );
    return JobPage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> cleanJob(String id) async {
    final data = await _api.getDynamic(_endpoints.workshopCleanJob(id));
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> rescheduleCleanJob(
    String jobId,
    String? scheduledAt,
    String reason,
    int version,
    int durationMinutes,
  ) async {
    final data = await _api.postDynamic(
      _endpoints
          .workshopJobReview(jobId)
          .replaceFirst('/review', '/reschedule'),
      body: {
        'scheduledAt': scheduledAt,
        'reason': reason,
        'version': version,
        'durationMinutes': durationMinutes,
      },
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> unassignCleanJob(
    String jobId,
    String reason,
    int version,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobReview(jobId).replaceFirst('/review', '/unassign'),
      body: {'reason': reason, 'version': version},
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> createCleanJob(NewCleanJob job) async {
    final data = await _api.postDynamic(
      _endpoints.workshopCleanJobs,
      headers: {'Idempotency-Key': job.idempotencyKey ?? const Uuid().v7()},
      body: job.toJson(),
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> updateCleanJob(String id, UpdateCleanJob job) async {
    final data = await _api.putDynamic(
      _endpoints.workshopCleanJob(id),
      body: job.toJson(),
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> assignCleanJob(
    String jobId,
    String technicianId,
    String? reason, {
    int? version,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.assignCleanWorkshopJob(jobId),
      body: {
        'technicianId': technicianId,
        'reason': reason,
        'version': version,
      },
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> cancelCleanJob(
    String jobId,
    String reason, {
    int? version,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.cancelCleanWorkshopJob(jobId),
      body: {'reason': reason, 'version': version},
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> updateJobConsent(
    String jobId, {
    required bool consentGranted,
    int? version,
    String? reason,
  }) async {
    final data = await _api.putDynamic(
      _endpoints.workshopJobConsent(jobId),
      body: {
        'consentGranted': consentGranted,
        'version': version,
        'reason': reason,
      },
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<JobAssignment>> jobAssignments(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints.workshopCleanJobAssignments(jobId),
    );
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(JobAssignment.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<SubmissionRevision>> jobSubmissions(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints
          .workshopJobReview(jobId)
          .replaceFirst('/review', '/submissions'),
    );
    return (data as List)
        .map(
          (row) => SubmissionRevision.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  @override
  Future<JobReview> jobReview(String jobId) async {
    final data = await _api.getDynamic(_endpoints.workshopJobReview(jobId));
    return JobReview.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> reviewEvidenceBytes(
    String jobId,
    String evidenceId,
  ) => _api.getBytes(
    '${_endpoints.workshopJobReview(jobId).replaceFirst('/review', '')}/evidence/$evidenceId/content',
  );

  @override
  Future<void> setEvidenceCustomerVisibility(
    String jobId,
    String evidenceId, {
    required bool customerVisible,
  }) async {
    await _api.putDynamic(
      _endpoints.workshopJobEvidenceVisibility(jobId, evidenceId),
      body: {'customerVisible': customerVisible},
    );
  }

  @override
  Future<List<int>> jobSignatureBytes(String jobId) => _api.getBytes(
    '${_endpoints.workshopJobReview(jobId).replaceFirst('/review', '')}/signature/content',
  );

  @override
  Future<PublishChecklist> publishChecklist(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints.workshopJobPublishChecklist(jobId),
    );
    return PublishChecklist.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> approveJob(
    String jobId, {
    String? reason,
    String? safetyCapReason,
    int? version,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobApprove(jobId),
      headers: {
        'Idempotency-Key': 'approve:$jobId:$version', // gate-allow: literal - idempotency-key prefix, not copy.
      },
      body: {
        'reason': reason,
        'safetyCapReason': safetyCapReason,
        'version': version,
      },
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> rejectJob(
    String jobId,
    String reason, {
    int? version,
    Map<String, String> itemComments = const {},
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobReject(jobId),
      body: {
        'reason': reason,
        'version': version,
        'itemComments': itemComments.entries
            .where((entry) => entry.value.trim().isNotEmpty)
            .map(
              (entry) => {'itemCode': entry.key, 'comment': entry.value.trim()},
            )
            .toList(),
      },
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> recordJobReceipt(
    String jobId,
    String reason,
    int version,
  ) async {
    final data = await _api.postDynamic(
      _endpoints
          .workshopJobReview(jobId)
          .replaceFirst('/review', '/acknowledge'),
      body: {'reason': reason, 'version': version},
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJob> closeJob(String jobId, String reason, int version) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobReview(jobId).replaceFirst('/review', '/close'),
      body: {'reason': reason, 'version': version},
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<JobHistoryEvent>> jobHistory(String jobId, {int page = 0}) async {
    final data = await _api.getDynamic(
      _endpoints.workshopJobReview(jobId).replaceFirst('/review', '/history'),
      query: {'page': page, 'size': 20},
    );
    return (data as List)
        .map(
          (value) =>
              JobHistoryEvent.fromJson(Map<String, dynamic>.from(value as Map)),
        )
        .toList();
  }

  @override
  Future<CleanJob> reopenJob(
    String jobId,
    String reason, {
    int? version,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobReject(jobId).replaceFirst('/reject', '/reopen'),
      body: {'reason': reason, 'version': version},
    );
    return CleanJob.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PublicLink> publishJob(
    String jobId, {
    bool? pdfDownloadEnabled,
  }) async {
    final attempt = '$jobId:$pdfDownloadEnabled';
    final key = _publishRetryKeys.putIfAbsent(attempt, () => const Uuid().v7());
    final data = await _api.postDynamic(
      _endpoints.workshopJobPublish(jobId),
      headers: {'Idempotency-Key': key},
      body: {'pdfDownloadEnabled': pdfDownloadEnabled},
    );
    final result = PublicLink.fromJson(data as Map<String, dynamic>);
    _publishRetryKeys.remove(attempt);
    return result;
  }

  @override
  Future<PublicLink> unpublishJob(String jobId, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobUnpublish(jobId),
      body: {'reason': reason},
    );
    return PublicLink.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PublicLink> rotateJobToken(String jobId) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobRotateToken(jobId),
      body: const <String, dynamic>{},
    );
    return PublicLink.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PublicLink> revokeJob(String jobId, String reason) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobRevoke(jobId),
      body: {'reason': reason},
    );
    return PublicLink.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<PublicLink> publicLink(String jobId) async {
    final data = await _api.getDynamic(_endpoints.workshopJobPublicLink(jobId));
    return PublicLink.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> jobQr(String jobId) =>
      _api.getBytes(_endpoints.workshopJobQr(jobId));

  @override
  Future<List<JobDocument>> jobDocuments(String jobId) async {
    final data = await _api.getDynamic(_endpoints.workshopJobDocuments(jobId));
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(JobDocument.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<JobDocument>> retryJobDocument(String jobId, String type) async {
    final data = await _api.postDynamic(
      _endpoints.workshopJobDocumentRetry(jobId, type),
    );
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(JobDocument.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<WorkshopNotification>> notifications({
    bool unreadOnly = false,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.workshopNotifications,
      query: {if (unreadOnly) 'unreadOnly': 'true'},
    );
    return (data as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(WorkshopNotification.fromJson)
        .toList(growable: false);
  }

  @override
  Future<WorkshopNotification> readNotification(String id) async {
    final data = await _api.postDynamic(
      _endpoints.readWorkshopNotification(id),
    );
    return WorkshopNotification.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CleanJobCounts> cleanJobCounts() async {
    final data = await _api.getDynamic(_endpoints.workshopCleanJobCounts);
    return CleanJobCounts.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<WorkshopDashboard> workshopDashboard({int days = 14}) async {
    final data = await _api.getDynamic(_endpoints.workshopDashboard(days));
    return WorkshopDashboard.fromJson(data as Map<String, dynamic>);
  }
}
