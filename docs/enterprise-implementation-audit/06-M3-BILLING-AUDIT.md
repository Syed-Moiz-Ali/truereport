# 06 - M3 Billing & Subscriptions Audit

Audited at HEAD `5f914e2`. Plan source: `M3-billing.md`, `00-decisions.md`
(manual invoicing, AED + 5% VAT, hybrid meters, suspension semantics #9).
Backend evidence: `inventory/surefire-summary.tsv`.

## Card-by-card

| Card | Requirement | Independent evidence at HEAD | Classification |
|---|---|---|---|
| M3-01 | Plans + subscriptions schema/seed | `BillingFoundationIntegrationTest` 2/2, `SubscriptionLifecycleTest` 5/5, `SubscriptionServiceTest` 10/10 green; `V174`/`V175` applied to the live schema; org creation starts the trial in the same transaction (`OrganisationService.java:199`); one subscription per org enforced by UNIQUE org FK | VERIFIED_COMPLETE (prices are PROPOSED until Q75 - see 17) |
| M3-02 | Entitlement service + usage counters (JC-08 core) | `EntitlementServiceTest` 19/19, `UsageServiceTest` 7/7 green; seat hard limit from distinct active users (`EntitlementService.java:153-168`); jobs ONLINE 402 / REPLAY accepted+flagged / suspended 403 (`:126-147,291`). `EntitlementEnforcementIntegrationTest` 5 run / 1 error on this shared DB (dev-seeded org left at its job limit by earlier runs; the same data-dependent test fails even alone - test isolation, not a product defect) | VERIFIED_COMPLETE (integration assertion blocked by test-DB state) |
| M3-03 | Manual invoicing + VAT + PDF | `InvoiceMoneyTest` 3/3 (14900 fils -> 745, HALF_UP edges), `InvoicingIntegrationTest` 10/10, `InvoicePdfTemplateTest` 3/3, `BillingInvoiceApiIntegrationTest` 3/3 green; sequence allocation and partial payments covered | VERIFIED_COMPLETE |
| M3-04 | Suspension enforcement sweep | `SuspensionSweepTest` 10/10, `SuspensionSweepIntegrationTest` 5/5, `SuspensionPublicLinkTest` 1/1 green (published public link stays readable while creates/publish are blocked) | VERIFIED_COMPLETE |
| M3-05 | Dunning + period rollover | `DunningSchedulerTest` 13/13 (fixed clock), `DunningSchedulerIntegrationTest` 4/4 green | VERIFIED_COMPLETE |
| M3-06 | Customer billing screens (workshop, view-only) | `CustomerBillingApiIntegrationTest` 2/2 green (OWNER/ADMIN 200, AREA_MANAGER/TECHNICIAN 403, anonymous 401); workshop billing widget tests in the green workshop suite | VERIFIED_COMPLETE |
| M3-07 | Platform billing console | `PlatformBillingApiIntegrationTest` 3/3 green; platform billing tests in the green platform suite; matcher `/platform/billing/**` OWNER+BILLING | VERIFIED_COMPLETE |
| M3-08 | Gateway seam (no live gateway) | `PaymentWebhookIntegrationTest` 5/5 green; `ManualPaymentProvider` throws not-implemented for checkout/webhook parse by design; live gateway is M5-08 | VERIFIED_COMPLETE for the seam; go-live DEFERRED |
| JC-08 | Meter/suspension for creates | delivered by M3-02/M3-04 (above); PROGRESS row still says TODO | VERIFIED_COMPLETE (tracker stale) |

## Gaps and notes

- Plan tiers and overage remain founder-unconfirmed (Q75/Q76) - values are
  seeded as PROPOSED; this is a business decision, not an implementation defect.
- Gateway go-live (M5-08) is deferred by the manual-invoicing decision (#3)
  and the open vendor pick (Q79) - not counted as a failure.
- `EntitlementEnforcementIntegrationTest` is not self-contained: it mutates the
  plan limits of a dev-seeded organisation and leaves them
  (`setPlanLimits`, `suspendSubscription`). Classified
  **BLOCKED_BY_TEST_INFRASTRUCTURE**, not a product defect.
