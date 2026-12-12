# Workshop Admin — Engineering Handoff

## Architecture
- **Shell & Routing** (`lib/src/admin_router.dart`, `lib/src/features/home/workshop_admin_home.dart`, `lib/src/ui/ws_shell.dart`):
  - All `/workshop/*` routes sit inside a single `ShellRoute` wrapping `WorkshopAdminShell`.
  - `/signin`, `/unauthorized`, and 404 render outside the shell.
  - Breakpoints (`WsBreakpoints`): Phone `< 600`, Tablet `600..1023`, Desktop `1024..1439`, Wide `>= 1440`.
- **UI Kit** (`lib/src/ui/`):
  - `ws_palette.dart`: all colour tokens and shadows.
  - `ws_tokens.dart`: `WsBreakpoints`, `WsShape`, `WsRow`, `WsType` (`display`, `page`, `section`, `recordTitle`, `cardTitle`, `body`, `bodyStrong`, `meta`, `micro`, `number`, `heroNumber`).
  - `ws_primitives.dart`: `WsSurface`, `WsStat`, `WsSectionHeader`, `WsRowTile`, `WsPill`, `WsButton`, `WsIconButton`, `WsField`, `WsSegmented`, `WsBanner`, `WsSkeleton`, `WsEmpty`, `WsError`, `WsSheet`, `WsTable`.
  - `ws_format.dart`: `wsLtr`, `wsCompactNumber`, `wsPercentage`, `wsBytes`, `wsRelativeTime`, `wsYmmmDate`.
- **Design System Note**: `packages/design_system` was left untouched; `WorkshopAppShell`, `ShellIdentityStrip`, and `WorkshopShellDock` are no longer used by `workshop_admin_app` (kept in `design_system` to avoid cross-app risk).

## Route & Data Source Table

| Route | Screen | Primary Providers |
| --- | --- | --- |
| `/workshop/overview` | `OverviewPage` | `cleanJobCountsProvider`, `cleanJobsProvider`, `workshopDashboardProvider` |
| `/workshop/jobs` | `DispatchQueuePage` | `cleanJobsProvider`, `cleanJobCountsProvider`, `statusesProvider('job')` |
| `/workshop/jobs/new` | `JobSetupPage` | `availableTemplatesProvider`, `staffProvider`, `workshopLanguagesProvider` |
| `/workshop/jobs/:id` | `JobRecordPage` | `cleanJobProvider(id)`, `jobReviewProvider(id)`, `reportProvider(id)`, `publicLinkProvider(id)`, `jobHistoryPageProvider` |
| `/workshop/jobs/:id/edit` | `JobSetupPage` | `cleanJobProvider(id)`, `availableTemplatesProvider`, `staffProvider`, `workshopLanguagesProvider` |
| `/workshop/jobs/:id/review` | `JobReviewPage` | `cleanJobProvider(id)`, `jobReviewProvider(id)`, `statusesProvider('job')`, `statusesProvider('finding_result')` |
| `/workshop/jobs/:id/publish` | `JobPublishPage` | `cleanJobProvider(id)`, `publishChecklistProvider(id)`, `publicLinkProvider(id)`, `jobQrProvider(id)`, `jobDocumentsProvider(id)`, `reportProvider(id)` |
| `/workshop/jobs/:id/report` | `JobReportPage` | `reportProvider(id)`, `reportDeliveriesProvider(id)`, `deliveryChannelsProvider`, `workshopLanguagesProvider` |
| `/workshop/staff` | `StaffTab` | `staffProvider`, `enumsProvider('role')`, `statusesProvider('workshop')` |
| `/workshop/staff/new` | `StaffCreateFormPage` | `staffProvider` |
| `/workshop/staff/:id` | `StaffDossierPage` | `staffProvider`, `authControllerProvider` |
| `/workshop/templates` | `TemplatesTab` | `templatesProvider`, `statusesProvider('template')` |
| `/workshop/templates/new` | `TemplateBuilderPage` | `workshopCategoriesProvider`, `publishedItemsProvider`, `statusesProvider('template')` |
| `/workshop/templates/:id` | `TemplateBuilderPage` | `templateDetailProvider(id)`, `workshopCategoriesProvider`, `publishedItemsProvider`, `statusesProvider('template')` |
| `/workshop/templates/:id/versions/:versionId` | `TemplateVersionPage` | `templateVersionProvider`, `templateDetailProvider`, `reasonsProvider`, `statusesProvider('template')` |
| `/workshop/settings` | `WorkshopSettingsPage` | `authControllerProvider`, `languageSelectionProvider` |
| `/workshop/notifications` | `NotificationsPage` | `notificationsProvider(false)`, `notificationsProvider(true)` |

## How to Add a Screen Without Breaking the Contract
1. Place the route inside `WorkshopAdminShell`'s `ShellRoute` in `lib/src/admin_router.dart` (static segments like `new` before `:id`).
2. Compose exclusively from `lib/src/ui/*` primitives (`WsSurface`, `WsButton`, `WsField`, `WsPill`, etc.) — never add `fontSize:` or `Color(0x...)` in feature code.
3. Add any new UI strings to `WorkshopAdminKeys` and all 4 locale files (`en.json`, `ar.json`, `es.json`, `fr.json`) plus `COPY.md`.
4. Add unit tests + golden shot tests (`390`, `390_rtl`, `390_200`, `768`, `1024`, `1440`, plus loading/empty/error states).
5. Run `flutter analyze`, `flutter test` (including `hygiene_test.dart`, `i18n_keys_test.dart`, `a11y_test.dart`), and all `*_shots_test.dart` suites.

## Run Commands
```bash
cd client/apps/workshop_admin_app
flutter analyze
flutter test
```

## Golden Rendering

These goldens are rendered on Windows at DPR 1.0 with real fonts; CI
renders and compares them on `windows-latest` (Flutter 3.47.9).
macOS/Linux contributors will see pixel diffs that are not regressions —
font rasterization and text layout differ by OS (and `toLocal()` clock
labels are timezone-sensitive, so fixtures must never depend on the
machine timezone). Regenerate goldens via the manual CI workflow
(`Regenerate goldens` job, `workflow_dispatch` in
`.github/workflows/ci.yml`, which uploads changed PNGs as artifacts and
never commits), never locally on another OS, and never accept a diff you
did not inspect.
