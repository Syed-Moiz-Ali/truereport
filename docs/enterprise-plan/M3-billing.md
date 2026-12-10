Status: DRAFT, last updated 2026-12-10

# MODULE M3 — Billing: Plans, Subscriptions, Usage Meters, Manual Invoicing (+ JC-08)

Preconditions: M1 (org model, JWT v2, JC-01..JC-06) and M2 (platform roles +
matchers incl. `/platform/billing/**` seam, audit unification) merged.
Fixed inputs: UAE AED + 5% VAT; manual invoicing first with gateway seam
(Razorpay/Stripe later); one subscription per organisation; customers only
VIEW plan/usage — only PLATFORM_OWNER/PLATFORM_BILLING change them; hard
limits on seats + jobs/month; soft meters storage/deliveries; counter rows
updated transactionally (R-9), never COUNT(*) on the create path; suspension
per decision #9. **M3 must not touch branding (M4)** — invoice PDF uses plain
platform letterhead layout only, no tenant brand fields.

## A. Current state (verified)

- No plan/subscription/invoice/payment code anywhere (scoped greps empty,
  verification pass); no billing env vars; `WorkshopJobAdminService.create`
  has no entitlement check (M1 extracts it to shared `JobCreationService` — the
  meter hook goes there).
- Precedents to reuse: transactional counters pattern is *not* present — today
  counts are queries (`PlatformJobStore.countJobs:221` COUNT(*), dashboard
  aggregates `:339-407`); delivery throttling counts recent rows
  (`DeliveryService.java:161` minusHours(1)) — explicitly **not** the M3 pattern.
- Email: only real provider is SMTP (`delivery/SmtpEmailProvider.java:16,34-46`);
  there is no generic mail service — dunning needs a small `MailService`
  sender in shared (or reuse delivery provider with new message type).
- Storage caps exist at filesystem layer: object 50MB / total 20GB defaults
  (`shared/storage/FileSystemObjectStorage.java:48-49`) — global ops caps,
  not per-org meters.
- Membership counting exists per workshop only
  (`WorkshopMembershipRepository.java:28-30` countByWorkshopIdAndRole/Status);
  org-distinct seat counting is new.
- Org suspension lever exists at org level from M1 (`organisations.status`);
  subscription suspension in M3 is a *separate, softer* state (see §C).

## B. Gap list

| Kind | Items |
|---|---|
| Missing | plans, subscriptions, invoices, payments, usage counters/periods, entitlement service, dunning scheduler, billing screens (both apps) |
| Partial | Job-create path has no meter hook (JC-01 extraction in M1 creates the seam); email only via delivery provider |
| Needs refactor | None structural — M3 is additive beside `tenancy/` as new `billing/` Modulith module |
| Keep as is | Manual-ledger design from ADR-3 (subscription state local, gateway later); audit via M2 unified writer |

## C. Target design

- **Two suspension levels, deliberately distinct:** `organisations.status=DISABLED`
  (platform manual kill-switch: login blocked, M1 CurrentUserService check) vs
  `subscriptions.status=SUSPENDED` (non-payment: login still works to *view*,
  but new publishing, new jobs incl. technician creates online, and new users
  blocked — decision #9). Conflating them would lock customers out of paying.
- **Lifecycle:** TRIALING (14d, no card — manual model) → ACTIVE (first invoice
  issued by BILLING/OWNER; manual payment recorded → PAID) → PAST_DUE (unpaid at
  due date; grace 14d; dunning emails day 1/7/13) → SUSPENDED (grace exhausted;
  decision #9 blocks) → ACTIVE on payment; CANCELLED terminal (platform action).
- **Meters:** jobs/month via counter row incremented **in the job-create tx**
  (shared creation service); seats via distinct-active-user query at check time
  (correct under disable/enable, indexed — not counter-based); storage snapshot
  from object inventory sum per org prefix (M1 keys `orgs/{oid}/…`), refreshed
  daily by scheduler, soft only; deliveries via counter in delivery-send tx, soft.
- **Offline replay rule (JC-08, founder-confirmed):** replayed `job_create` ops are
  accepted even over the job meter (flagged in audit payload), blocked only when
  subscription is SUSPENDED/CANCELLED or org DISABLED (then rejected-but-retained,
  syncs after reactivation). Online creates enforce both meter and suspension.

## D. Data model (Flyway V170+; renumber by merge order after M2's V167–V169)

| Version | Table | Spec |
|---|---|---|
| V170 | `plans` | `id BINARY(16) PK`, `code VARCHAR(32) NN UNIQUE`, `name VARCHAR(120) NN`, `price_minor BIGINT NN` (AED minor = fils; 14900 = AED 149), `currency CHAR(3) NN DEFAULT 'AED'`, `vat_rate_bps INT NN DEFAULT 500`, `included_seats INT NN`, `included_branches INT NN`, `included_jobs_monthly INT NN`, `storage_soft_bytes BIGINT NN`, `deliveries_soft_monthly INT NN`, `active BOOLEAN NN DEFAULT TRUE`, audit cols |
| V170 | `subscriptions` | `id BINARY(16) PK`, `organisation_id FK NN UNIQUE`, `plan_id FK NN`, `status VARCHAR(24) NN CHECK IN ('TRIALING','ACTIVE','PAST_DUE','SUSPENDED','CANCELLED')`, `current_period_start DATETIME(6) NN`, `current_period_end DATETIME(6) NN`, `trial_ends_at DATETIME(6) NULL`, `grace_ends_at DATETIME(6) NULL`, `provider VARCHAR(24) NN DEFAULT 'MANUAL'`, `gateway_ref VARCHAR(120) NULL`, audit cols, index `(status,current_period_end)` |
| V171 | `usage_counters` | `organisation_id FK`, `period_start DATE`, `jobs_created INT NN DEFAULT 0`, `deliveries_sent INT NN DEFAULT 0`, `storage_bytes_snapshot BIGINT NN DEFAULT 0`, `updated_at`; `PK(organisation_id,period_start)` — incremented in job-create/delivery txs |
| V171 | `subscription_events` | append-only: `id, subscription_id FK, event_type VARCHAR(40), payload_json TEXT, occurred_at` |
| V172 | `invoices` | `id BINARY(16) PK`, `number VARCHAR(32) NN UNIQUE` (e.g. `INV-2026-000123`), `organisation_id FK`, `subscription_id FK`, `status CHECK IN ('DRAFT','ISSUED','PAID','VOID')`, `subtotal_minor BIGINT`, `vat_rate_bps INT`, `vat_minor BIGINT`, `total_minor BIGINT`, `currency CHAR(3) NN DEFAULT 'AED'`, `buyer_name VARCHAR(200)`, `buyer_trn VARCHAR(15) NULL`, `seller_name VARCHAR(200)`, `seller_trn VARCHAR(15) NULL`, `period_start/period_end DATE`, `issued_at`, `due_at`, `paid_at NULL`, `gateway_ref NULL`, `created_by` (platform user) |
| V172 | `invoice_lines` | `id, invoice_id FK, description VARCHAR(255), quantity INT, unit_minor BIGINT, amount_minor BIGINT` |
| V172 | `invoice_sequences` | `year INT PK`, `last_number INT NN DEFAULT 0` — allocated with `SELECT … FOR UPDATE` inside invoice-issue tx |
| V173 | `payment_records` | `id, invoice_id FK, amount_minor BIGINT, method VARCHAR(24) CHECK IN ('MANUAL_TRANSFER','CASH','CARD_GATEWAY' future), reference VARCHAR(120) NULL, recorded_by, recorded_at` + `payment_webhook_events(provider, provider_event_id UNIQUE, payload_hash, received_at, processed_at)` (seam only; populated when gateway lands) |

Seed (V170 data migration or platform-seeded on first boot — choose migration seeding):
**PROPOSED price table (founder-confirm D4; prices excl. VAT):**

| Plan | Price/mo | Branches | Seats | Jobs/mo | Storage (soft) | Deliveries/mo (soft) |
|---|---|---|---|---|---|---|
| Starter | **AED 149** | 1 | 5 | 200 | 10 GB | 500 |
| Growth | **AED 449** | 5 | 25 | 1,000 | 50 GB | 2,500 |
| Enterprise | **AED 1,499** | unlimited (999) | 100 | 5,000 | 250 GB | 10,000 |

Overage (proposed): jobs AED 1/job beyond included (billed next period, never hard-blocked
mid-month for online creates? — **hard limit** per fixed input: online create beyond included
jobs → blocked with upgrade prompt; offline replay accepted+flagged, overage invoiced).

## E. Backend design

New module `billing/` (Modulith sibling of tenancy):
- `EntitlementService`: `checkJobCreate(org, context ONLINE|REPLAY)`, `checkSeatCreate(org)`,
  `checkPublish(org)` — reads subscription+plan+counter; returns decision object, throws
  `ApiException(402, "JOB_LIMIT_EXCEEDED"|403 "SUBSCRIPTION_SUSPENDED", ...)` with usage payload.
  Called from shared `JobCreationService` (M1 JC-01), publish path
  (`WorkshopJobAdminService.publish:1403`), user-create paths (HierarchyService/StaffService).
- `UsageService`: `incrementJobs(orgId)` inside creation tx (counter row upsert);
  `recordDelivery(orgId)` in delivery-send tx; `refreshStorageSnapshot()` scheduler (daily,
  sums object inventory by org prefix — FS walk or S3 list; FS-only v1 per decision #4).
- `SubscriptionService`: trial start (on org create hook from M1-05 — trial auto-starts),
  period rollover, grace computation, suspend/reactivate (writes status + org audit events
  via M2 unified writer), cancel. Status changes append `subscription_events`.
- `InvoiceService`: issue (sequence allocation tx, VAT math in minor units:
  `vat = round(subtotal * bps / 10000)`), record manual payment (invoice → PAID when
  cumulative payments ≥ total; partial payments allowed, balance tracked), void (DRAFT/ISSUED only).
- `PaymentProvider` interface + `ManualPaymentProvider` (records only; `createCheckout`/
  `parseWebhook` throw `notImplemented` until gateway card) + webhook endpoint
  `POST /platform/billing/webhooks/{provider}` permitAll+HMAC skeleton storing
  `payment_webhook_events` (provider secret env name only; Razorpay/Stripe later).
- `DunningScheduler` (`@Scheduled` daily): due soon / past-due day-1/7/13 / suspended
  notices to billing_email + org owners via new `shared/mail/MailService` (SMTP).
- Transactions: counter increments join the caller's tx (job create / delivery send);
  invoice issue lock sequence row FOR UPDATE; payment recording tx updates invoice status.

## F. API contract

Platform (OWNER/BILLING writes; SUPPORT_RO reads; matcher from M2-01):

| Endpoint | Request → Response | Errors |
|---|---|---|
| `GET/POST /api/v1/platform/billing/plans` | plan CRUD (price/allowances) → plan DTO | 422 validation |
| `POST /api/v1/platform/organisations/{oid}/subscription` | `{planId, trialDays?}` → subscription (usually auto-created at org create; this reassigns plan) | 404, 409 already-subscribed |
| `GET /api/v1/platform/organisations/{oid}/billing` | subscription + usage + invoices summary | 404 neutral |
| `POST /api/v1/platform/billing/subscriptions/{id}/suspend|reactivate|cancel` | reason → status change + event | 409 invalid transition |
| `POST /api/v1/platform/billing/invoices` | `{organisationId, periodStart, periodEnd}` → DRAFT invoice w/ lines (plan price + overage) | 422 |
| `POST /api/v1/platform/billing/invoices/{id}/issue` | → ISSUED + number allocated | 409 if not DRAFT |
| `POST /api/v1/platform/billing/invoices/{id}/payments` | `{amountMinor, method, reference}` → invoice status/balance | 422 amount ≤ 0 |
| `GET /api/v1/platform/billing/invoices/{id}/pdf` | PDF bytes (Chromium, plain layout) | 404 |

Customer (ORG_OWNER/ORG_ADMIN view-only — **no POST/PATCH anywhere customer-side**):

| Endpoint | Response |
|---|---|
| `GET /api/v1/org/billing` | plan, status, period, trial/grace ends, included vs used (seats/jobs/storage/deliveries), overage estimate |
| `GET /api/v1/org/billing/invoices` (paged) | invoice list w/ status/balance |
| `GET /api/v1/org/billing/invoices/{id}` (+`/pdf`) | detail + PDF |

Enforcement errors (existing problem shape): job create over limit →
`402 JOB_LIMIT_EXCEEDED` {limit, used, planCode}; suspended →
`403 SUBSCRIPTION_SUSPENDED`; seat create over limit → `402 SEAT_LIMIT_EXCEEDED`;
publish while suspended → `403 SUBSCRIPTION_SUSPENDED`. Public links: **never affected** (decision #9).

## G. Business rules (testable)

1. One subscription per org (unique FK). Customers cannot write billing resources (403 at matcher+service).
2. Seats = distinct ACTIVE users across all org branches (org+workshop memberships); checked at user-create/invite-accept, not at login.
3. Jobs meter increments in job-create tx (online tech+admin creates); offline replay increments too but is never rejected for meter (flagged overage event).
4. Trial: 14 days from org creation; trial org gets Starter allowances; expiry without first invoice → PAST_DUE-equivalent block? — decided: trial end → SUSPENDED unless plan assigned+invoice issued (platform action).
5. Grace: PAST_DUE 14 days from due date; creates/publishes still allowed during grace; dunning at day 1/7/13 (email).
6. SUSPENDED blocks: online job creates (admin+tech), publish, user creates/invites. Never blocks: login/view, existing public links, technician sync of *existing* jobs' items, offline job replay (retained), payments.
7. Invoice numbering: per_calendar_year sequential, no reuse on VOID.
8. VAT: 5% (500bps) on (plan price + overage); amounts in minor units (fils) end-to-end; buyer TRN optional at issue, required-field warning for Enterprise.
9. Partial payments allowed; invoice PAID only when cumulative ≥ total; overpayment → credit noted in event (no refund flow v1).
10. Plan downgrade: takes effect next period; if current usage exceeds new limits, no retroactive block — next period enforced.
11. Storage/deliveries are soft: warnings at 80%/100% (in-app + email), never hard-blocked by meter (FS global caps still apply ops-side).

## H. Background jobs / events / schedulers

- `DunningScheduler` daily: trial-end −3d, past-due 1/7/13, suspended notice, period rollover (reset counters, mint next period invoice DRAFT for ACTIVE subs).
- `StorageSnapshotJob` daily (with dunning tick): per-org storage sums.
- Events (audit via M2 writer + subscription_events): SUBSCRIPTION_STARTED/TRIAL_END/PAST_DUE/SUSPENDED/REACTIVATED/CANCELLED, INVOICE_ISSUED/PAID/VOID, USAGE_OVER_LIMIT (per period, once).

## I. Client work per app

| App | Screens |
|---|---|
| workshop_admin | Settings → **Plan & usage** section (ORG_OWNER/ORG_ADMIN only; hidden for AREA_MANAGER per D6): plan card (name, price excl. VAT, period, status pill incl. TRIAL/PAST_DUE/SUSPENDED), usage bars (seats x/y, jobs this month x/y, storage, deliveries), invoices list → detail + PDF download. Over-limit errors surface from job/staff flows as upgrade prompts (static copy "contact TrueReport sales" in v1 — no in-app checkout while manual invoicing). Suspended banner on shell when SUSPENDED |
| platform_admin | Organisations record → **Billing tab**: subscription card (plan select, status actions suspend/reactivate/cancel — OWNER/BILLING), usage (same meters), invoices table + issue/record-payment/void, plans admin screen (price/allowance edit, audited). SUPPORT_RO: read-only everywhere |
| technician | No billing screens. Create-job errors only: over-limit/suspended copy keys; offline queued state unchanged |

i18n keys (en first, desk translates): billing.planTitle, billing.usageSeats/Jobs/Storage/Deliveries,
billing.trialEnds, billing.pastDue, billing.suspended, billing.limitJobs/limitSeats, invoice.* fields.

## J. Security and tenancy

- Matcher (from M2-01): `/platform/billing/**` OWNER+BILLING writes, SUPPORT_RO GET.
- Customer billing endpoints: scope ORG required; oid always from token (path org id ignored/must match → neutral 404 pattern).
- Invoice numbers/TRN are business data, not secrets; PDFs served only to entitled roles.
- Manual payment recording requires reason/reference; all billing mutations audit-logged with actor (founder/BILLING user id).
- Abuse: invoice-sequence allocation locked tx; webhook skeleton stores payload hash only pre-gateway.

## K. Observability

Counters: `billing.jobs_created{source}`, `billing.limit_blocked{kind}`, `billing.suspended_orgs` gauge,
`billing.invoices_issued{status}`. Alert: dunning scheduler failure; storage snapshot lag >48h.

## L. Tests

- **Suspension matrix (decision #9):** suspended org → online job create 403, tech create 403, publish 403, user create 403, login 200, old public link 200, offline replay retained then syncs after reactivation.
- **Meters:** counter increments in-tx (rollback on job-create failure leaves counter unchanged);
  seat distinct-count across branches (same user 2 branches = 1); over-limit online block at exactly limit+1; offline replay over limit accepted + flagged once/period.
- **Money:** VAT math fixtures (14900 fils → vat 745); sequence allocation concurrent issues unique+gapless per year; partial→PAID transition; VOID keeps number.
- **Dunning:** scheduler fixtures advance clock → emails at day 1/7/13, none after payment.
- **Authz:** customer POST /org/billing/** → 403; BILLING token writes plans but master-data POST → 403; SUPPORT_RO GET billing → 200, POST payment → 403.

## M. Rollout

Order vs M2: after M2-01 (matcher) — endpoints can land before platform sub-roles UI polish.
Backfill: seed orgs (none prod) get Starter TRIALING subscriptions at M3 deploy (Java migration inserts + events).
Env (names only): `BILLING_*` none required v1 (manual); gateway secrets later (`PAYMENT_PROVIDER`, webhook secret names assigned at gateway card).
Rollback: disable by setting all plans inactive? No — rollback = code revert; subscription rows remain valid data; enforcement checks behind `billing.enforcement.enabled` config (default true) for emergency disable.

## N. Acceptance criteria

☐ Plans seeded (3 tiers, AED, VAT 500bps) ☐ Org gets TRIALING subscription auto at creation ☐ Job meter increments transactionally; offline replay rules proven ☐ Seat limit blocks at boundary, distinct-user counting proven ☐ Invoice lifecycle issue→partial→PAID with sequential numbers + PDF ☐ Dunning emails at grace checkpoints (fake SMTP capture) ☐ Suspension matrix (§L) green incl. public-link readability ☐ Customer screens view-only; platform BILLING can operate billing without master-data access ☐ No branding fields touched (M4 boundary)

## O. Agent task cards (~1 dev-day each)

| ID | Title | Goal | Read first | Create/change | Steps |
|---|---|---|---|---|---|
| M3-01 | Plans + subscriptions schema/seed | V170–V171 tables + proposed price seed | M1 org schema; `Workshop.java` pattern | Flyway; billing module skeleton | Tables §D; seed 3 plans §D table; subscription auto-create hook on org creation |
| M3-02 | Entitlement service + counters (JC-08 core) | Check points in shared creation service; usage_counters tx increments | JC-01 creation service; `PlatformJobStore.java:653+` insert; delivery send tx | `billing/EntitlementService`, `UsageService` | checkJobCreate/checkSeat/checkPublish; ONLINE vs REPLAY semantics §G.3/§G.6; counter upsert in caller tx |
| M3-03 | Manual invoicing + VAT + PDF | Issue/pay/void lifecycle, numbering, invoice PDF | Chromium report pipeline (reports module); sequence pattern | invoices V172; InvoiceService; PDF template | Minor-unit math; FOR UPDATE sequence; partial payments; plain-layout PDF |
| M3-04 | Suspension enforcement sweep | Decision #9 at publish/create/invite points | publish path `WorkshopJobAdminService.java:1403+`; user-create paths | service checks | Single check helper; suspended-matrix tests §L |
| M3-05 | Dunning + period rollover scheduler | Trial/grace emails, counter reset, next-period drafts | SMTP provider; audit writer | `DunningScheduler`, MailService | Daily tick; day-1/7/13 notices; storage snapshot refresh |
| M3-06 | Customer billing screens (workshop app) | View-only plan & usage + invoices | workshop settings; l10n system | workshop features/settings/billing | §I screens; suspended banner; over-limit error mapping; goldens |
| M3-07 | Platform billing console | Plans admin, subscription actions, invoices, record payment | platform org record (M2-04); matcher M2-01 | platform features/billing | §I screens; role-gated writes; audit on every mutation |
| M3-08 | Gateway seam (no live gateway) | PaymentProvider iface + webhook skeleton | delivery webhook HMAC pattern | billing provider iface; webhook endpoint; V173 tables | Manual provider records payments; webhook stores events; Razorpay/Stripe impl deferred card |

Dependencies: M3-01 before all; M3-02 before M3-04/06; M3-03 before M3-07;
M3-08 last (seam only). Preconditions: M2-01 matcher merged (endpoint safety).

## FIXES APPENDED 2026-12-10 (founder review)

1. **Rule G.4 decided (stray "?" removed):** trial end means **SUSPENDED**
   unless a plan is assigned AND an invoice is issued by PLATFORM_OWNER or
   PLATFORM_BILLING. No silent extension.
2. **Overage decision (supersedes §D note's hedged wording):** online creates
   over the job limit are **hard-blocked** (402 `JOB_LIMIT_EXCEEDED`). Only
   offline-replayed jobs over the limit are accepted, flagged, and invoiced as
   overage at **AED 1/job (proposed)**. §D's "never hard-blocked mid-month"
   phrasing is void.
3. **Founder checklist (pre-launch):** accountant confirms UAE tax-invoice
   requirements (TRN display rules, numbering, retention) before the first
   real invoice; competitor price check before launch (validates D4 tiers).
4. **Trial abuse note:** repeat-signup trial farming is an **M7 self-signup**
   concern (email verification, device/payment signals at signup) — M3 does
   not need anti-abuse beyond trial-once-per-org.
**Explicitly not in M3:** tenant branding (M4), SSO/API keys (M5), gateway go-live (later card in M5).
