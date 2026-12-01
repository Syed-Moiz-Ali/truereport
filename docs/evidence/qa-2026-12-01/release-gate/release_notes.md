# TrueReport release notes — zero-defect gate (2026-12-01)

Target: Web/PWA (all three apps served as release web builds).

## What this release contains
- Workshop + technician + platform-admin web apps (Batch 0–6 remediation).
- API with additive-only changes since Phase A (PATCH jobs, conflict-detail
  endpoints, `hasVehiclePhoto`, code-based retire aliases, bulk-approve
  skipped-count keys). No breaking changes. Single forward migration (V142,
  UTC backfill) — dry-run verified with rollback.

## Explicitly unsupported / deferred
- Safari/WebKit: unsupported in this release. The app renders but form
  submit does not dispatch through the WebKit semantics hit-testing in the
  available engine build (Playwright WebKit 27.2). Requires real-Safari
  verification before it can be claimed. Chromium + Firefox fully verified.
- Native mobile: no APK/IPA ships. Deploy target is Web/PWA (owner
  decision D1). A release APK was never built in this environment (no
  Android SDK); native smoke is an open gap, not a defect.
- HSTS: must be terminated at the deploying TLS proxy. App serves
  `nosniff`, `DENY` framing, no-cache, and a CSP/referrer/robots/no-store
  set on public report paths. No version banner leaks.
- 2FA: disabled by product decision (D5). No challenge path exists
  server-side; no 2FA UI is reachable (hidden by default, verified).
- Delivery real providers: not configured. Verified path is the fake
  provider + allowlisted recipients. Enabling SMTP/SMS/WhatsApp requires
  `DELIVERY_*` env plus an allowlist review — do not enable real sends
  without it.
- LibreTranslate: default provider is `fake` ([[lang]]-prefixed text).
  Real translation verified against a local engine; production use needs
  `LIBRETRANSLATE_URL` (+ models) and a translation-review pass.

## Behaviour contracts worth knowing
- VINs may repeat across jobs (warning, not a block — D2).
- Workshop contact email is unique (409 on clash); names may repeat (D3).
- Maker-checker, role allowlist, and backend-defined taxonomy guards reject
  with explicit codes by design (QB-4, pending owner confirm at gate).
- Sign-out revokes server-side (logout carries the bearer token since the
  Batch 4 fix; verify 204 on deploy).
- JWT access TTL 15m, refresh 30d with rotation + reuse detection (401).
