# CLAUDE.md — TrueReport repo root

Project map, working commands, and hard rules for every session.
The build plan is `docs/enterprise-plan/` — read its `README.md`, then
`PROGRESS.md` (live tracker: next card, statuses, blockers), then ONLY the
module + logic-spec file for your card. Never rely on chat history
(`docs/enterprise-plan/AGENT-PLAYBOOK.md` §a).

## Project map

TrueReport is a vehicle-inspection platform: platform admins govern
templates/localisation, workshop admins run branches/jobs, technicians
inspect on mobile. Spring Boot modular monolith + Flutter workspace.

| Area | Path | Notes |
|---|---|---|
| Platform admin app | `client/apps/platform_admin_app` | Flutter web, Control Room kit |
| Workshop admin app | `client/apps/workshop_admin_app` | Flutter, Bench kit |
| Technician app | `client/apps/technician_app` | Flutter, Torque kit |
| UI gallery | `client/apps/ui_gallery` | workspace member, not a product app |
| Shared packages | `client/packages/` (`api_client`, `auth`, `core`, `design_system`, `domain`, `l10n`, `offline_sync`, `reference_data`, `video_compress`) | `client/pubspec.yaml` is the workspace root (melos) |
| Backend | `server/` | Spring Boot / Java 25; packages under `com.truereport`: identity, tenancy, jobs, technician, inspections, masterdata, templates, reports, delivery, localization, uimessages, reference, documents, media, governance, audit, shared, dev, seed |
| Flyway migrations | `server/src/main/resources/db/migration/` | sorted listing is truth for numbering |
| Repo gates | `tools/gate_*.js`, `tools/gate_baseline.json` | via root `package.json` (`npm run gate`) |
| QA / CI | `.github/workflows/ci.yml`, `nightly.yml`; `tools/ci/`, `tools/e2e/` | |
| Deploy | `deploy/docker-compose.yml` | own-server Compose |
| Audits / releases | `docs/qa/audit-2026-12/`, `docs/qa/fulltest/`, `docs/releases/2026-12-ui-rebuild.md` | evidence, not plan |

## Commands that actually work

```powershell
# Repo gates (no literals / status switches / code arrays; shrink-only baseline)
npm run gate

# Flutter — per app, from the app dir
cd client/apps/technician_app;  flutter test
cd client/apps/workshop_admin_app; flutter test
cd client/apps/platform_admin_app; flutter test
cd client; flutter analyze --fatal-infos

# Goldens: shots suites only, regenerate deliberately, then review the diff
cd client/apps/<app>; flutter test --update-goldens $(find test -name '*_shots_test.dart')

# Backend: secrets first (see Hard rules), then:
cd server; mvn test            # needs DB_PASSWORD/JWT_SECRET/APP_ENCRYPTION_KEY/DEV_SEED_PASSWORD in env
.\run-backend.ps1              # repo root: loads gitignored server/.env.local, fails loudly, mvn spring-boot:run
```

Local dev stack: backend on `http://127.0.0.1:8080`; web apps on
platform `:8143`, workshop `:8144`, technician `:8145`, e.g.
`flutter run -d web-server --web-port=8145 --web-hostname 127.0.0.1 --dart-define=API_BASE_URL=http://127.0.0.1:8080`.
CI (`.github/workflows/ci.yml`) runs `npm run gate`, `flutter analyze`,
all three Flutter suites with coverage + coverage/contrast gates, golden
reproducibility (`--update-goldens` + `git diff --exit-code`), and
`mvn -B test` against a MySQL 8.4 service with ephemeral per-run secrets.

## Hard rules

1. **Env-only secrets.** No secret values in code, scripts, or commits —
   names in docs only. Local secrets live in gitignored
   `server/.env.local` (template: `server/.env.example`); launchers load
   it and fail loudly if absent. Never print values.
2. **No 2FA work** (founder decision 2026-12-10): no enrol/verify/recovery
   UI, no TOTP enforcement; dormant server code untouched.
3. **Additive API only** under `/api/v1` — old clients must not break.
4. **Flyway: max+1, forward-only.** Check the sorted migration dir, take
   max+1, never edit an applied migration; expand → backfill → enforce.
   As of 2026-12-15 the repo max is `V159__german_language_to_setup.sql`,
   next free is V160; every V159–V182 number in the module specs is a
   proposal to renumber at implementation start (AGENT-PLAYBOOK §c).
5. **Tenant scoping always:** branch data via active (oid, wid), org data
   via oid, platform via PLATFORM_* role. Never trust client-supplied
   org/workshop ids.
6. **Card discipline:** one card per branch `feat/<card-id>-<slug>`,
   commits `<CARD>: <imperative summary>`, obey each module's
   "Explicitly not in Mx" list. Stop and ask on open questions, stale
   evidence, or wrong-sized cards — blocked beats guessed.
7. **Design systems:** follow the per-app kit (platform Control Room,
   workshop Bench, technician Torque) and shared packages; gates enforce
   palette-only colours, no raw literals/status maps in feature code.
8. **400-line cap:** UI files stay ≤400 lines (`hygiene_test.dart`
   allowlist is frozen/shrink-only — split new files instead of growing it).
9. **Golden policy:** goldens are real-font, DPR-1.0, Windows-rendered and
   reproducibility-checked in CI. Regenerate only deliberately
   (`flutter test --update-goldens` on the shots suites), review every
   diff per screen, and never commit failure artifacts (`test/failures/`).

## Pointers

- Build plan & process: `docs/enterprise-plan/` (`README.md` → map,
  `PROGRESS.md` → live status/next card, `00-decisions.md` → append-only
  decisions, `AGENT-PLAYBOOK.md` + `CARD-WORKFLOW.md` → rules).
- Worked evidence: `docs/qa/fulltest/CERTIFICATE.md` (S1–S13),
  `docs/qa/audit-2026-12/EXECUTIVE.md`, `docs/releases/2026-12-ui-rebuild.md`.
