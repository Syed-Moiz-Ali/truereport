# tools/e2e — Playwright harness (FULLTEST S7)

## What runs

- `report-consumers` (nightly CI): public report dead ends, pre-auth
  catalogs, liveness/readiness against a booted server.
- `app-shells`: the three Flutter web apps boot without page errors.
- `edges`: the FULLFLOW edges through the Flutter semantics bridge.

## Semantics bridge (E2E only)

Each app's `main` enables the Flutter semantics tree when built with
`--dart-define=E2E_SEMANTICS=true`. The flag is off by default, so
production builds are unaffected. This is what lets Playwright see
`flt-semantics` nodes with `aria-label`s.

## Local commands

```powershell
# serve an app with the bridge (example: technician on 8145)
cd client/apps/technician_app
flutter run -d web-server --web-port=8145 `
  --dart-define=API_BASE_URL=http://127.0.0.1:8080 `
  --dart-define=E2E_SEMANTICS=true

# run the harness (backend and apps already running)
cd tools/e2e
npm install
npx playwright install chromium
npx playwright test                          # every project
npx playwright test --project=report-consumers
```

## Known blocker

Text input into the Flutter canvas fields does not yet work through the
semantics layer (see `tests/edges.spec.ts` for what was tried). The
`edges` tests are marked `test.fixme` with that reason; the API-level edge
proof lives in `docs/qa/demo-2026-12/fullflow/EDGES.md`.
