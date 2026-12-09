# Workshop Admin v1 — Final QA Report

## Cross-Screen Consistency Matrix

| Screen | States (`loading`/`empty`/`error`) | RTL | 200% Scale | One Primary | 24r Cards / `Ws` Kit | No Raw Data / Dates |
| --- | --- | --- | --- | --- | --- | --- |
| Sign In | Pass | Pass | Pass | Pass | Pass | Pass |
| Shell (rail/dock) | Pass | Pass | Pass | Pass | Pass | Pass |
| Overview | Pass | Pass | Pass | Pass | Pass | Pass |
| Jobs Queue | Pass | Pass | Pass | Pass | Pass | Pass |
| Job Record | Pass | Pass | Pass | Pass | Pass | Pass |
| Review & Decide | Pass | Pass | Pass | Pass | Pass | Pass |
| Publish & Link | Pass | Pass | Pass | Pass | Pass | Pass |
| Report Workspace | Pass | Pass | Pass | Pass | Pass | Pass |
| Job Setup (Create/Edit) | Pass | Pass | Pass | Pass | Pass | Pass |
| Staff (Roster/Dossier/Create) | Pass | Pass | Pass | Pass | Pass | Pass |
| Templates Index | Pass | Pass | Pass | Pass | Pass | Pass |
| Template Builder | Pass | Pass | Pass | Pass | Pass | Pass |
| Template Version View | Pass | Pass | Pass | Pass | Pass | Pass |
| Settings | Pass | Pass | Pass | Pass | Pass | Pass |
| Notifications | Pass | Pass | Pass | Pass | Pass | Pass |
| 404 | Pass | Pass | Pass | Pass | Pass | Pass |

## Automated Audits (W11)
- **`test/hygiene_test.dart`**: Enforces across all of `lib/`:
  - Zero `Color(0x...)` outside `ws_palette.dart`.
  - Zero raw `fontSize:` outside `lib/src/ui/`.
  - Zero hardcoded `Text('...')` literals outside brand/version-tag allowlist.
  - `toIso8601String()` restricted to wire/API serialization files.
- **`test/i18n_keys_test.dart`**: Verifies identical key sets across `en.json`, `ar.json`, `es.json`, and `fr.json`, and confirms every `WorkshopAdminKeys.*` used in `lib/` exists in all four locales.
- **`test/a11y_test.dart`**: Verifies keyboard focus traversal in `WorkshopAdminShell`, sheet focus trapping/dismissal in Settings, >= 44 px icon button targets, and 200% text scaling on Settings and Notifications.

## Dead Code Removed (W11)
- UI files deleted (zero repo-wide references):
  - `lib/src/features/jobs/dispatch/dispatch_chrome.dart`
  - `lib/src/features/jobs/shared/job_action_buttons.dart`
  - `lib/src/features/jobs/job_presentation.dart`
  - `lib/src/shared/list_chrome.dart`
  - `lib/src/features/jobs/dispatch/dispatch_pills.dart`
  - `lib/src/features/templates/template_pills.dart`
- Unused legacy platform providers & API methods removed from `admin_providers.dart` and `admin_api.dart`:
  - `hierarchyProvider` / `hierarchy`
  - `workshopDetailProvider` / `workshopDetail`
  - `auditProvider` / `auditEvents`
  - `categoriesProvider` / `categories`
  - `itemsProvider` / `items`
  - `itemDetailProvider` / `itemDetail`
  - `equipmentProvider` / `equipment`
  - `guideImagesProvider` / `guideImages`
  - `dropdowns`
- `packages/design_system` left untouched (`WorkshopAppShell`, `ShellIdentityStrip`, and `WorkshopShellDock` remain in the shared package as unused by `workshop_admin_app` to avoid cross-app risk).

## Known Gaps
1. **Notifications have no pagination or bulk-read API** — flat list, client-side unread count from `notificationsProvider(false)`.
2. **ES/FR option-set translations are a content task** — report lines fall back to English when ES/FR reference labels are absent.
3. **VIN/plate/odometer/year are required by the client** though the API treats them optional (pending product decision).
4. **Native Arabic copy review pending** for newly added W1–W11 keys.
5. **Live TTFB not measured** (backend offline during the rebuild).
6. **Dark mode intentionally absent** ("The Bench" is light-only in v1).
