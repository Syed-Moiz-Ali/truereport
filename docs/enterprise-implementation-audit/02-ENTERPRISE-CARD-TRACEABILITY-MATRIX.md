# 02 - Enterprise Card Traceability Matrix

Card -> the tests the tracker itself names -> the result of those tests at HEAD
(`mvn -B verify` on 2026-12-21, 277 backend test classes; Flutter suite counts in 22).
`not run` means the named test is a Flutter/widget test or does not exist under that name.

| Card | Tracker status | Named test | Backend result at HEAD |
|---|---|---|---|
| M0-01 | DONE | - | - |
| M0-02 | DONE (rotation) — purge deferred (exception) | SecretCipherTest | 5 run / 0 fail / 0 err / 0 skip |
| M0-03 | DONE | ProductionSafetyGuardTest | 10 run / 0 fail / 0 err / 0 skip |
| M0-04 | DONE | ActuatorPrometheusSecurityTest | 1 run / 0 fail / 0 err / 0 skip |
| M0-05 | DONE | WorkshopTimezoneIntegrationTest | 3 run / 0 fail / 0 err / 0 skip |
| M0-06 | DONE | PasswordResetIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M0-07 | DONE | AuthRateLimitFilterTest | 10 run / 0 fail / 0 err / 0 skip |
| M0-07 | DONE | ClientIpResolverTest | 3 run / 0 fail / 0 err / 0 skip |
| M0-07 | DONE | AuthRateLimitIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M0-08 | DONE | PasswordResetPageTest | 2 run / 0 fail / 0 err / 0 skip |
| M0-09 | DONE | MigrationIntegrityTest | 2 run / 0 fail / 0 err / 2 skip |
| M0-10 | CLOSED | - | - |
| M1-01 | DONE | - | - |
| M1-02 | DONE | - | - |
| M1-03 | DONE | JwtV2ScopeIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M1-04 | DONE | OrgBackfillMigrationTest | 3 run / 0 fail / 0 err / 3 skip |
| M1-05 | DONE | OrganisationCreateIntegrationTest | 7 run / 0 fail / 0 err / 0 skip |
| M1-06 | DONE | - | - |
| M1-07 | DONE | - | - |
| M1-08 | DONE | EvidenceUploadLimitInterceptorTest | 5 run / 0 fail / 0 err / 0 skip |
| M1-08 | DONE | UploadLimitConfigTest | 3 run / 0 fail / 0 err / 0 skip |
| M1-08 | DONE | EvidenceUploadLimitHttpTest | 3 run / 0 fail / 0 err / 0 skip |
| M1-09 | SUPERSEDED → L1/L2 | - | - |
| M1-10 | DONE | - | - |
| M1-11 | DONE | - | - |
| M1-12 | DONE | SnapshotPinGuaranteesIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | TechnicianTemplatePinIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | OptionSnapshotRegressionTest | 5 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | JobConcurrencyIntegrationTest | 11 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | EvidenceRuleMinimumsTest | 1 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | UnifiedTemplateWorkflowIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M1-12 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M1-12 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M1-12 | DONE | SmsDeliveryIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| JC-01 | DONE | - | - |
| JC-02 | DONE | - | - |
| JC-03 | DONE | - | - |
| JC-04 | DONE | - | - |
| JC-05 | DONE | - | - |
| JC-06 | DONE | - | - |
| JC-07 | DONE | - | - |
| JC-08 | TODO | - | - |
| M2-01 | DONE | PlatformSubRolesIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M2-01 | DONE | PlatformRoleMigrationTest | 2 run / 0 fail / 0 err / 2 skip |
| M2-02 | DONE | OrgPermissionTest | 6 run / 0 fail / 0 err / 0 skip |
| M2-02 | DONE | TaxonomyVocabularyTest | 7 run / 0 fail / 0 err / 0 skip |
| M2-02 | DONE | AuditUnificationTest | 2 run / 0 fail / 0 err / 0 skip |
| M2-02 | DONE | AuditOrgColumnsMigrationTest | 2 run / 0 fail / 0 err / 2 skip |
| M2-03 | DONE | HybridParityTest | 2 run / 0 fail / 0 err / 0 skip |
| M2-03 | DONE | PlatformTaxonomyMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M2-04 | DONE | - | - |
| M2-05 | DONE | LegacyJobsCoverageTest | 4 run / 0 fail / 0 err / 0 skip |
| M2-05 | DONE | LegacyJobsRetirementTest | 2 run / 0 fail / 0 err / 0 skip |
| M2-06 | DONE | ManagementTransferIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M2-06 | DONE | HierarchyCoverageTest | 5 run / 0 fail / 0 err / 0 skip |
| M2-06 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M2-06 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M3-01 | DONE | BillingPlansSubscriptionsMigrationTest | 2 run / 0 fail / 0 err / 2 skip |
| M3-01 | DONE | BillingFoundationIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| M3-01 | DONE | SubscriptionLifecycleTest | 5 run / 0 fail / 0 err / 0 skip |
| M3-01 | DONE | SubscriptionServiceTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-01 | DONE | OrganisationCreateIntegrationTest | 7 run / 0 fail / 0 err / 0 skip |
| M3-02 | DONE | EntitlementServiceTest | 19 run / 0 fail / 0 err / 0 skip |
| M3-02 | DONE | UsageServiceTest | 7 run / 0 fail / 0 err / 0 skip |
| M3-02 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M3-02 | DONE | SuspensionPublicLinkTest | 1 run / 0 fail / 0 err / 0 skip |
| M3-03 | DONE | InvoiceMoneyTest | 3 run / 0 fail / 0 err / 0 skip |
| M3-03 | DONE | InvoicePdfTemplateTest | 3 run / 0 fail / 0 err / 0 skip |
| M3-03 | DONE | InvoicingIntegrationTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-03 | DONE | BillingInvoiceApiIntegrationTest | 3 run / 0 fail / 0 err / 0 skip |
| M3-03 | DONE | BillingInvoicesMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M3-04 | DONE | SuspensionSweepTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-04 | DONE | SubscriptionServiceTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-04 | DONE | SuspensionSweepIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M3-04 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M3-05 | DONE | DunningSchedulerTest | 13 run / 0 fail / 0 err / 0 skip |
| M3-05 | DONE | DunningSchedulerIntegrationTest | 4 run / 0 fail / 0 err / 0 skip |
| M3-05 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M3-06 | DONE | CustomerBillingApiIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| M3-06 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M3-06 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M3-06 | DONE | ReportModernPathCoverageTest | 3 run / 0 fail / 0 err / 0 skip |
| M3-07 | DONE | PlatformBillingApiIntegrationTest | 3 run / 0 fail / 0 err / 0 skip |
| M3-07 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M3-07 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M3-08 | DONE | PaymentWebhookIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M3-08 | DONE | PaymentWebhookMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M3-08 | DONE | ProductionSafetyGuardTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-08 | DONE | InvoicingIntegrationTest | 10 run / 0 fail / 0 err / 0 skip |
| M3-08 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M3-08 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M4-01 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M4-01 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M4-01 | DONE | BrandAssetServiceTest | 12 run / 0 fail / 0 err / 0 skip |
| M4-01 | DONE | OrganisationBrandPersistenceTest | 1 run / 0 fail / 0 err / 0 skip |
| M4-01 | DONE | OrganisationBrandMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M4-02 | DONE | BrandContrastTest | 6 run / 0 fail / 0 err / 0 skip |
| M4-02 | DONE | OrgBrandingServiceTest | 13 run / 0 fail / 0 err / 0 skip |
| M4-02 | DONE | OrgBrandingApiIntegrationTest | 3 run / 0 fail / 0 err / 0 skip |
| M4-02 | DONE | OrgPermissionTest | 6 run / 0 fail / 0 err / 0 skip |
| M4-02 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M4-02 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M4-03 | DONE | - | - |
| M4-04 | DONE | - | - |
| M4-05 | DONE | BrandProfileTest | 8 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | BrandResolverTest | 8 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | BrandedReportRenderTest | 4 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | PublicBrandingApiIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | PublicReportPdfRenderTest | 3 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | DeliveryEntityMutantsTest | 8 run / 0 fail / 0 err / 0 skip |
| M4-05 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M4-05 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M4-06 | DONE | - | - |
| M4-07 | DONE | - | - |
| M5-01 | DONE | OrganisationSsoConfigMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-01 | DONE | SsoConfigServiceTest | 9 run / 0 fail / 0 err / 0 skip |
| M5-01 | DONE | PlatformSsoConfigIntegrationTest | 4 run / 0 fail / 0 err / 0 skip |
| M5-01 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M5-01 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M5-02 | DONE | ApiKeysMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-02 | DONE | ApiKeyServiceTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-02 | DONE | ApiKeyRateLimiterTest | 1 run / 0 fail / 0 err / 0 skip |
| M5-02 | DONE | ApiKeyAuthenticationFilterTest | 6 run / 0 fail / 0 err / 0 skip |
| M5-02 | DONE | ApiKeyAuthIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M5-02 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M5-02 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M5-03 | DONE | - | - |
| M5-04 | DONE | WebhooksMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-04 | DONE | WebhookIntegrationTest | 6 run / 0 fail / 0 err / 0 skip |
| M5-04 | DONE | SubscriptionServiceTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-04 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M5-04 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M5-05 | DONE | PlanFeatureColumnsMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-05 | DONE | HttpSmsProviderTest | 7 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | SmsDeliveryProviderTest | 5 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | E164Test | 3 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | SmsProviderConfiguredConditionTest | 3 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | SmsProviderSelectionTest | 1 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | SmsDeliveryIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | EntitlementServiceTest | 19 run / 0 fail / 0 err / 0 skip |
| M5-05 | DONE | ProductionSafetyGuardTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | HttpWhatsAppProviderTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | WhatsAppDeliveryProviderTest | 5 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | WhatsAppProviderConfiguredConditionTest | 3 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | WhatsAppProviderSelectionTest | 1 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | WhatsAppDeliveryIntegrationTest | 3 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | EntitlementServiceTest | 19 run / 0 fail / 0 err / 0 skip |
| M5-06 | DONE | ProductionSafetyGuardTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | DeviceTokensMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-07 | DONE | HttpPushProviderTest | 11 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | PushProviderConfiguredConditionTest | 3 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | LoggingPushProviderTest | 5 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | PushRateLimiterTest | 3 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | PushProviderSelectionTest | 1 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | DeviceTokenApiIntegrationTest | 6 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | PushSenderIntegrationTest | 4 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | EntitlementServiceTest | 19 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | ProductionSafetyGuardTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-07 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M5-07 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M5-08 | TODO | - | - |
| M5-09 | DONE | IdTokenVerifierTest | 6 run / 0 fail / 0 err / 0 skip |
| M5-09 | DONE | OidcProviderClientTest | 6 run / 0 fail / 0 err / 0 skip |
| M5-09 | DONE | AuthRateLimitFilterTest | 10 run / 0 fail / 0 err / 0 skip |
| M5-09 | DONE | SsoLoginIntegrationTest | 12 run / 0 fail / 0 err / 0 skip |
| M5-09 | DONE | SsoLoginSchemaMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-09 | DONE | OrganisationSsoConfigMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M5-09 | DONE | PlatformSsoConfigIntegrationTest | 4 run / 0 fail / 0 err / 0 skip |
| M6-01 | DONE (proxy config) | - | - |
| M6-02 | DONE | BackupCryptoTest | 6 run / 0 fail / 0 err / 0 skip |
| M6-02 | DONE | BackupScriptsTest | 6 run / 0 fail / 0 err / 0 skip |
| M6-02 | DONE | BackupRestoreDrillTest | 1 run / 0 fail / 0 err / 1 skip |
| M6-03 | DONE | - | - |
| M6-04 | DONE | - | - |
| M6-05 | DONE | WorkerLeaseServiceTest | 9 run / 0 fail / 0 err / 0 skip |
| M6-05 | DONE | WorkerLeaseIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-05 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M6-05 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | InMemoryRateLimitStoreTest | 9 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | JdbcRateLimitStoreIntegrationTest | 9 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | RateLimitStoreConfigTest | 4 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | AuthRateLimitFilterTest | 10 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | AuthRateLimitIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | ApiKeyRateLimiterTest | 1 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | ApiKeyAuthenticationFilterTest | 6 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | PushRateLimiterTest | 3 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | PushSenderIntegrationTest | 4 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | SmsDeliveryProviderTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | WhatsAppDeliveryProviderTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | JobCreationRateLimitTest | 1 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | TechnicianJobCreateRateLimitHttpTest | 1 run / 0 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M6-06 | DONE (seam) — trigger not met (single instance) | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M6-07 | DONE | - | - |
| M6-08 | DONE | RequestIdFilterTest | 3 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | MdcUserFilterTest | 3 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | PiiSanitizerTest | 4 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | DefaultErrorTrackingServiceTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | SentryEnvelopeSenderTest | 4 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | ApiExceptionHandlerErrorTrackingTest | 6 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | ApiExceptionHandlerTest | 8 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | ActuatorPrometheusSecurityTest | 1 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | ReferenceCoverageTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-08 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M6-08 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M6-09 | DONE | RetentionPolicyIntegrationTest | 6 run / 0 fail / 0 err / 0 skip |
| M6-09 | DONE | OrgDataRightsIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M6-09 | DONE | RetentionServiceCoverageTest | 2 run / 0 fail / 0 err / 0 skip |
| M6-09 | DONE | RetentionServiceTest | 2 run / 0 fail / 0 err / 0 skip |
| M6-09 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M6-09 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M6-10 | TOOLING DONE; DROPS DEFERRED (evidence window) — TODO: the actual drops | - | - |
| M6-11 | DONE (pack) - engagement = founder/external follow-up | - | - |
| M6-12 | DONE (2026-12-18 cycle) — RECURRING, next due 2027-03-18 | - | - |
| M7-01 | DONE | SignupIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M7-01 | DONE | SignupRateLimitIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-01 | DONE | SignupServiceGateTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-01 | DONE | AuthRateLimitFilterTest | 10 run / 0 fail / 0 err / 0 skip |
| M7-01 | DONE | MigrationIntegrityTest | 2 run / 0 fail / 0 err / 2 skip |
| M7-01 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M7-01 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M7-02 | DONE | SignupCaptchaVerifierTest | 9 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | DisposableEmailDomainsTest | 4 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | SignupAbuseControlsIntegrationTest | 5 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | SignupServiceGateTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | SignupIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | SignupRateLimitIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | AuthRateLimitFilterTest | 10 run / 0 fail / 0 err / 0 skip |
| M7-02 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M7-02 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M7-03 | DONE | - | - |
| M7-04 | DONE | DemoOrgMigrationTest | 1 run / 0 fail / 0 err / 1 skip |
| M7-04 | DONE | DemoOrgServiceIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| M7-04 | DONE | PlatformDemoEndpointIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-04 | DONE | DemoRefreshSchedulerTest | 4 run / 0 fail / 0 err / 0 skip |
| M7-04 | DONE | UsageServiceTest | 7 run / 0 fail / 0 err / 0 skip |
| M7-04 | DONE | SuspensionSweepTest | 10 run / 0 fail / 0 err / 0 skip |
| M7-04 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M7-04 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M7-05 | DONE | PublicPlansEndpointTest | 2 run / 0 fail / 0 err / 0 skip |
| M7-06 | DONE (templates) - founder/legal review pending | - | - |
| M7-07 | DONE - placeholders pending Q98 | - | - |
| M7-08 | DONE | ActivationMetricsIntegrationTest | 1 run / 0 fail / 0 err / 0 skip |
| M7-08 | DONE | SignupIntegrationTest | 8 run / 0 fail / 0 err / 0 skip |
| M7-08 | DONE | DemoOrgServiceIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| M7-08 | DONE | ContentReviewBackfillCoverageTest | 4 run / 1 fail / 0 err / 0 skip |
| M7-08 | DONE | EntitlementEnforcementIntegrationTest | 5 run / 0 fail / 1 err / 0 skip |
| M5-08 |  | - | - |
| M4-04 |  | - | - |
| M7-05 |  | - | - |
| L3-01 |  | - | - |
| L0-01 | DONE | - | - |
| L1-01 | DONE | - | - |
| L1-02 | DONE | - | - |
| L2-01 | DONE | - | - |
| L2-02 | DONE | - | - |
| L2-03 | DONE | - | - |
| L3-01 | DONE | - | - |
| L3-02 | DONE | TranslationGateCoverageTest | 9 run / 0 fail / 0 err / 0 skip |
| L3-02 | DONE | ApiExceptionHandlerTest | 8 run / 0 fail / 0 err / 0 skip |
| L4-01 | DONE | OrganisationLanguageServiceTest | 9 run / 0 fail / 0 err / 0 skip |
| L4-01 | DONE | OrganisationLanguageIntegrationTest | 2 run / 0 fail / 0 err / 0 skip |
| L4-01 | DONE | LocalizationServiceBranchesTest | 7 run / 0 fail / 0 err / 0 skip |
| L5-01 | DONE | - | - |
| L6-01 | DONE | - | - |
| TPL0-01 | PROPOSED | - | - |
| TPL1-01 | PROPOSED | - | - |
| TPL1-02 | PROPOSED | - | - |
| TPL2-01 | PROPOSED | - | - |
| TPL2-02 | PROPOSED | - | - |
| TPL3-01 | PROPOSED | - | - |
| TPL3-02 | PROPOSED | - | - |
| TPL4-01 | PROPOSED | - | - |
| TPL4-02 | PROPOSED | - | - |
| TPL5-01 | PROPOSED | - | - |
| TPL6-01 | PROPOSED | - | - |
| TPL7-01 | PROPOSED | - | - |