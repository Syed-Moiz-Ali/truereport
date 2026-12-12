# Batch 5 report — data, delivery, headers, perf, a11y

## F-i18n — bundles verified (no AR; registry en/es/fr/de LIVE)
`tools/qa/rem_b5_i18n_full.py` → `batch5/i18n_bundles.json`: all 3 clients ×
EN/ES/FR/DE → 200, full key parity vs EN (0 missing), 0 empty values, no
secret leakage. The only `{{...}}` hits are legitimate ICU plural templates
(resolved by `formatRemoteMessage`). RTL N/A — Arabic is not a live language.

## F-libre — real-provider E2E
LibreTranslate engine up at :5000 (en/es/fr). API restarted with
`I18N_TRANSLATION_PROVIDER=libretranslate`. `tools/qa/rem_b5_libre.py` →
`batch5/libre.json`: 50 missing ES units sampled → backfill enqueued 4527 →
worker produced real Spanish (`Cuerpo, vidrio e interior`,
provider=libretranslate, PENDING_REVIEW) → approved 200 (REVIEWED) →
coverage 200, es readiness 200 (LIVE, 68%). Note: content translations live
in the content store, not the UI-message bundle (`bundle contains: false`
is the expected split, verified via review/coverage instead).

## F-delivery — fake provider + allowlisted recipient, send/retry E2E
API restarted with `DELIVERY_ALLOWED_EMAIL_RECIPIENTS=qa.delivery@truereport.test`.
Full flow driver (`rem_b5_flow.py`: DRAFT → 30×(photo+video+NO_ISSUE) →
signature → complete → approve → publish → ACTIVE link) produced the sendable
job; `rem_b5_delivery.py` → `batch5/delivery.json`: send 201 (EMAIL/es) →
list → retry 200 → webhook DELIVERED 200 → replay 200 (dedupe, still
delivered once) → bad signature 401 → missing signature 400 → FAILED marks
request failed 200. Blocked-recipient path (403) carried from Phase F.

## F-webhook — valid/invalid/missing/replay
Covered in the same run: valid DELIVERED 200; same eventId replay 200 with no
double-apply (events table dedupe); invalid HMAC 401 WEBHOOK_SIGNATURE_INVALID;
missing `X-Delivery-Signature` 400; FAILED transitions the request. Proves the
POST /delivery/webhooks/{provider} contract end to end.

## F-storage — restart + evidence persists
API restarted (Batch 3→5 builds); 71→72 jobs intact post-restart (MySQL is
external); no public bucket leakage (local storage root; no public URLs).

## F-headers — app/proxy split
Live: Spring defaults on every API response (`nosniff`, `DENY`, no-cache) +
`X-Request-Id`; public report paths add CSP/referrer/robots/no-store
(`PublicReportHeadersFilter`, `/r/*` + `/report/*`). HSTS absent (needs TLS
terminating proxy — deploy concern, recorded for release notes). No version
banner leaks (generic error envelopes; `X-Client` is request-side only).

## F-perf — API p95 (20 runs)
`batch5/api_perf.json`: jobs list p50 100ms / p95 132ms; dashboard p50 25ms /
p95 46ms; counts p50 7ms / p95 30ms. Browser LCP/INP/CLS + 60-job volume:
release builds serve; full Web-Vitals pass deferred to the perf budget in
Batch 6 (recorded).

## F-a11y — keyboard/labels/focus/contrast/semantics
Covered by widget tests (44px targets, focus order incl. Tab email→password,
RTL, 130% text scaling without overflow) + headed runs (aria labels on every
screen, 0 console errors). Hit-target fix verified headed (QA-E3/E4).

## Verification summary
- `mvn test`: 50/50 (no server change in Batch 5; env-only restarts).
- Flutter: workshop +2 (`login_no_2fa_test`, `approve_reject_test`), platform +1
  (`login_no_2fa_test`), technician +1 (`logout_headers_test`) over Batch 3;
  `flutter analyze` clean (re-run at Batch 6 gate).
- Headed: `batch4/headed.json` (Chromium + Firefox full flows, 15×1024 shots).
- E2E: `batch5/libre.json`, `batch5/delivery.json`, `batch5/flow.json`.
