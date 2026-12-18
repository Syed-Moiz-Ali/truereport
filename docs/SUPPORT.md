# SUPPORT PLAYBOOK - TrueReport

Status: DRAFT, last updated 2026-12-18 (M7-07). Owner: founder.
Public face: `marketing/support.html`. In-app surface: workshop app
Settings -> Help & support.

**Q98 is open:** the real support mailbox and the published response
target are founder decisions. Until they land, every address here uses
the `your-domain.com` placeholder and the 1-business-day target is a
proposal. SLAs marked **TBD founder** are not commitments.

## 1. Channels

| Channel | Address (placeholder until Q98) | Use for |
|---|---|---|
| Support | `support@your-domain.com` | Every product, billing or account question |
| Security | `security@your-domain.com` | Vulnerability reports - see §8 |
| Sales | `sales@your-domain.com` | Plans, branches, rollouts |
| Help centre | `marketing/help.html` | Self-service before a ticket |

The mailbox is the record. Chat or a phone call is a courtesy on top,
never the only trace of a decision. Business hours are Sunday-Thursday,
UAE time; out-of-hours mail waits for the next business day except for
P1 (below).

## 2. Triage levels

Classify on first read, then re-classify when facts change. When in
doubt, go one level higher.

| Level | Meaning | Examples |
|---|---|---|
| **P1 - Critical** | The service is unusable or data is at risk | Whole platform or a tenant down; data loss or corruption; suspected breach; reports cannot be delivered at all |
| **P2 - High** | A workshop is blocked from doing paid work | No technician can complete a job; every report fails to publish; invoice/payment blocking the account |
| **P3 - Normal** | Degraded, with a workaround | One job stuck; wrong number on a page; a single user cannot sign in; sync conflicts |
| **P4 - Low** | Question or request | How-to, feature request, documentation gap |

## 3. Response and resolution targets

Published target: first response within **one business day** (aspiration,
not a contractual service level - M7 §G.7).

| Level | First response | Update cadence | Resolution target |
|---|---|---|---|
| P1 | **TBD founder** - aim within hours during business hours, best effort out of hours | Every 4h until resolved | Work continuously until a workaround exists |
| P2 | **TBD founder** - same business day | Daily | 2 business days (**proposal**) |
| P3 | 1 business day (the published target) | Every 2 business days | 5 business days (**proposal**) |
| P4 | 1 business day | On change | Best effort; may go to the roadmap |

The founder confirms the final numbers (Q98). Never promise a customer a
number that is not published on `marketing/support.html` or in this
table after confirmation.

## 4. Triage procedure

1. **Acknowledge** with the §5 template and the level you assigned.
2. **Identify the tenant**: workshop and organisation names from the
   sender's own words - never from a guess. Ask for the account owner's
   address if the sender is not recognisable.
3. **Reproduce or find evidence**: ask for the job/invoice reference,
   the exact time, a screenshot, and the request id shown on an error
   screen (`traceId`). Check the status/known-issue list first.
4. **Check the platform side** before blaming the app: is the org
   suspended, is `SIGNUP_ENABLED` off, is an incident already open?
5. **Answer or escalate** (§6). Every reply goes in the thread; a
   decision made elsewhere is pasted back into it.
6. **Close** only when the customer confirms or the fix is shipped and
   verified; a closed thread can be reopened by the customer.

Never ask for passwords, access tokens, one-time links or full card
numbers. If a customer sends a secret by mistake, tell them to rotate it
and do not copy it into the ticket notes.

## 5. Reply templates

Keep them short, name the next step and the next time you will speak.

**Acknowledgement (P1/P2)**

> Hi {name},
> Thank you - I have this as a {P1/P2} for {workshop}. I am looking into
> it now and will update you by {time, UAE time} even if the only update
> is what I have ruled out.
> If you can, reply with the job reference, a screenshot of the error and
> the request id it shows. Please do not send your password.

**Need more information**

> Hi {name},
> To find this quickly I need {item}: the job reference, the exact time
> it happened, what you expected and what happened instead (a screenshot
> of the error with its request id is ideal).
> Once I have that I can reproduce it on our side.

**Resolved**

> Hi {name},
> This is fixed: {one sentence on the cause, no internal detail}.
> Please try {the same action} and tell me if anything still looks wrong.
> If it is not fully right, reply here and I will reopen it.

**Known issue / workaround**

> Hi {name},
> This is a known issue: {one sentence}. A fix is {in progress /
> scheduled for release}. Meanwhile you can {workaround}.
> I will write again when the fix is live.

**Not a product bug / roadmap**

> Hi {name},
> What you describe is {how it works by design / not built yet}. I have
> recorded it as a request. {Alternative today}.
> I cannot promise when it ships, but I can tell you if it changes.

**Security holding reply**

> Hi {name},
> Thank you for reporting this privately. I have passed it to the
> engineering lead and we will confirm receipt with our assessment by
> {date}. Please keep the details off public channels until we agree on
> disclosure.

**Data request**

> Hi {name},
> To act on this I need to confirm you are the organisation owner: please
> reply from the owner address on the account and name the organisation.
> Export and deletion are owner actions in the app; I can walk you
> through them. Deleting an organisation is reviewed and confirmed on
> our side before anything is anonymised.

## 6. When to escalate to engineering

Escalate immediately (P1 path) when any of these is true:

- The service is down, returning 5xx at scale, or a tenant is fully
  blocked with no workaround.
- Data is lost, duplicated, corrupted or leaking between organisations.
- A security report arrives (route to §8, not normal triage).
- A payment or billing mismatch cannot be explained from the console.
- A report was delivered with the wrong content or the wrong customer.

Escalate asynchronously (P2) when a reproducible bug has a server error
code, a `traceId`, or a wrong number that the console does not explain.

Package for engineering: level, organisation id (never the name alone),
job/invoice id, request id, exact time with timezone, reproduction steps,
expected vs actual, screenshot. **Do not forward the customer's raw
email or PII** - quote the relevant sentence instead.

Path: support -> support lead (or founder while the team is small) ->
engineering on call for P1 -> founder for anything touching money,
legal, security or data loss.

## 7. Data requests (export / delete)

The product already ships the data-rights flows from M6-09; support
explains and verifies, never performs them with its own credentials.

| Request | What happens |
|---|---|
| Export | The **ORG_OWNER** starts it in the app: `POST /api/v1/org/data-export` queues a job; `GET /api/v1/org/data-exports/{id}` issues a single-use 15-minute download link; bundles expire after 7 days. The zip contains org profile, branches, users (roles only - never credentials), decrypted job customer/vehicle data, report snapshots, evidence manifest + files and invoices. |
| Delete | The **ORG_OWNER** files `POST /api/v1/org/data-delete-request` -> PENDING_REVIEW. A **PLATFORM_OWNER** confirms with the typed organisation slug (`POST /api/v1/platform/organisations/{oid}/data-delete-requests/{id}/confirm`). The organisation is soft-deleted and PII anonymised; memberships are disabled and refresh tokens revoked. There is no synchronous hard delete. |
| Legal hold | A held organisation refuses deletion (409). Explain the hold; do not work around it. |

Rules: confirm the requester is the owner (reply from the owner
address, name the organisation); never run the flow for them; never send
an export link to a different address; explain that the audit trail,
report snapshots and backups (14 daily + 4 weekly rotation) age out on
their own schedule - see `marketing/privacy.html` and
`marketing/dpa.html`. Retention classes and per-org retention settings
are documented in the M6-09 registry (`docs/enterprise-plan/M6-scale-ops.md`).

## 8. Security disclosure

1. **Intake** at `security@your-domain.com` (placeholder until Q98). If
   it arrives in the support inbox, move it by forwarding to security
   with the original sender in copy - do not discuss details in the
   normal thread.
2. **Acknowledge** receipt and ask for: affected URL/feature, steps,
   impact, and non-destructive proof. Never ask the reporter to access
   another tenant's data.
3. **Triage** with the engineering lead: confirm, rate severity
   (critical/high/medium/low), and open a private engineering track.
   Notification and breach questions travel with the founder and legal
   (the PDPL 72-hour runbook is Q94 - not published yet).
4. **Fix and disclose** coordinated with the reporter: agree a
   disclosure date (default 90 days after the fix ships). Credit the
   reporter if they want it.
5. **Never** promise immunity or legal safe harbour in writing beyond the
   published page; the public support page states our intent, and formal
   language waits for legal review (Q94).

Do not publish details of an unresolved report, and do not forward it to
third parties beyond engineering and legal.

## 9. Measuring the process

Track monthly: time to first response (median and worst), time to
resolve by level, reopened rate, volume by level, and every customer who
escalated. Review with the founder and adjust §3 - the published page and
this file change together. Q98 closes when the founder confirms the
mailbox and the response target; then update `marketing/support.html`,
`marketing/README.md` and the `SUPPORT_EMAIL` default in the workshop app.
