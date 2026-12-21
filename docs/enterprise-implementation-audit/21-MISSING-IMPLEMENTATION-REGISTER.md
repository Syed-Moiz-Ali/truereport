# 21 - Missing Implementation Register

Requirements that are not implemented, only partially implemented, or
deliberately deferred. Each row says whether it is a defect, a deferral by
approved decision, or an external dependency - so deferred work is never
counted as verified and never reported as a failure either.

| # | Missing / incomplete item | Source | Classification | Owner / gate |
|---|---|---|---|---|
| 1 | Server-side refusal of technician org/branch switching + blocked assignment screen | founder decision 2026-12-16 | **NOT_IMPLEMENTED** (defect DEC-02) | Dev - pilot |
| 2 | Backend-generated identifiers for categories/items/option sets/values (forms still ask) | founder decision 2026-12-16 | **NOT_IMPLEMENTED** (defect DEC-01) | Dev - pilot |
| 3 | Offline device-protection assessment + rooted-device test (SQLCipher vs file protection vs signed residual risk) | reconciliation-audit §6 | **NOT_IMPLEMENTED** (pilot gate OFF-01) | Dev + founder sign-off - pilot |
| 4 | Configurable measurement point labels (schema + editor + snapshot serving) | C update / C3-02 / T-07 | PARTIAL (MPI-01) | Dev - post-pilot |
| 5 | Server-side explicit Start endpoint | T-08 design | NOT_IMPLEMENTED (client gate only, TCH-02) | Dev - post-pilot |
| 6 | Score-mismatch rejection + override reason | T-03 design | PARTIAL (TCH-01) | Dev - post-pilot |
| 7 | Report regeneration in another language | R3-01 | NOT_IMPLEMENTED (blocked action) | Dev - post-pilot |
| 8 | Technician client push token lifecycle | M5-07 | PARTIAL (server done) | Dev - launch tier |
| 9 | Payment gateway go-live | M5-08 | DEFERRED_BY_APPROVED_DECISION (manual invoicing #3; vendor Q79) | Founder vendor pick |
| 10 | Legacy table drops (`audit_events`, `platform_admin` bool, legacy job tables, document-type table) | M6-10 / R4-01 | DEFERRED_BY_APPROVED_DECISION (14-day evidence window) | Ops after evidence |
| 11 | Git history purge of old secrets | M0-02 | DEFERRED_BY_APPROVED_DECISION (before public/external share) | Founder/ops |
| 12 | Externalised rate-limit store (Redis) | M6-06 | DEFERRED_BY_APPROVED_DECISION (trigger: second instance) | Ops |
| 13 | `MasterContentService` responsibility split | C §19 | NOT_IMPLEMENTED (ARCH-01) | Dev - post-pilot |
| 14 | Legacy `nameAr/labelAr` translation fold-in removal | C §21 | PARTIAL (C-DELTA-1) | Dev - post-pilot |
| 15 | Server-side subdomain filter | M4-04 | PARTIAL (BRND-01; client-only today) | Dev - with deployment |
| 16 | `pdfReady` renderability guard | R initiative | PARTIAL (REP-01; fix unmerged) | Dev - post-pilot |
| 17 | Workshop-admin timezone display | M0-05 §I | PARTIAL (M0-TZ) | Dev - post-pilot |
| 18 | `source` on technician create response | JC-02 §2.2 | PARTIAL (JC-02-SRC, additive) | Dev - post-pilot |
| 19 | Rejected-evidence reason persistence; vehicle cover offline badge | T-09 | PARTIAL (TCH-03) | Dev - post-pilot |
| 20 | Staging host, wildcard DNS/TLS, 14-day backup history, timed restore drill, fault-injected alerts, 7-day uptime, Playwright staging journeys, load/pen-test | M6/M7/L6/GO-LIVE | BLOCKED_BY_EXTERNAL_DEPENDENCY | Founder/ops - pilot |
| 21 | Legal review/publication, support mailbox, apex domain, SMS/WhatsApp sender approvals, APNs/FCM credentials, gateway vendor, pricing sign-off | M7/M5/M3 founder checklist | BLOCKED_BY_EXTERNAL_DEPENDENCY or REQUIRES_FOUNDER_DECISION | Founder |
| 22 | Founder sign-off of Q137-Q142 defaults (transfer, template governance/stages/edit rights) | open-questions | REQUIRES_FOUNDER_DECISION | Founder |
| 23 | Pilot gate signature | M7-08 / GO-LIVE-GATE | NOT_IMPLEMENTED (gate open by design) | Founder |

## What this register deliberately does NOT contain

- Anything the plan explicitly marked superseded (M0-10, M1-09, 2FA work).
- External vendor sandboxes as "missing code" (the provider interfaces and tests exist).
- Test-infrastructure failures (see `20-CONSOLIDATED-DEFECT-REGISTER.md` TI-01).
