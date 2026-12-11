# Platform Admin — Control Room Design Contract

## Contents
1. Visual Direction & Tokens — `lib/src/ui/`
2. Adaptive Shell Rules — `lib/src/ui/pt_shell.dart` (`PtShell`)
3. "Pages Own Padding" Rule
4. Kit Inventory — `lib/src/ui/pt_primitives.dart`
5. Sign-In — `PlatformLoginPage`
6. Dashboard — `lib/src/features/dashboard/dashboard_page.dart`
7. Workshops Index & Form — `WorkshopsScreen`, `WorkshopFormPage`
8. Workshop Record — `WorkshopRecordPage`, `workshop_record_sheets.dart`
9. Checklist Chrome, Items Index & Categories — `ChecklistTabBar`, `MasterLibraryScreen`, `CategoriesScreen`
10. New Item Flow — `ItemCreatePage`
11. Item Edit Workspace — `ItemEditPage`
12. Evidence Rules — `EvidenceRulesSection`, `?step=evidence`
13. Issue Fields — `IssueFieldsSection`, `?step=fields`
14. Measurement Bands & Derived Standard — `MeasurementBandsSection`, `?step=bands`
15. Option Sets — `OptionSetsPage`, `/checklist/option-sets`
16. Platform Templates — `TemplatesPage`, `TemplateBuilderPage`
17. Document Types & Config Health — `DocumentTypesPage`, `ConfigHealthPage`
18. Languages Registry & Readiness — `LanguagesPage`, `/profile/languages`
19. Translation Review Desk — `TranslationReviewPage`, `/configuration/translations`
20. Profile Hub — `ProfilePage`, `/profile`
21. Audit Log — `AuditLogPage`, `/audit-log`
22. Handover — see `docs/redesign/platform/HANDOVER.md`

> **One-line summary of the rules** (full text in `HANDOVER.md` §2): one filled primary per surface · floating pill `< 1024` · centred dialog `>= 768` / bottom sheet `< 768` via `showPtModal` · no free text where a catalog exists · no raw codes · no ellipsised labels at any width or `200%` text · RTL + `200%` hold · bundle parity EN/AR/ES/FR.

## 1. Visual Direction & Tokens (`lib/src/ui/`)
Platform Admin uses the **Control Room** design language: cool slate-white canvas, crisp white surfaces, 1 px hairline borders, and a single emerald accent (with blue reserved for charts).

### Palette (`pt_palette.dart` — `PtPalette`)
- **Surfaces**: `canvas` `#F6F7F8`, `card` `#FFFFFF`, `rail` `#FBFCFC`, `sunken` `#F1F3F2`, `track` `#ECEFEE`, `border` `#E7EAE9`
- **Ink**: `ink` `#171A18`, `muted` `#69706C`
- **Accent**: `accent` `#006C49`, `accentHover` `#00583C`, `accentSoft` `#E7F2EC`, `onAccent` `#FFFFFF`, `focus = accent`
- **Semantic tones**: `success` `#15803D` / `#E9F5EE`, `warning` `#B45309` / `#FDF1E3`, `danger` `#B42318` / `#FDECEA`, `info` `#1D4ED8` / `#E9EEFC` (charts)
- **Elevation**: `lift1` (`0 1 2` + `0 8 20` at 8% `#171A18`), `lift2` (`0 16 40` at 10% `#171A18`)
- **Strict rule**: Zero raw `Color(0x...)` outside `pt_palette.dart` (enforced by `test/hygiene_test.dart`).

### Layout, Shape & Type (`pt_tokens.dart`)
- **Breakpoints (`PtBreakpoints`)**: `phone = 600`, `tablet = 1024`, `wide = 1440`
- **Gutters (`ptGutter`)**: `20` (`< 600`), `28` (`600..1023`), `40` (`>= 1024`)
- **Content constraints (`PtLayout`)**: `maxContent = 1440`, `maxReading = 1120`
- **Radii (`PtShape`)**: `card = 20`, `large = 24`, `control = 14`, `field = 14`, `pill = 999`, `sheet = 24`
- **Row heights (`PtRow`)**: `desktop = 52`, `phone = 64`
- **Type scale (`PtType`)**: `page` `28/34`, `section` `18/24`, `cardTitle` `15/21`, `body` `14/20` (`15/22` phone), `meta` `13/18`, `micro` `11.5/16`, `number` `14` tabular, `hero` `36` tabular.
- **Context accessors**: `context.ptPalette`, `context.ptType`, `context.ptShape`, `context.ptLayout`, `context.ptGutterInsets`, `context.isPhone`, `context.isDesktop`.

## 2. Adaptive Shell Rules (`lib/src/ui/pt_shell.dart` — `PtShell`)
- **`>= 1024` (Desktop / Tablet Landscape)**:
  - Persistent left rail (`240` px at `1024..1439`, `264` px at `>= 1440`) on `PtPalette.rail`.
  - Brand block (`TrueReport`) + 5 primary destinations from `PlatformNavData.primaryItems` (`Dashboard`, `Workshops`, `Checklist`, `Reports`, `Profile`) using keys `nav-<id>`.
  - Bottom account card with initials, display name, email, `"Platform Admin"` role label, language toggle, and account menu (`Profile`, `Languages`, `Audit log`, `Sign out` with confirmation `PtSheet`).
  - `64` px top strip carrying section title, language selector, notifications/help triggers, account menu, and optional `contextBar` slot.
- **`< 1024` (Phone / Tablet Portrait)**:
  - `56` px identity strip (brand mark, section title, language selector, account menu).
  - Frosted floating bottom dock (`68` px height, `24` px radius, `PtPalette.lift2`, safe-area) with the same 5 `nav-<id>` destinations; content reserves `84` px at the bottom.
- **No dead global search**: `PtShell` has no global search bar (`onSearchChanged` / `showSearch` removed); screens that filter lists own their local search fields.
- **Focus & A11y**: Ordered `FocusTraversalGroup` (rail/strip -> content -> dock), `>= 44` px tap targets, visible focus rings, semantic labels on all icon-only controls.

## 3. "Pages Own Padding" Rule
- `PtShell` constrains content to `PtLayout.maxContent` (`1440`) with **zero horizontal padding**.
- Every page applies its own horizontal gutter (`context.ptGutterInsets` or legacy `PlatformPage`) so screens are never double-guttered.

## 4. Kit Inventory (`lib/src/ui/pt_primitives.dart`)
- `PtSurface` (`card`, `hero`, `sunken`, `table`)
- `PtSectionHeader`
- `PtRowTile`
- `PtTable`
- `PtPill`
- `PtButton` (`primary`, `tonal`, `ghost`, `danger`, `onHero`)
- `PtIconButton`
- `PtField`
- `PtSegmented`
- `PtBanner`
- `PtSkeleton`
- `PtEmpty`
- `PtError`
- `PtSheet`
- `PtStat`
- **Modal rule (kit-level)**: `showPtModal` is the one entry point — `>= 768` px renders a centred `PtDialog` (width `min(560, screen-48)` unless the caller constrains tighter, radius `20`, white card, header row title + X, scrollable body, no drag handle, barrier/Escape dismiss, focus trapped, semantics label = title); `< 768` px renders the bottom `PtSheet` (drag handle, full width, sticky footer). `PtSheet` selects its own chrome from the width, so every existing call site inherits the rule with no per-screen branching.

## 5. Sign-In (`PlatformLoginPage`)
- Reuses the shared `SignInBayView` (`packages/auth`) unchanged in behaviour and composition (no 2FA challenge field unless issued by server).
- Host theme uses `platformTheme()` backed by `PtPalette` and `PtShape`.

## 6. Dashboard (`lib/src/features/dashboard/dashboard_page.dart`)
- **Module map (`>= 1024`, 12-col)**:
  - Row 1 (`12`): Hero KPI ribbon (`Active workshops`, `Active jobs`, `Pending review`, `Published reports`, `Languages live`). Falls back to `summary.metricCards` when `platformDashboardProvider` fails.
  - Row 2 (`4 / 8`): Watchlist (`summary.localizedAlerts` + `summary.checklist.issues`, hidden when empty) / Flow (`trend` paired bars, `previousCreated`/`previousPublished`, `turnaround`).
  - Row 3 (`4 / 8`): Quality (`averageScore`, `scoredJobs`, `safetyCappedJobs`, `grades`) / Jobs (`byStatus` bars).
  - Row 4 (`4 / 4 / 4`): Workshops (`top` leaders -> `/workshops/{id}`) / Staff / Configuration (`-> /checklist/health`).
  - Row 5 (`8 / 4`): Reports (`-> /reports/document-types`) / Top templates (`-> /checklist/templates`).
  - Row 6 (`12`): Recent activity (`-> /audit-log`, workshop rows link only when `entityType == WORKSHOP`).
- **Phone order (`< 600`)**: ribbon, watchlist (when visible), flow, quality, workshops, jobs, config, reports, templates, staff, activity.
- **Alerts own their routes**: Watchlist actions always navigate to the server-provided `alert.actionRoute` (`OverviewLocalizedAlert.actionRoute`); the client never invents an alert destination.

## 7. Workshops Index & Form (`WorkshopsScreen`, `WorkshopFormPage`)
- **URL-backed index (`/workshops`)**: `?q=&status=&view=` seeded from the route and written with `context.replace`. Default view is list (including on phone); grid is toggled via two `PtIconButton` controls (`3` cols `>= 1024`, `2` cols `600–1023`, `1` col `< 600`).
- **Index row anatomy**:
  - Desktop (`>= 1024`): one `PtSurface` table (`PtRow.desktop` 52 h) with Name (+ branch), Status `PtPill` (`statusesProvider('workshop')`), Members (`"{admins} admins · {techs} technicians · {pending} pending"`), Contact email (LTR-isolated, truncated), and trailing chevron.
  - Phone (`< 1024`): stacked `Column` rows (name + chevron, members summary, LTR contact email, status `PtPill`) — never a fixed-width `Row`, eliminating the legacy 72 px overflow at 390 px.
- **Form routes (`/workshops/new`, `/workshops/:id/edit`)**:
  - One composition (`WorkshopFormPage`) inside `PtShell`. Edit exposes `name` + `contactEmail` only (`updateWorkshop`); create adds `temporaryPassword` + `confirmPassword` (`registerWorkshop` + `createUser` with `role: 'WORKSHOP_ADMIN'`).
  - **Partial-create rule**: If `registerWorkshop` succeeds but `createUser` fails, the form never navigates away or pretends success. It renders a blocking `PtBanner` (`"Workshop created — administrator not added"`) with `"Add administrator"` (`-> /workshops/{id}?tab=staff`) and `"Continue"` (`-> /workshops/{id}`).

## 8. Workshop Record (`WorkshopRecordPage`, `workshop_record_sheets.dart`)
- **Route & tabs (`/workshops/:id?tab=overview|staff|activity`)**: `PtSegmented` tabs seed from `?tab=` and sync via `context.replace`.
- **Header anatomy**: Back button (`-> /workshops`), workshop name, served status `PtPill`, LTR-isolated truncated contact email with copy action, `Edit` (`PtButtonVariant.tonal` -> `/workshops/{id}/edit`), and `Deactivate` (`PtButtonVariant.danger`) or `Reactivate` (`PtButtonVariant.primary`). One primary action per screen.
- **Overview tab**: Counts band (admins / technicians / pending invitations), facts card (branch, contact email, status, initial template, auto-sync master catalog), and people groups for admins and technicians with per-group empty states.
- **Staff tab ("Add administrator" rule)**: The creation action is labelled `"Add administrator"` because `createUser` creates `role: 'WORKSHOP_ADMIN'` (never a technician). Staff rows show initials avatar, name, masked/LTR email, role pill, served status pill, `Reset password` (`PtSheet` with `password_policy.dart`), and `Disable`/`Reactivate` (required reason `PtSheet`).
- **Activity tab**: Reads `auditEventsProvider` filtered to the workshop, mapping action codes through `workshop_activity.dart` (`auditActionLabel`), actor role, and relative time (tooltip shows localized timestamp). Never renders raw action codes.

## 9. Checklist Chrome, Items Index & Categories (`ChecklistTabBar`, `MasterLibraryScreen`, `CategoriesScreen`)
- **Shared Checklist chrome (`ChecklistTabBar`, `ChecklistPageHeader`)**: Every `/checklist/*` screen uses `ChecklistTabBar` (`PtTabBar` for Items / Categories / Option sets / Templates, selected from route — equal-width 44 h underline tabs at `>= 600`, horizontally scrollable with edge fade and auto-scroll-into-view at `< 600`) and places `ChecklistHealthPill` in `ChecklistPageHeader` (next to the primary action at `>= 1024`, and auto-width under the header at `< 1024`, routing to `/checklist/health`). Each tab has one primary action and a real count subtitle.
- **Mobile floating primary rule**: At `>= 1024`, primary creation/save actions live inline in the page/section header and `PtShell.floatingAction` is `null`. At `< 1024`, inline primary buttons are removed from the header/body and `PtShell.floatingAction` renders a single `PtFloatingAction` (`56` h pill, `PtPalette.lift2`) positioned `16` px above the dock (`bottom: 100`, `end: 16`), with `72` px extra bottom scroll padding so the last row is never covered. One floating primary per screen; never both.
- **Items index (`/checklist/items?q=&category=&status=`)**: URL-backed search, category select (`All` + `categoriesProvider`), and served status chips (`statusesProvider('checklist')`) synced via `context.replace`. Desktop (`>= 1024`) uses one `PtSurface` table (`Item` label + LTR code, `Category`, `Status` pill, `Version` `v{n}`, `Unit / tool`, `Safety` warning pill when `safetyCritical`); phone (`< 1024`) uses stacked `Column` rows with zero overflow. Row tap routes to `/checklist/items/{id}/edit`.
- **Categories (`/checklist/categories`)**: `PtSurface` list showing localized category name (`nameFor(language)`), LTR code, item count, served status pill, `View items` (`-> /checklist/items?category={id}`), `Edit` (`PtSheet` preserving `code`, `name`, `sortOrder`, `active`), and `Retire` (confirm `PtSheet` -> `retireCategory`). No client-invented ordering controls.

## 10. New Item Flow (`ItemCreatePage`)
- **Route & chrome (`/checklist/items/new`)**: Sub-page inside `PtShell` with back link to `/checklist/items` (`PtIconButton`), `PtType.display` `"New item"` title, and `"Required fields"` subtitle (no `ChecklistTabBar`, which belongs only to checklist index screens).
- **Anatomy (`3/2` split `>= 1024`, stacked `< 1024`)**:
  - Main column (`3`): Identity (`stableCode*` uppercase LTR auto-slugged until manually edited, `categoryId*` from `categoriesProvider`), Source content (`label*`, `instruction`, `measurementUnit`, `sensorTool`), and collapsible Advanced flags (`Safety critical`, `Multi-point`, `Allow free-text note` toggle chips).
  - Side column (`2`): Live preview (code, category, label, safety flag, or empty prompt) and What happens next card.
- **Primary vs draft actions**: On desktop (`>= 1024`), `"Create draft"` (`PtButtonVariant.tonal`) and `"Create & publish"` (`PtButtonVariant.primary`) sit in the header. On phone (`< 1024`), `"Create & publish"` is the single `PtFloatingAction` above the dock and `"Create draft"` sits as a tonal button inside the What happens next card (never two primaries).
- **Draft/publish failure fallback rule**: `"Create & publish"` calls `createItem` once and then `publishItem(itemId, versionId)`. If `publishItem` fails with `TRANSLATION_REVIEW_REQUIRED`, `showTranslationIssuesDialog` opens; for any publish failure after `createItem` succeeds, the screen routes to `/checklist/items/{id}/edit` as a draft without ever calling `createItem` a second time.

## 11. Item Edit Workspace (`ItemEditPage`)
- **Route & stepped URL contract (`/checklist/items/:id/edit?step=basics|content|evidence|fields|bands|review`)**: Sub-page inside `PtShell` with back link to `/checklist/items` (`PtIconButton`), item label (`PtType.display`), LTR code, served status & version `PtPill`s, overflow menu (`Create draft`, `Published · v{n}`, `Retire`), and one primary action (`"Save draft"` on editable steps `0..4`; `"Publish"` on `review` when valid; floating `PtFloatingAction` on `< 1024`, inline header primary on `>= 1024`). Selecting a step updates `?step=` via `context.replace`.
- **Navigation layout**: Desktop (`>= 1024`) uses a `220` px left step rail (`PtSurface`) beside the step content; phone (`< 1024`) uses a horizontally scrollable `PtSegmented` (`scrollable: true`) above the step content.
- **Rebuilt steps (W4c / W4c.1 / W4d.1)**:
  - **No free-text parameters rule**: Both `ItemCreatePage` and `ItemEditPage` (`?step=basics`) replace free-text unit and tool/sensor inputs with catalog pickers: `MeasurementUnitPicker` (ACTIVE values from the `UNIT` option set, storing the English label) and `EquipmentToolPicker` (searchable sheet over ACTIVE `equipmentProvider` entries, storing `displayLabel`). Existing non-catalog `measurementUnit` / `sensorTool` strings stay visible with a warning pill until replaced.
  - **Platform admin has no guide images**: Guide image selection/display is removed from the platform admin UI and client; `guideImageId` stays in `ItemMetadata` / create payloads only for server compatibility and is always sent as `null`.
  - **No free-text notes**: The `"Allow free-text note"` toggle is removed from create and edit; payloads always send `allowFreeTextNote: false` and `noteRequirement: 'NONE'`.
  - **Basics (`?step=basics`)**: Immutable category rendered as a read-only fact row (never a greyed input), plus catalog unit/tool pickers, read-only derived standard row, `maxTyreAgeYears`, `sortOrder`, and `safetyCritical` / `multiPoint` toggle chips saved via `saveMetadata` (`ItemMetadata`) with numeric validation and focus-first-invalid.
  - **Source content (`?step=content`)**: Required `label` + `instruction` saved via `saveSourceContent` (`updateTranslation(..., 'en', ...)`), plus a `"Translations"` note linking to `/configuration/translations?scope=ITEM` (no inline translation editing).

## 12. Evidence Rules (`EvidenceRulesSection`, `?step=evidence`)
- **Per-result cards**: Renders one `PtSurface` card per supported result code (`version.resultOptions`, falling back to selectable `enumsProvider('result')`), `2`-up at `>= 1024` and stacked on `< 1024`.
- **Card anatomy**: Result title + `PtPill` (served tone), `Required evidence` selector (`None` / `Photo` / `Video` / `Document`, stored as `NONE` / `PHOTO` / `VIDEO` / `DOCUMENT`), `Minimum photos` stepper (`0..10`), `Minimum videos` stepper (`0..5`), video duration window (`0..600` s, `min <= max`) shown only when video evidence is required, and a live one-line summary (`"{Result}: 2 photos + 1 video + 5–30 s"`). No free-text notes field (`minNotesChars` is always `0`).

## 13. Issue Fields (`IssueFieldsSection`, `?step=fields`)
- **No free values; labels authored**: Only the English field label is authored copy. Field code is auto-slugged (`A-Z0-9_`) and read-only; input type is selected from `enumsProvider(inputTypeEnum)`; option sets come from `optionSetsProvider` and derive `allowedValues` as read-only chips; unit sets come from existing `UNIT` sets; dependencies select from existing fields and their option-set/boolean values (rendered with localized option labels, never raw codes); sort order comes from list reorder (`up`/`down`).
- **No free-text toggle**: `allowFreeText` is always `false`.
- **Mobile action**: `"Add field"` is inline in the section header at `>= 1024` and the single `PtFloatingAction` above the dock at `< 1024`; editing opens a full-height `PtSheet`.

## 14. Measurement Bands & Derived Standard (`MeasurementBandsSection`, `?step=bands`)
- **Standard spec derived from bands; no free-text spec**: `ItemEditPage` Basics has no editable `standardSpec` field. It renders a read-only `"Standard"` row composed from `MeasurementBandsSection` (`deriveStandardSpec`, e.g. `"2.5-4.5 bar"` or `">= 3 mm"`, joined with `" / "` across fields). When no bands exist and a legacy `standardSpec` string is present, it displays read-only with a `"Legacy standard"` pill.
- **No typed band labels**: Band rows and `_MeasurementBandEditorSheet` derive `label` automatically from `(direction, minValue, maxValue, unitCode)` via `deriveBandLabel`. Saving bands writes both `replaceMeasurementBands` and the composed `standardSpec` via `saveMetadata`.
- **Selectable fields & validation**: Only `NUMBER` fields with a `unitSetCode` (plus the `MEASUREMENT` default) are selectable. Validation enforces required unit, `min <= max`, and no self-overlap within `(fieldCode, direction)`, focusing the first invalid control.

## 15. Option Sets (`OptionSetsPage`, `/checklist/option-sets`)
- **Three taxonomy tabs**: Secondary `PtTabBar` switches between Checklist (`isChecklistCatalog`), Statuses (`isStatusCatalog`), and Enums (`isEnumCatalog`) with counts, persisted via `?tab=` (`context.replace`), alongside search (`?q=`) and selected set (`?set=`).
- **Master-detail & phone sheet**: Desktop (`>= 1024`) shows the left sets list (`360`) and right values pane. Phone (`< 1024`) shows the sets list with a floating `"Add set"` `PtFloatingAction`; tapping a set opens a full-height `PtSheet` with its values and a Back action.
- **Code rules**: Custom set/value codes are auto-slugged (`A-Z0-9_`, read-only) from the authored EN name/label — never typed directly. Backend-defined sets (`codeLocked` or `SEVERITY` / `UNIT` / `YES_NO`) lock code edits, hide add/retire value actions, and show the backend-defined badge and info banner.

## 16. Platform Templates (`TemplatesPage`, `TemplateBuilderPage`)
- **Index (`/checklist/templates`)**: `ChecklistPageHeader` with counts (`templates`, `published`, `drafts`), primary `"New template"` (inline desktop, floating `PtFloatingAction` on phone), search (`?q=`), status chips (`?status=`), and list/grid toggle (`?view=`).
- **Auto-code rule**: Template creation `PtSheet` authors only `name` (required) and `description`; `code` is auto-slugged (`slugTemplateCode`) and read-only.
- **Builder (`/checklist/templates/:id?versionId=`)**: One primary in the header/floating action (`Publish` for draft, `Approve` for pending approval, or `Create draft` when no draft/pending exists); overflow menu holds only the remaining server-allowed lifecycle actions (`Create draft`, `Reject`, `Retire`). Version strip formats `publishedAt` with `DateFormat.yMMMd(locale)` and syncs `?versionId=`. Read-only banner locks editing on published/retired versions.

## 17. Document Types & Config Health (`DocumentTypesPage`, `ConfigHealthPage`)
- **Document types (`/reports/document-types`)**: `PtSurface` list with localized name, LTR `code`, `Required` pill, status pill, sort order, up/down reorder (`reorderDocumentTypes`), and retire/activate actions. Add/edit `PtSheet` authors only `name` and `Required`; `code` is auto-slugged (`slugDocumentTypeCode`) on create and immutable on edit.
- **Config health routing rule (`/checklist/health`)**: Checks are grouped by severity (`critical`, `warning`, `info`) with localized messages, affected counts, and max-3 reference previews (`+N`). The `"Review"` / `"Fix"` action routes strictly by known entity type (`ITEM` -> `/checklist/items`, `OPTION_SET` -> `/checklist/option-sets`, `TEMPLATE` -> `/checklist/templates`, `LANGUAGE` -> `/profile/languages`, `DOCUMENT_TYPE` -> `/reports/document-types`, `CATEGORY` -> `/checklist/categories`). Unknown entity types render no action and never invent a route.

## 18. Languages Registry & Readiness (`LanguagesPage`, `/profile/languages`)
- **Header & summary band**: Header shows `"Languages"`, live/translating counts from `platformLanguagesProvider`, tonal `"Open review desk"` (`/configuration/translations`), and single filled primary `"Add language"` (inline on `>= 1024`, floating `PtFloatingAction` on `< 1024`). Summary band renders overall readiness %, UI messages coverage, content coverage, and blockers count from `readinessProvider` / `translationCoverageProvider` (never invented numbers).
- **Language cards (`2`-up `>= 1024`, `1`-up `< 1024`)**: Native name, LTR `code`, `LTR`/`RTL` pill, and served lifecycle status pill (`statusesProvider('language')`). Source/default language cards show `"Source language"` with no retire action. Target language cards show readiness % + meter bar, UI messages `approved / total`, content `approved / total` (with `"Details"` sheet per namespace), up to 2 blockers with `"+N"`, tonal `"Review translations"` (`/configuration/translations?lang=<code>[&scope=ui]` when UI messages are missing), ghost `"App coverage"` sheet (`appCoverageProvider`), and danger `"Retire"` with `PtSheet` confirmation.
- **Curated catalog add (`AddLanguageSheet`)**: `PtSheet` searching `languageCatalogProvider` (no free language tags), selection required, and 409/422 errors displayed inline via `PtBanner` while keeping the selection.

## 19. Translation Review Desk (`TranslationReviewPage`, `/configuration/translations`)
- **URL contract (`?lang=&scope=content|ui&state=PENDING_REVIEW|REVIEWED|STALE&entity=&page=&item=`)**: The route query seeds the desk on entry; every change (language, scope, state, entity, page, selected row) is written back with `context.replace` (`scope=content`, default state, no entity, and `page=0` are omitted). External URL delivery (deep links, back/forward) re-seeds local state through `didUpdateWidget` and the Riverpod providers (`translationReviewLanguageProvider`, `translationReviewStateProvider`) stay in sync. Unknown values fall back to the first served option (language from `translationReviewLanguagesProvider`, scope `content`, state `PENDING_REVIEW`, entity `All types`, page `0`, first queue row) — never to an empty queue. A deep-linked `?page=` past the end falls back to the last valid page.
- **Header anatomy**: `"Translation review"` title, served-summary subtitle (`"{language} · {covered} of {targets} approved · {missing} missing"` from `translationReviewSummaryProvider`; `covered` is clamped by the model so it never exceeds `targets`), scope `PtTabBar` (`Content` / `Interface text`, matching `ChecklistTabBar` usage) with the scope-help line (hidden below `700` px), language picker (`translationReviewLanguagesProvider`: native name + code + `LTR`/`RTL` pill, chosen in a `PtSheet`), entity-type picker (content scope only; `All types` plus the served content entity types with `referenceCodeLabel` labels — no free text), state chips with live counts (`summary.countOf`), and `"Clear filters"` when a non-default filter is active. Below `700` px the language/entity selects collapse into a ghost `"Filters"` button (count badge for active entity/state filters) opening a staged `PtSheet` (Apply commits language + entity together, Reset restores the defaults in the sheet), while the state chips stay on the page in a single horizontally scrolling row.
- **One filled primary per surface**: Header — `"Generate {missing}"` (filled) when `missing > 0` or the scope total is `0`; when rows are checked it becomes `"Approve selected ({count})"` (filled) and Generate drops to ghost. `"Approve {count} eligible"` is always ghost; the skipped line (`"{skipped} safety-critical items need individual review"`) sits as a muted caption under it at `>= 1024` px and in the confirm `PtSheet` (with the dry-run count) before the real call, where it was also shown by the legacy `bulkApproveCountLabel` copy. Panel — `Approve` filled primary, `Edit` tonal, `Reject` danger. Below `1024` px the header primary is the `PtShell` floating pill above the dock and only ghost actions stay inline.
- **Layout**: `>= 1200` — queue rail (`400` px, `440` px at `>= 1440`) + review panel flex, both `PtSurface` at equal height to the viewport bottom, each with its own scroll. `1024–1199` — rail full width; a row tap opens the panel as a `PtSheet`. `< 1024` — stacked list in a scrolling page; a row tap opens a content-sized `PtSheet` (max height `0.85` of the viewport, title = the panel identity line, not forced full height for short translations; source, target, actions with the sheet's own `Approve`). No horizontal scroll anywhere. Bounded surfaces impose their height inside `PtSurface` (its min-size internal `Column` passes unbounded height to an `Expanded` child). The panel identity header (`"{entity} · {field} · {index} of {total}"`, labels via the existing helpers, index within the current page) sits above Source and is not repeated below the target; the target block is the panel's flexible workspace — provenance pinned at its top, body top-aligned and scrollable when long, amber tint while pending and green when `REVIEWED` — so no untinted dead space remains above the pinned action bar.
- **Jobs strip & failed banner**: while `summary.jobs.active > 0` a `PtSurface` strip under the toolbar shows `"Translating {language}"`, the job meter and four compact counters (`Queued`/`Running`/`Done`, `Failed` in danger tone), polling summary + queue every `4` s and hiding at zero — its height is reserved only while active, and the queue scroll offset is preserved across polls. When `jobs.failed > 0` a warning `PtBanner` (`"{count} strings could not be translated"` + tonal `"Review"`) opens the failed-jobs sheet (source text + mapped error reason per row, one bulk `"Retry all"` behind a confirm `PtSheet` — no per-row retry, the API is bulk; success toasts the requeued count and invalidates summary, queue and failed-jobs providers, failure keeps the sheet open with the mapped error). There is no cancel action (no endpoint).
- **Queue rail**: select-all row (`"Select all · {count} on this page"`, bulk-selectable rows only), rows with status `PtPill`, safety badge pill, source text (2 lines, forced LTR), entity + field via existing label helpers, `44` px checkbox only on bulk-selectable rows, selected row in tonal `accentSoft`. **Safety gate**: safety-critical rows are never bulk-selected — no checkbox, excluded from select-all counts and from the approve-selected payload — but stay individually approvable from the panel. Footer pager: `"Page {n} of {pages} · {count} rows"` with prev/next disabled at the ends; the page total comes from the filtered summary.
- **Review panel**: status/safety/origin/provider `PtPill`s (origin/provider pills neutral — blue stays reserved for charts; origin mapped through `translationReviewOriginMachine`/`Manual`, unknown values humanized), with safety rows showing `"Requires individual review"` under the badge so the missing checkbox is explained; `"Source (English)"` + source at `19/28` forced LTR; target block in `reviewDirection(lang)` (RTL for `ar`/`he`/`fa`/`ur`) with the approved tint when `REVIEWED`; review note when present below the target. Per-state rules are exactly the legacy desk's: `REVIEWED` rows hide `Approve`/`Reject` (read-only for decisions) but keep `Edit`; all other states show `Reject` (danger), `Edit` (tonal), `Approve` (primary). Deciding advances selection to the next row. `A`/`R`/`E` + `J`/`K` shortcuts are preserved on the wide desk. Edit/reject are `PtSheet` text entry (reject requires a non-empty note; both send trimmed text); bulk/generate/approve-selected confirm in `PtSheet`s after their dry-run previews. The machine-translation progress banner (polling) and failed-jobs notice + retry sheet are preserved. States: skeleton, `PtError` + retry, per-filter empty (`"Nothing {state} for {language}"`, with the legacy not-yet-translated empty taking precedence while nothing is translated), RTL and `200%` text.

## 20. Profile Hub (`ProfilePage`, `/profile`)
- **No-primary rule**: list/detail screens with no create action carry **no page-level primary** — no inline filled button and no floating pill on phones (one filled primary per surface still applies inside sheets/cards, e.g. password submit). Profile is the reference case.
- **Layout**: one centred column, max content width `880`, `16` px page padding on phones and `24` above; RTL and `200%` text wrap everywhere (no ellipsized labels, no clipped chips). Shot tests seed `UiStrings` from the production bundles (`loadPlatformEnglishBundle()`: common merged under platform-admin, hand-written maps as pure overrides) and assert no empty `Text` renders (`expectNoEmptyText`), so a missing bundle key can never again pass silently.
- **Identity hero**: `PtSurface` hero (replaces the page title; the shell strip already says "Profile") holding identity only — initials avatar (person icon when empty), display name (fallback to the profile title), LTR email, role `PtPill` (`platformRoleLabel`). Loading shows skeleton bars; signed-out renders nothing. Sign out deliberately does **not** live on the hero.
- **Account card**: fact rows Name / Email / Role / Password (masked `••••••••`) with hairlines; empty values render `—`. The Password row's tonal `"Change"` opens the password `PtSheet` (current / new / confirm `TextFormField`s with the server policy validators copied exactly, mapped server errors in a danger `PtBanner`, busy submit, success toast; no 2FA anywhere). Sign out is the last row (56 px, logout icon, danger text) and opens a confirm `PtSheet` (danger confirm) before calling `signOut()` and routing to `/signin`.
- **Preferences card**: matches Account's row anatomy — interface-language as a label-left / select-right row (only when the manifest serves more than one language; wraps below the label at 200% text; persists via `useLanguage` + best-effort `setMeLanguage`, exactly as before), plus a read-only Text-direction row below it (`LTR`/`RTL`). There is intentionally **no theme/dark-mode row**.
- **Administration card**: nav rows (≥56 px, soft icon tile, title, muted meta, `PtPill` chip, chevron) for Languages (`/profile/languages`, meta = live native names joined with ` · `, chip `"{live} live · {setup} in setup"`), Translation review (`/configuration/translations`), Option sets (`/checklist/option-sets`), Audit log (`/audit-log`, meta = `humanizeAuditCode` + `auditTimestampLabel` in the active locale, chip `"{count} events"` / `"{count}+ events"` when the 5000-row page is capped / `"No events"`), Config health (`/checklist/health`, chip `"Healthy"` or `"{n} issue(s)"`, first-issue meta), and Transition rules (`/configuration/transitions`) **only when `workflowEditingEnabledProvider` is true**. While a provider loads or errors, the row renders without a chip (never a fake `0`) and still navigates.
- **Advanced card**: `"Load starter content"` ghost action (last and quiet) behind the existing seed confirm `PtSheet`; success/failure toasts show created/skipped via `platformConfigActionsProvider.seed()`.

## 21. Audit Log (`AuditLogPage`, `/audit-log`)
- **URL contract (`?q=&action=&entity=&role=&from=&to=&sort=&page=`)**: the query seeds the desk on entry, every change is written back with `context.replace` (defaults omitted), and external delivery (deep link, back/forward) re-seeds via `didUpdateWidget`. Unknown action/entity/role values fall back to All once the served options are known — never an empty table.
- **Options never shrink**: `auditFilterOptionsProvider` derives distinct actions/entity types/actor roles from one unfiltered `auditEventsPage(size: 100, newest first)` call and caches them; applying filters never narrows the option lists, and no code outside the response is ever offered (`All actions` / `All types` / `All roles` are the null options). The model parses `actorUserId`/`workshopId` from the DTO (nullable).
- **Filters**: no free-text action/entity/actor/date fields anywhere. Desktop (`>= 1024`): search (free text, debounced), action/entity/role selects (served codes), From/To date pickers (sent as `YYYY-MM-DD`, displayed `DateFormat.yMMMd` in the active locale, each clearable with an ×; To before From is rejected inline), sort select, Clear all. Phone (`< 1024`): search stays on the page; the remaining controls collapse into a ghost `"Filters"` button (count badge) opening a staged `PtSheet` (Apply commits, Reset restages defaults) — same pattern as the translation desk. The server matches action/entityType exactly and actor as id-or-role substring, so select values are sent verbatim.
- **Header & export**: `"Audit log"` + served-total subtitle (`"{total} events"` from the page total, never the page length). Export is the one filled primary (inline desktop PopupMenu pill, floating pill on phones opening a small sheet), CSV/JSON via a menu, using the current filters; zero rows toasts `"Nothing to export"` without calling the API; success toasts `"Downloaded audit-events.{format}"` after `downloadBytes`.
- **Table & pagination**: the `PtSurface` sizes to its rows (no empty card) with the pager as the card footer inside it. `>= 1200` a full table (Time `yMMMd`+time localized, Action `humanizeAuditCode`, Entity label + first-8-chars id on one line (wraps when tight, never truncated), Role localized, Reason pill, chevron); `1024–1199` drops the Reason column and renders the reason as a pill under the action so Entity never truncates; `< 1024` stacked rows (time + action first, entity second, role/reason pills). `25`/page footer `"Page {n} of {pages} · {total} events"` with prev/next disabled at the ends; phone bottom padding reserves clearance so the floating Export pill never covers the pager. Localized timestamps never use tabular figures (they pad the colon); tabular figures stay on ids only. Loading skeleton, error + retry, per-filter empty (`"No events match these filters"` + Clear all) states; RTL and `200%` wrap with no clipped labels.
- **Detail sheet**: row tap opens the modal (centred dialog `>= 768`, sheet below) titled by the humanized action with ID, action, entity type + id, actor role + short actor id (first 8 chars), workshop id only when it differs from the entity id, occurred-at (localized + ISO), reason **label only** (never the raw code), and metadata as key/value rows when it parses as JSON (pretty mono block otherwise, always selectable). A ghost `"Close"` sits in the footer alongside the header X. No raw enum/code strings anywhere: filter selects display humanized/localized labels while sending served codes.
## 22. Handover

This contract is the per-screen anatomy reference for the rebuilt Platform Admin. For the operating rules, wave history, known gaps, and how to add a screen or run the goldens, see [HANDOVER.md](HANDOVER.md) in this folder.
