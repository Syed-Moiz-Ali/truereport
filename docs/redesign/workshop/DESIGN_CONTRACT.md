# Workshop Admin — Design Contract ("The Bench", W1.6)

## 1. Palette (`lib/src/ui/ws_palette.dart` & `ws_theme.dart`)
- **Surfaces**: `page #FFFFFF` (app-wide page & top strip background), `canvas #F4F5F3` (neutral secondary/pill/hover fill), `rail #FBFCFB`, `card #FFFFFF`, `sunken #F6F7F5`, `track #ECEFEC`, `border #E9ECE9`.
- **Ink**: `ink #171A18`, `muted #6C716D` (>= 4.5:1 contrast against `card`).
- **Accent & Semantic**: `accent #006C49`, `accentHover #00583C`, `accentSoft #E3F1EA`, `onAccent #FFFFFF`, `warning #B45309 / #FDF1E3`, `danger #B42318 / #FDECEA`, `success #15803D / #E9F5EE`.
- **Elevation**: `lift1` (`0 1 2` + `0 8 20` at `8%`), `lift2` (`0 16 40` at `10%`), `liftPressed` (none).
- **Hero Gradient**: 135-degree `LinearGradient(accent -> accentHover)`.

## 2. Breakpoints, Geometry & Type (`lib/src/ui/ws_tokens.dart`)
- **Breakpoints** (`WsBreakpoints`): Phone `< 600`, Tablet `600 .. 1023`, Desktop `1024 .. 1439`, Wide `>= 1440`.
- **Content Column**: `wsMaxContent = 1280` centered.
- **Horizontal Gutters** (`wsGutter(width)`): `16 px` (`< 600`), `28 px` (`< 1024`), `40 px` (`>= 1024`).
- **Row Heights** (`WsRow`): `56 px` desktop, `76 px` phone.
- **Radii** (`WsShape`): card `24`, large `28`, control `16`, field `16`, pill `999`, sheet `28`.
- **Type** (`WsType`): display `34/40`, page `32/38` (`34/40` desktop), section `20/26`, cardTitle `16/22`, body `16/24`, meta `13/18`, number `16` tabular, heroNumber `40` tabular (`32` on phone).

## 3. App-Side Primitives (`lib/src/ui/ws_primitives.dart`)
- `WsSurface` (`card`, `hero`, `sunken`), `WsStat` (`32` phone / `40` desktop, `meta` `maxLines: 2`), `WsSectionHeader`, `WsRowTile` (16 px hover, optional 40 px tinted icon tile, 56 px inset divider), `WsPill` (filled tonal, 32 px height, 999 radius, no border, 6 px dot, optional icon), `WsButton` (pill, 52 phone / 48 desktop, 0.99 press scale), `WsIconButton` (44 px round), `WsField`, `WsSegmented` (`#ECEFEC` track, 40 px height, white thumb + `lift1`, 160 ms), `WsBanner`, `WsSkeleton` (12 px bars), `WsEmpty`, `WsError`, `WsSheet`, `WsTable`.

## 4. Shell Rules (`lib/src/ui/ws_shell.dart`)
- **`>= 1024`**: Left identity rail (`264 px` at `1024–1439`, `288 px` at `>= 1440`, `WsPalette.rail` + `1 px` right border) with 48 px brand block, 52 px nav rows (selected = white card + `lift1` + accent icon), card account block with sign-out; `WsPalette.page` 64 px top strip with `1 px` bottom border, language pill, bell, and account menu.
- **`< 1024`**: 56 px `WsPalette.page` identity strip (`1 px` bottom border) + 68 px frosted floating dock (`white @ 0.96`, `WsPalette.border`, `BackdropFilter` blur `18`, `lift2`, 16 px margins).
- **Routes & URL Contract**:
  - `ShellRoute` wraps all `/workshop/*` routes (`/workshop/overview`, `/workshop/jobs`, `/workshop/jobs/:id`, `/workshop/staff`, `/workshop/templates`, `/workshop/settings`, `/workshop/notifications`) inside `WorkshopAdminShell`. `/signin`, `/unauthorized`, and 404 stay outside the shell.
  - `WorkshopSection.fromLocation(path)` highlights the matching tab (including `Jobs` on `/workshop/jobs/:id`) and highlights nothing (`selectedIndex == null`) on `/workshop/notifications`.
  - `/workshop/jobs?status={CODE}&q={text}&page={0..N}`: URL query params seed `DispatchQueuePage` (`initialStatus`, `initialQuery`, `initialPage`, `didUpdateWidget`); user filter/search/page edits replace the URL via `context.replace`.
  - `/workshop/jobs/:id`: nested child `GoRoute` rendering `JobRecordPage` inside `WorkshopAdminShell` (no `Scaffold` of its own); queue rows navigate via `context.go('/workshop/jobs/${job.id}')`, `backToJobs` pops or falls back to `/workshop/jobs`, and Back from a pushed record restores the filtered queue.

## 5. Queue Row Anatomy (`lib/src/features/jobs/dispatch/dispatch_queue.dart`)
- **Grouped Surface**: single `WsSurface` (`24 px` radius, `lift1`) containing `WsRowTile` rows (`76 px` phone / `56 px` desktop, `56 px` inset divider); no grid/list toggle, no per-row cards, no per-row action menus.
- **Leading**: `40 px` tinted vehicle icon tile (`WsShape.control` `16`) tinted by status soft colour from `statusesProvider('job')`.
- **Title & Meta**: untruncated LTR `reference` + ` · ` + `vehicle` (`1` line desktop, `2` lines phone, `16/600`); meta `customer · technician · updatedAgo` (`13 px`, `1` line).
- **Trailing / Phone Meta**: `WsPill` + chevron at `>= 600`; status `WsPill` below meta at `< 600`.
- **Pager**: `"{start}–{end} of {total}"` + prev/next `WsIconButton`s when `totalPages > 1`.

## 6. Record Anatomy, Lifecycle & Action Rules (`lib/src/features/jobs/record/job_record_page.dart`)
- **Layout**: `12`-column split (`main 8` / `side 4` at `>= 1024`), stacked on `< 1024` (identity, lifecycle rail, assignments, report & link summary, review summary, findings, submissions, timeline).
- **Action Rule**: header primary and `WsSheet` overflow are derived strictly from served actions (`effectiveDetailActions(job)` + `review.allowedActions`) and executed through `JobsQueueActions`.
- **Lifecycle Rule**: steps come from `statusesProvider('job')` in server order (`REJECTED` / `CANCELLED` render as a `WsBanner` above content, never as a step). Score, grade, and safety cap come from `jobReviewProvider`; null `scorePreview` renders `"Not scored yet"`.

## 7. Review & Decide Rules (`lib/src/features/jobs/review/job_review_page.dart`)
- **Route**: `/workshop/jobs/:id/review` nested under `/workshop/jobs/:id` inside `WorkshopAdminShell`; Back pops or navigates to `/workshop/jobs/:id`.
- **Decision Rule (Served Outcomes & Guards)**:
  - Outcomes (`APPROVE`, `REJECT`) render strictly from `review.allowedActions` (fallback `effectiveReviewActions`). When neither is served or `status != PENDING_REVIEW`, the screen is read-only (`WsBanner` + Back action).
  - Every mutation (`approveJob`, `rejectJob`, `updateJobConsent`) carries `job.version`. Missing `job.version` disables decisions and shows `jobsNoVersion` with a Refresh action.
  - Missing consent (`!job.consentGranted`) shows a warning `WsBanner` with `Record consent`, without blocking decisions client-side.
  - `APPROVE` opens a confirmation `WsSheet` with an optional note; `REJECT` requires a reason (inline error + focus when empty) and includes optional per-finding comments (`_itemComments`) in reject mode.
  - `409` / version conflicts render `jobErrorCopy` (`jobsConflictReload`) with an explicit Reload action and no retry loop; busy state disables both actions with a single `WsButtonVariant.primary` on screen.

## 8. Publish Path Rules (`lib/src/features/jobs/publish/job_publish_page.dart`)
- **Route**: `/workshop/jobs/:id/publish` nested under `/workshop/jobs/:id` inside `WorkshopAdminShell`, replacing the three legacy screens (`PublishChecklistPage`, `PublicLinkPage`, `DocumentsPage`). Back pops or navigates to `/workshop/jobs/:id`.
- **Header & Primary**: `APPROVED` + server `checklist.ready` (and consent when required) enables the single primary `"Publish"` (`publishJob`); `PUBLISHED` with `publicUrl` renders `"Copy link"` as the single primary; otherwise no primary is enabled and the blocking reason renders in a `WsBanner`.
- **Readiness & Link Rule**: Readiness (`ready`, `items[]`, `messageEn/messageAr`, `consentGranted`) is strictly server-owned. Active links render selectable LTR URL + Copy, `jobQrProvider` bytes in a white quiet-zone container (`160` phone / `200` desktop, tap opens `WsSheet`), PDF download switch (`setPdfDownload`), `Rotate` (confirm sheet -> `rotateJobToken`), `Unpublish` (reason sheet -> `unpublishJob`), and `Revoke` (reason-required sheet -> `revokeJob`).
- **Documents & Report**: `jobDocumentsProvider` renders localized rows with `wsBytes`, relative `generatedAt`, indeterminate bar for `GENERATING`, error + `Retry` (`retryJobDocument`) for `FAILED`, and `Copy link` for `downloadUrl`. `reportProvider` summary links to `JobReportPage`.

## 9. Report Workspace Rules (`lib/src/features/reports/job_report_page.dart`, `report_preview.dart`)
- **Route & Order**: `/workshop/jobs/:id/report` nested under `/workshop/jobs/:id` inside `WorkshopAdminShell`. Supports `?from=publish` so Back returns to `/workshop/jobs/:id/publish` instead of popping only to `/workshop/jobs/:id`. Phone order is header -> preview -> status -> PDF -> language -> deliveries.
- **One-Primary Rule**: `"Download PDF"` (`reportPdf` -> `saveReportPdf`) when `READY`, or `"Retry generation"` (`retryReport`) when `FAILED`, renders once per viewport (header at `>=1024`, sticky bar at `<1024`). Neither the PDF card nor the preview opens a duplicate Download/Preview dialog; the PDF is the customer document.
- **Preview Anatomy (`ReportPreviewCard`)**: Composed solely from `Ws` primitives reading `ReportData.summarize(report)`: Header (`reportNumber` LTR non-ellipsised, version, native language pill, `finalizedAt` relative + tooltip, generation status pill), Hero (`score / 100` at 40 tabular, grade pill, `coverage %` + `completed / applicable`, safety-cap danger banner when applied), Facts (2-col grid `>=600`, stacked `<600`), Key findings (first 5 + `"Show all {count}"`, tap opens `ReviewFindingDetails` sheet only when evidence exists), Category summary (snapshot `passed`/`attention`/`defect` counts, zero derived numbers), and Footer (short LTR hash, `finalizedAt`, `"The PDF is the customer document; this is a summary."`). Null `content` renders `WsEmpty("Report content unavailable")` with `"Download PDF"` when `pdfReady`.
- **Delivery Rule**: `deliveryChannelsProvider` filters available channels (`enabled && configured`); if none are available, `"Send report"` is disabled with an inline note. `"Send report"` opens a `WsSheet` with channel selector, language selector (`reportLanguageOptions` from `workshopLanguagesProvider`), and optional recipient/note inputs (`sendDelivery`). `reportDeliveriesProvider` lists deliveries with localized `delivery.status`, attempt count, timestamps, and inline `"Retry"` (`retryDelivery`) on failed rows.

## 10. Job Setup Rules (`lib/src/features/jobs/setup/job_setup_page.dart`)
- **Route Order**: `/workshop/jobs/new` is declared before `/workshop/jobs/:id` inside `WorkshopAdminShell` so `'new'` is never matched as `:id`. `/workshop/jobs/:id/edit` is nested under `:id`. Back pops or returns to `/workshop/jobs` (create) or `/workshop/jobs/:id` (edit).
- **Sticky Primary Rule**: The header carries Back, title (`New job` / `Edit job`), and on edit `reference` + status pill — never a primary button. Desktop (`>=1024`) places the primary (`Create job` / `Save changes`) in the 4/12 live summary card; phone (`<1024`) collapses the summary card and pins the primary in a sticky bar above the dock.
- **Create vs Edit Composition**: Both modes share one `Ws` composition backed by `WizardFormState` validation and request building. Create exposes Customer, Vehicle, Inspection (`availableTemplatesProvider`, searchable `WsSheet` on phone), Assignment & schedule (`staffProvider`, UTC schedule `WsSheet`, duration, language, consent toggle), and Review. Edit exposes only `UpdateCleanJob` fields (Customer, Vehicle, preferred language) with `job.version` and keeps template, technician, and schedule read-only with `Assign` / `Reschedule` sheet actions.

## 11. Staff Rules (`lib/src/features/staff/staff_tab.dart`, `staff_dossier_page.dart`, `staff_create_form_page.dart`)
- **Routes & URL State**: `/workshop/staff`, `/workshop/staff/new`, and `/workshop/staff/:id` render inside `WorkshopAdminShell` (`'new'` before `':id'`). Roster `?q=` and `?role=` seed `StaffTab` and sync via `context.replace` and `didUpdateWidget`. Back returns to `/workshop/staff`.
- **Roster Row Anatomy**: One `WsSurface` list with 40 px initials tile (`StaffAvatarTile`), `cardTitle` name, LTR `emailMasked`, `enumsProvider('role')` label, and `statusesProvider('workshop')` `WsPill` (dot + label). Counts on role chips stay `null` while loading and never fabricate zeros, job counts, or unmasked emails.
- **Dossier Cards & Self-Protection**: Identity card (56 px initials, name, masked email, role + status pills), Access card (role, status, read-only `userId` — no invented activity/history), Credentials card (password + confirm with `staff_form_rules.dart` 12–128 mixed-case/digit/symbol policy and strength meter calling `resetTechnicianPassword`), and Lifecycle card (`Deactivate` / `Reactivate` reason-required `WsSheet` calling `setTechnicianEnabled`). When `member.userId == session.user.id`, `Deactivate` is never rendered; `staffSelfNote` renders instead.

## 12. Templates Index, Builder & Version View Rules (`lib/src/features/templates/templates_tab.dart`, `template_builder_page.dart`, `template_version_view_page.dart`)
- **Routes & URL State**: `/workshop/templates` (`?q=&status=&scope=` synced via `context.replace` and `didUpdateWidget`), `/workshop/templates/new` (declared before `:id`), `/workshop/templates/:id` (plus `:id/edit`), and `/workshop/templates/:id/versions/:versionId` render inside `WorkshopAdminShell`. Index `New template` and row taps use `context.go`; version view back returns to the builder.
- **Index Row Anatomy**: One `WsSurface` list with `cardTitle` name, `serviceType · vehicleType · itemCount · relative updatedAt` metadata, scope pill (`Workshop` / `Platform`), version pill (`v{n}`), and `statusesProvider('template')` `WsPill`. Platform rows retain `Clone` -> `cloneTemplate` + `context.go` to the cloned builder.
- **Builder Panes & Phone Segmented Workspace**: Metadata card (`name*`, `serviceType`, `vehicleType`, `description`) above one `WsSurface` checklist workspace. Desktop (`>= 1200`) renders three panes separated by 1 px dividers: Categories (`240 px`, `{selected}/{total}`, select-all/clear, move up/down), Items (expanded, client-side search, checkbox, `16/600` label, LTR `stableCode`, `v{n}` pill, read-only result count & humanized evidence), and Selected (`300 px`, ordered checklist with move up/down/remove). Tablet (`1024–1199`) collapses Categories into a compact selector above Items with Selected below. Phone (`< 600` / `< 1024`) switches between Categories, Checklist, and Selected via `WsSegmented` with a sticky primary (`Create template` / `Save draft`) on `< 600`.
- **Read-Only / Clone & Publish Gate**: `PLATFORM` and `RETIRED` templates disable all metadata and checklist editing; `PLATFORM` shows `WsBanner` (`Platform template — clone to edit`) with a `Clone` action. Overflow menu holds `Publish` (disabled when no items selected; opens confirm `WsSheet`, saves draft then calls `publishTemplate`, and preserves `TRANSLATION_REVIEW_REQUIRED` dialog), `Preview`, `Clone`, `Versions`, and `Retire` (confirm `WsSheet`).
- **Version View Rules**: Read-only header (Back, template name, `v{versionNo}`, status `WsPill`, `publishedAt`, and existing `languageSelectionProvider` EN/AR switch that invalidates `templateVersionProvider` and `templateDetailProvider`), summary card (`categories · items`), and one `WsSurface` per category listing item `label`, `instruction`, LTR `stableCode`, `versionNo`, `resultOptions` pills, severity/note/evidence/minPhotos/reasons/equipment metadata, and `guideImageBytes` thumbnail when present.

## 5. Status, Number & RTL Rules
- **Status Rule**: Status colour, tone, and label always come from `reference_data` (`statusesProvider('job')`), rendered via `WsPill`.
- **Number & RTL Rule**: `WsType.number` / `heroNumber` use `FontFeature.tabularFigures()`; `wsLtr` / `WsLtrText` isolate numbers, references, percentages, bytes, and durations in LTR inside RTL layouts.

## 13. Settings, Notifications & Archive Rules (`lib/src/features/settings/workshop_settings_page.dart`, `lib/src/features/notifications/notifications_page.dart`)
- **Settings (`/workshop/settings`)**: Built from `Ws` primitives (`4/12` `WsSurfaceTone.hero` record plate + `8/12` working column at `>= 1024`, stacked on `< 1024`). Record plate renders only real session data (workshop name, signed-in display name, LTR email, role). Language card lists every manifest language (`languageSelectionProvider.useLanguage`). Password card uses `staff_form_rules.dart` + `StaffPasswordStrengthMeter` + `authControllerProvider.changePassword` with inline error/success banners and "other sessions are revoked" helper copy. Session card opens a `WsSheet` confirm before `signOut()`. No 2FA or invented toggles.
- **Notifications (`/workshop/notifications`)**: Single `NotificationsPage` inside `WorkshopAdminShell` (no secondary title bar), with `All`/`Unread` `WsSegmented`, refresh, and hairline rows. `ParsedNotificationPayload.parse` decodes `payloadJson` in `try/catch` and maps `type` to localized titles (fallback `humanizeReferenceCode(type)`); raw JSON and enum codes are never rendered. Tapping marks read (`readNotification`) and routes to `/workshop/jobs/{jobId}` when `jobId` is present; per-row `Mark read` button stays. Shell bell (`WorkshopAdminShell`) counts unread client-side from `notificationsProvider(false)` and renders an unread badge dot.
- **Backend Gap (No Pagination / Bulk Mark-Read)**: `/workshop/notifications` has no pagination or bulk-read endpoint, so all returned items are rendered without fake paging.
- **Archive Removed**: Legacy archive route, `JobsQueueActions.openArchivePage`, `jobsProvider`, `AdminApi.jobs()`, and `WorkshopJob` are deleted; archived statuses (`PUBLISHED`, `CANCELLED`, `CLOSED`) are served by the main Jobs queue filters.
