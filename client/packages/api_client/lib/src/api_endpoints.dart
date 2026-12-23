class ApiEndpoints {
  const ApiEndpoints({required this.baseUrl});

  final String baseUrl;

  static const String _root = '/api/v1';

  String absolute(String path) => '$baseUrl$path';

  String get authMe => '$_root/auth/me';
  String get authLogin => '$_root/auth/login';
  String get authVerifyTwoFactor => '$_root/auth/2fa/verify';
  String get authRefresh => '$_root/auth/refresh';
  String get authLogout => '$_root/auth/logout';
  String get authChangePassword => '$_root/auth/change-password';
  String get authPasswordRequest => '$_root/auth/password/request';
  String get authPasswordReset => '$_root/auth/password/reset';

  // M7-03 self-signup (M7-01/M7-02 server endpoints, M7-go-to-market §F).
  String get signupRequestVerification =>
      '$_root/public/signup/request-verification';
  String get signupVerify => '$_root/public/signup/verify';
  String get signupComplete => '$_root/public/signup/complete';

  // M1-06 switch protocol (M1-03 server endpoints): re-bind the session's
  // active scope on the current refresh family.
  String get authSelectOrganisation => '$_root/auth/select-organisation';
  String get authSelectWorkshop => '$_root/auth/select-workshop';

  String get hierarchy => '$_root/platform/hierarchy';
  String get platformWorkshops => '$_root/platform/workshops';
  String get platformTimezones => '$_root/platform/timezones';
  String platformDashboard(int days) => '$_root/platform/dashboard?days=$days';
  String workshopHierarchy(String workshopId) =>
      '$_root/platform/workshops/$workshopId/hierarchy';
  String get platformUsers => '$_root/platform/users';
  String get platformAdmins => '$_root/platform/admins';
  String disablePlatformAdmin(String userId) =>
      '$_root/platform/admins/$userId/disable';
  String platformPasswordReset(String userId) =>
      '$_root/platform/users/$userId/password-reset';
  String get workshopTechnicians => '$_root/workshop/technicians';
  String workshopTechnicianPasswordReset(String userId) =>
      '$_root/workshop/technicians/$userId/password-reset';
  String disableUser(String userId) => '$_root/platform/users/$userId/disable';
  String reactivateUser(String userId) =>
      '$_root/platform/users/$userId/reactivate';
  String transferUser(String userId) =>
      '$_root/platform/users/$userId/transfer';
  String get auditEvents => '$_root/platform/audit-events';
  String get auditEventsExport => '$_root/platform/audit-events/export';

  String get categories => '$_root/platform/master/categories';
  String category(String id) => '$_root/platform/master/categories/$id';
  String retireCategory(String id) =>
      '$_root/platform/master/categories/$id/retire';
  String get items => '$_root/platform/master/items';
  String item(String id) => '$_root/platform/master/items/$id';
  String itemVersions(String itemId) =>
      '$_root/platform/master/items/$itemId/versions';
  String itemVersionTranslation(
    String itemId,
    String versionId,
    String locale,
  ) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/translations/$locale';
  String itemVersionRules(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/rules';
  String publishItemVersion(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/publish';
  String retireItem(String itemId) =>
      '$_root/platform/master/items/$itemId/retire';

  String get reasons => '$_root/platform/master/reasons';
  String get equipment => '$_root/platform/master/equipment';
  String get dropdowns => '$_root/platform/master/dropdowns';
  String dropdownValues(String dropdownId) =>
      '$_root/platform/master/dropdowns/$dropdownId/values';
  String get guideImages => '$_root/platform/master/guide-images';
  String guideImageContent(String id) =>
      '$_root/platform/master/guide-images/$id/content';
  String retireGuideImage(String id) =>
      '$_root/platform/master/guide-images/$id/retire';

  String get workshopMasterCategories => '$_root/workshop/master/categories';
  String get workshopMasterItems => '$_root/workshop/master/items';

  String get workshopStaff => '$_root/workshop/staff';
  String get workshopSettings => '$_root/workshop/settings';

  // M3-06 customer billing console (§F) - read-only for ORG_OWNER/ORG_ADMIN.
  String get orgBilling => '$_root/org/billing';

  // M4-03: the signed-in organisation's brand profile (M4-02 §F).
  String get orgBranding => '$_root/org/branding';

  // M5-03: organisation API key management (M5-02 §F, API_KEYS_MANAGE).
  String get orgApiKeys => '$_root/org/api-keys';
  String orgApiKeyRevoke(String id) => '$_root/org/api-keys/$id/revoke';

  // M5-04: organisation outbound webhooks (§F, WEBHOOKS_MANAGE).
  String get orgWebhooks => '$_root/org/webhooks';
  String orgWebhook(String id) => '$_root/org/webhooks/$id';
  String orgWebhookTest(String id) => '$_root/org/webhooks/$id/test';
  String orgWebhookDeliveries(String id) =>
      '$_root/org/webhooks/$id/deliveries';

  // M2-06 management transfer cockpit (org-scoped; the server authorises by
  // role and branch, so a WORKSHOP_ADMIN session may call these too).
  String get orgBranches => '$_root/org/branches';
  String orgStaffTransferSummary(String userId) =>
      '$_root/org/staff/$userId/transfer-summary';
  String orgStaffTransfer(String userId) => '$_root/org/staff/$userId/transfer';

  // M4-07: the public brand for a known organisation slug (M4-05 §F) - the
  // technician path (§L: technicians get 403 on the authenticated endpoint).
  String publicBranding(String slug) =>
      '$_root/public/branding?slug=${Uri.encodeQueryComponent(slug)}';
  String get orgBillingInvoices => '$_root/org/billing/invoices';
  String orgBillingInvoicePdf(String id) =>
      '$_root/org/billing/invoices/$id/pdf';

  // M3-07 platform billing console (§F) - OWNER+BILLING at the billing matcher.
  String get platformBillingPlans => '$_root/platform/billing/plans';
  String get platformBillingSubscriptions =>
      '$_root/platform/billing/subscriptions';
  String platformBillingSubscription(String organisationId) =>
      '$_root/platform/billing/subscriptions/$organisationId';
  String get platformBillingInvoices => '$_root/platform/billing/invoices';
  String platformBillingInvoice(String id) =>
      '$_root/platform/billing/invoices/$id';
  String platformBillingInvoicePdf(String id) =>
      '$_root/platform/billing/invoices/$id/pdf';
  String platformBillingInvoiceIssue(String id) =>
      '$_root/platform/billing/invoices/$id/issue';
  String platformBillingInvoicePayments(String id) =>
      '$_root/platform/billing/invoices/$id/payments';
  String platformBillingInvoiceVoid(String id) =>
      '$_root/platform/billing/invoices/$id/void';
  String workshopTechnicianCreateJobs(String userId) =>
      '$_root/workshop/technicians/$userId/create-jobs';
  String get workshopAvailableTemplates =>
      '$_root/workshop/template-versions/available';
  String workshopTemplateDetail(String versionId) =>
      '$_root/workshop/template-versions/$versionId';
  String get workshopCleanJobs => '$_root/workshop/jobs';
  String workshopDashboard(int days) => '$_root/workshop/dashboard?days=$days';
  String get workshopCleanJobCounts => '$_root/workshop/jobs/counts';
  String workshopCleanJob(String id) => '$_root/workshop/jobs/$id';
  String workshopJobConsent(String id) => '$_root/workshop/jobs/$id/consent';
  String assignCleanWorkshopJob(String id) => '$_root/workshop/jobs/$id/assign';
  String cancelCleanWorkshopJob(String id) => '$_root/workshop/jobs/$id/cancel';
  String workshopCleanJobAssignments(String id) =>
      '$_root/workshop/jobs/$id/assignments';
  String workshopJobReview(String id) => '$_root/workshop/jobs/$id/review';
  String workshopJobEvidenceVisibility(String id, String evidenceId) =>
      '$_root/workshop/jobs/$id/evidence/$evidenceId/customer-visibility';
  String workshopJobPublishChecklist(String id) =>
      '$_root/workshop/jobs/$id/publish-checklist';
  String workshopJobApprove(String id) => '$_root/workshop/jobs/$id/approve';
  String workshopJobReject(String id) => '$_root/workshop/jobs/$id/reject';
  String workshopJobPublish(String id) => '$_root/workshop/jobs/$id/publish';
  String workshopJobUnpublish(String id) =>
      '$_root/workshop/jobs/$id/unpublish';
  String workshopJobRotateToken(String id) =>
      '$_root/workshop/jobs/$id/rotate-token';
  String workshopJobRevoke(String id) => '$_root/workshop/jobs/$id/revoke';
  String workshopJobPublicLink(String id) =>
      '$_root/workshop/jobs/$id/public-link';
  String workshopJobQr(String id) => '$_root/workshop/jobs/$id/qr';
  String workshopJobDocuments(String id) =>
      '$_root/workshop/jobs/$id/documents';
  String workshopJobDocumentRetry(String id, String type) =>
      '$_root/workshop/jobs/$id/documents/$type/retry';
  String get workshopNotifications => '$_root/workshop/notifications';
  String readWorkshopNotification(String id) =>
      '$_root/workshop/notifications/$id/read';

  String workshopReport(String jobId) => '$_root/workshop/jobs/$jobId/report';
  String workshopReportRetry(String jobId) =>
      '$_root/workshop/jobs/$jobId/report/retry';
  String workshopReportLink(String jobId) =>
      '$_root/workshop/jobs/$jobId/report/link';
  String workshopReportLinkRevoke(String jobId) =>
      '$_root/workshop/jobs/$jobId/report/link/revoke';
  String workshopReportPdfSetting(String jobId) =>
      '$_root/workshop/jobs/$jobId/report/pdf-download';
  String workshopReportPdf(String jobId) =>
      '$_root/workshop/jobs/$jobId/report/pdf';
  String workshopJobDeliveries(String jobId) =>
      '$_root/workshop/jobs/$jobId/deliveries';
  String workshopJobDeliveryRetry(String jobId, String deliveryId) =>
      '$_root/workshop/jobs/$jobId/deliveries/$deliveryId/retry';
  // ------------------------------------------------- clean technician API
  String get technicianAvailableTemplates =>
      '$_root/technician/template-versions/available';
  String get technicianCleanJobs => '$_root/technician/jobs';
  String technicianCleanJob(String id) => '$_root/technician/jobs/$id';
  String technicianCleanStart(String id) => '$_root/technician/jobs/$id/start';
  String technicianCleanChecklist(String id) =>
      '$_root/technician/jobs/$id/checklist';
  String technicianCleanItem(String jobId, String itemCode) =>
      '$_root/technician/jobs/$jobId/items/$itemCode';
  String technicianCleanSummary(String id) =>
      '$_root/technician/jobs/$id/summary';
  String technicianCleanReview(String id) =>
      '$_root/technician/jobs/$id/review';
  String technicianCleanSignature(String id) =>
      '$_root/technician/jobs/$id/signature';
  String technicianCleanComplete(String id) =>
      '$_root/technician/jobs/$id/complete';
  String technicianCleanSync(String id) => '$_root/technician/jobs/$id/sync';
  String technicianSyncConflicts(String id) =>
      '$_root/technician/jobs/$id/sync/conflicts';
  String technicianCleanEvidenceInit(String jobId, String itemCode) =>
      '$_root/technician/jobs/$jobId/items/$itemCode/evidence/init';
  String technicianCleanEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
  ) => '$_root/technician/jobs/$jobId/items/$itemCode/evidence/$evidenceId';
  String technicianCleanEvidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
  ) =>
      '$_root/technician/jobs/$jobId/items/$itemCode/evidence/$evidenceId/content';
  String technicianCleanEvidenceComplete(
    String jobId,
    String itemCode,
    String evidenceId,
  ) =>
      '$_root/technician/jobs/$jobId/items/$itemCode/evidence/$evidenceId/complete';
  String technicianCleanEvidenceList(String jobId, String itemCode) =>
      '$_root/technician/jobs/$jobId/items/$itemCode/evidence';
  String technicianCleanVehiclePhoto(String jobId) =>
      '$_root/technician/jobs/$jobId/vehicle-photo';
  String technicianCleanVehiclePhotoContent(String jobId) =>
      '$_root/technician/jobs/$jobId/vehicle-photo/content';
  String technicianCleanVehiclePhotoUpload(String jobId, String photoId) =>
      '$_root/technician/jobs/$jobId/vehicle-photo/$photoId/content';
  String technicianCleanVehiclePhotoComplete(String jobId, String photoId) =>
      '$_root/technician/jobs/$jobId/vehicle-photo/$photoId/complete';

  // M5-07: this device's push token lifecycle (register on sign-in,
  // deactivate on sign-out).
  String get technicianDevices => '$_root/technician/devices';
  String technicianDevice(String id) => '$_root/technician/devices/$id';

  String get workshopTemplates => '$_root/workshop/templates';
  String get workshopTemplateVersions => '$_root/workshop/templates/versions';
  String workshopTemplate(String id) => '$_root/workshop/templates/$id';
  String workshopTemplateDraft(String id) =>
      '$_root/workshop/templates/$id/draft';
  String cloneWorkshopTemplate(String id) =>
      '$_root/workshop/templates/$id/clone';
  String publishWorkshopTemplate(String id) =>
      '$_root/workshop/templates/$id/publish';
  String retireWorkshopTemplate(String id) =>
      '$_root/workshop/templates/$id/retire';
  String workshopTemplateVersion(String id, String versionId) =>
      '$_root/workshop/templates/$id/versions/$versionId';

  // ---------------------------------------------------------------- i18n
  String get i18nLanguages => '$_root/i18n/languages';
  String get i18nMe => '$_root/i18n/me';
  String get platformContentLanguages =>
      '$_root/platform/i18n/content/languages';
  String get platformContentUnits => '$_root/platform/i18n/content/units';
  String platformContentTranslation(
    String entityType,
    String entityId,
    String field,
  ) => '$_root/platform/i18n/content/$entityType/$entityId/$field';
  String get contentReview => '$_root/platform/i18n/content/review';
  String get contentReviewSummary =>
      '$_root/platform/i18n/content/review/summary';
  String get contentReviewBulkApprove =>
      '$_root/platform/i18n/content/review/bulk-approve';
  String get contentReviewApproveSelected =>
      '$_root/platform/i18n/content/review/approve-selected';
  String get contentFailedJobs => '$_root/platform/i18n/content/jobs/failed';
  String get contentRetryFailed => '$_root/platform/i18n/content/jobs/retry';
  String get contentBackfill => '$_root/platform/i18n/content/backfill';
  String contentGenerate(
    String entityType,
    String entityId,
    String field,
    String lang,
  ) =>
      '$_root/platform/i18n/content/$entityType/$entityId/$field/$lang/generate';
  String contentReviewAction(
    String entityType,
    String entityId,
    String field,
  ) => '$_root/platform/i18n/content/$entityType/$entityId/$field/review';
  String get platformOverview => '$_root/platform/overview';
  String platformWorkshop(String workshopId) =>
      '$_root/platform/workshops/$workshopId';
  String deactivatePlatformWorkshop(String workshopId) =>
      '$_root/platform/workshops/$workshopId/deactivate';
  String reactivatePlatformWorkshop(String workshopId) =>
      '$_root/platform/workshops/$workshopId/reactivate';

  // ------------------------------------------------------- master config
  String get categoriesReorder => '$_root/platform/master/categories/reorder';
  String get itemsReorder => '$_root/platform/master/items/reorder';
  String itemDraft(String itemId) =>
      '$_root/platform/master/items/$itemId/draft';
  String itemDuplicate(String itemId) =>
      '$_root/platform/master/items/$itemId/duplicate';
  String itemMetadata(String itemId) =>
      '$_root/platform/master/items/$itemId/metadata';
  String itemVersionConfig(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/config';
  String itemVersionEvidenceRules(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/evidence-rules';
  String itemVersionIssueFields(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/issue-fields';
  String itemVersionMeasurementBands(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/measurement-bands';
  String itemVersionAssembled(String itemId, String versionId) =>
      '$_root/platform/master/items/$itemId/versions/$versionId/assembled';

  String get optionSets => '$_root/platform/master/option-sets';
  String optionSet(String id) => '$_root/platform/master/option-sets/$id';
  String retireOptionSet(String id) =>
      '$_root/platform/master/option-sets/$id/retire';
  String optionSetValues(String id) =>
      '$_root/platform/master/option-sets/$id/values';
  String optionSetValue(String id, String valueId) =>
      '$_root/platform/master/option-sets/$id/values/$valueId';
  String retireOptionSetValue(String id, String valueId) =>
      '$_root/platform/master/option-sets/$id/values/$valueId/retire';
  String reorderOptionSetValues(String id) =>
      '$_root/platform/master/option-sets/$id/values/reorder';

  String get masterTemplates => '$_root/platform/master/templates';
  String masterTemplate(String id) => '$_root/platform/master/templates/$id';
  String masterTemplateVersions(String id) =>
      '$_root/platform/master/templates/$id/versions';
  String masterTemplateVersion(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId';
  String masterTemplateVersionItems(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/items';
  String masterTemplateVersionCategories(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/categories';
  String masterTemplateVersionStages(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/stages';
  String masterTemplateVersionSelfService(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/self-service';
  String publishMasterTemplate(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/publish';
  String approveMasterTemplate(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/approve';
  String rejectMasterTemplate(String id, String versionId) =>
      '$_root/platform/master/templates/$id/versions/$versionId/reject';
  String retireMasterTemplate(String id) =>
      '$_root/platform/master/templates/$id/retire';

  String get seedDefaultChecklist => '$_root/platform/seed/default-checklist';
  String get configHealth => '$_root/platform/config-health';
  String configHealthEntity(String entityType) =>
      '$_root/platform/config-health/$entityType';
  String impactAnalysis(String entityType, String id) =>
      '$_root/platform/master/$entityType/$id/impact';
  String get configReleases => '$_root/platform/releases';
  String configReleaseTransition(String id, String action) =>
      '$_root/platform/releases/$id/$action';
}
