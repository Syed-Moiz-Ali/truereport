# IMPROVEMENTS — enterprise flow upgrades (AUDIT.1 proposal file)

Tester proposals only — no product code changed. Each item maps to the **module**,
the exact **file(s)** to change, what hurts today (with AUDIT.1/FULLFLOW evidence),
the improvement, and how it will **look and be used** in an enterprise product
(enterprise SaaS patterns: approval inboxes, dry-run previews, side-panel detail,
command palette, guided fix-it wizards, immutable audit drawer, SLA/ageing views).
Priority: P0 = before release, P1 = next sprint, P2 = backlog. Effort S/M/L.

---

## 1. Platform Admin — Workshops module

### IMP-01 [P0][S] Deactivate must require a reason and explain the effect
- **Files:** `client/apps/platform_admin_app/lib/src/features/workshops/workshop_record_page.dart`, `workshop_status.dart`; `server/.../tenancy/api/PlatformController.java` (deactivate), `WorkshopReasonRequest`.
- **Today:** API accepts `{}` — driver deactivated Workshop A momentarily (A-FF-05); a disabled workshop's admin can still sign in (D-FF-01).
- **Improvement:** Reason required (min-length, server-enforced). Confirmation sheet lists consequences: "3 active jobs, 5 staff sessions will be signed out".
- **Enterprise look/use:** Destructive-action sheet (Stripe-style): reason textarea with character count, consequence checklist with live counts, red "Deactivate workshop" button stays disabled until reason ≥ 10 chars. On confirm, sessions are revoked server-side and the admin's sign-in returns a friendly “Workshop paused — contact platform support” screen instead of a generic 403.

### IMP-02 [P1][M] Workshop 360° record: one page for identity, people, jobs, health
- **Files:** `features/workshops/workshop_record_page.dart`, `workshop_record_sheets.dart`, `workshop_activity.dart`; `server/.../identity/api/PlatformHierarchyController.java`.
- **Today:** Overview/Staff/Activity tabs exist, but jobs, templates and health for that workshop live elsewhere; entity shown as raw UUIDs.
- **Improvement:** Tabs become Overview · People · Jobs · Templates · Health, each with counts deep-linking to filtered lists (jobs filtered by workshop). Human labels everywhere (workshop name, job reference, person name) — never bare UUIDs.
- **Enterprise look/use:** Like a CRM account page: sticky header (name, status pill, contact), KPI strip (active jobs, technicians, published reports), then tabbed tables. Clicking “31 active jobs” lands on Jobs pre-filtered — zero re-typing.

## 2. Platform Admin — Checklist master library (items, categories, option sets)

### IMP-03 [P0][M] Publish gate: show ALL missing translations at once with one-click fixes
- **Files:** `server/.../localization/TranslationGate.java`; `client/.../features/master_library/item_edit_page.dart`, `item_create_page.dart`; `features/localization/translation_issue_dialog.dart`.
- **Today:** Publish fails listing only the first missing group; fixing it reveals the next (27 writes / 7 attempts for one item — D-FF-04/FULLFLOW E4).
- **Improvement:** Publish response returns the complete issue list grouped by entity/field/language with severity; UI opens a “Readiness checklist” panel.
- **Enterprise look/use:** Right-side readiness drawer (GitHub-checks style): every blocker is a row “Item label — Arabic missing [Generate] [Write] [Open in desk]”. Buttons deep-link to the desk pre-filtered to that string; progress bar fills as items clear; Publish button enables only at 100%. No trial-and-error loop.

### IMP-04 [P1][M] Persist create-time translations; translate inline while authoring
- **Files:** `server/.../masterdata/MasterContentService.java` (category/item create), `localization/DynamicContentTranslations.java`; `item_create_page.dart`, `categories_screen.dart`.
- **Today:** Translations supplied at create are dropped beyond English (D-FF-05); category Arabic never reaches technician app.
- **Improvement:** Store all supplied locales as desk rows at create; add per-field locale tabs in Basics/Content steps with “Machine-draft” generation per field.
- **Enterprise look/use:** Each text field gets EN|AR|ES|FR mini-tabs (like Lokalise/Webflow). Switching tab edits that locale; a small status dot shows Draft/Pending/Approved. Author finishes in EN, clicks “Draft AR” per field, reviews inline — no context switch to another screen.

### IMP-05 [P1][S] Item edit: show authored spec AND derived band spec, labelled
- **Files:** `features/master_library/item_edit_page.dart` (Basics), `item_bands_section.dart`; `platform_config_models.dart` (`ItemMetadata`).
- **Today:** Basics shows derived “0–20 MM” in the Standard-spec slot; authored text is displaced (A-FF-13).
- **Improvement:** Two labelled rows: “Standard specification (authored)” and “Derived from measurement bands (auto)”.
- **Enterprise look/use:** Read-only derived row with band chips (0–20 Pass · >20 Defect) rendered as a mini scale; authored text editable above it. No confusion about which text the technician sees.

### IMP-06 [P2][M] Categories: retire with guided move-out
- **Files:** `server/.../masterdata/MasterContentService.java` (`retireCategory`, still counts retired items); `features/master_library/categories_screen.dart`.
- **Today:** Retire always 409 while any item (incl. retired) references it; no path out (D-FF-10, leftover E2E-CAT).
- **Improvement:** Retire dialog lists referencing items with bulk “Move to…” target category; retired items don’t block.
- **Enterprise look/use:** Sheet shows “3 items reference this category” with per-item target selectors and a single Apply button; success toast with Undo (30s). Mirrors taxonomy tools (Shopify collections).

### IMP-07 [P1][S] Option sets: honest “managed by platform engineering” UX + value preview
- **Files:** `server/.../masterdata/config/PlatformOptionSetService.java` (create always 422); `features/master_library/option_sets_page.dart`.
- **Today:** UI offers create flows that the API always rejects (backend-defined); locked-set behaviour only discovered by trying.
- **Improvement:** Remove/disable create-set affordances; badge sets “System · code-locked” vs “Editable values”; value editor shows live preview in technician sheet mock.
- **Enterprise look/use:** Locked sets show a lock chip and read-only values with lock tooltip; editable sets get a phone-frame preview pane on the right showing exactly how the dropdown renders on the technician sheet (including edited labels).

### IMP-08 [P2][S] Items list: dedupe status chips, honest counts, saved views
- **Files:** `features/master_library/master_library_screen.dart`, `features/checklist/checklist_status.dart`.
- **Today:** Three identical “In review” chips; header counts include retired items ambiguously (A-FF-08).
- **Improvement:** One chip per status with counts; header reads “33 items · 31 published · 1 retired · 1 draft”; add saved views (“Needs translations”, “Safety-critical”).
- **Enterprise look/use:** Filter bar like Linear: status chips with counts, plus a “Views” dropdown persisting combinations. Clicking a count filters — counts always reconcile to the table.

## 3. Platform Admin — Templates module

### IMP-09 [P0][L] Make maker-checker completable: second approver + approval inbox
- **Files:** `server/.../templates/config/PlatformTemplateService.java` (`publish/approve/reject`); `identity/HierarchyService.java` (role enum); `features/templates/templates_page.dart`, `template_builder_page.dart`; seed: `server/.../dev/DevDataInitializer.java`.
- **Today:** Publish → Pending Approval, but the only platform admin cannot approve and cannot create another platform admin (D-FF-02). Platform publishing is dead-ended.
- **Improvement:** (a) Allow platform admins to invite/create a second PLATFORM_ADMIN (strong password + TOTP required); (b) Approvals inbox listing pending versions with ageing.
- **Enterprise look/use:** Template list gets an “Approvals (2)” nav badge. Inbox rows show template, version diff summary (items/categories changed), submitter, age/SLA colour. Approver opens a diff viewer (added/removed items, band changes), clicks Approve/Reject-with-reason. Submitter sees status timeline on the template page. Four-eyes becomes a visible, completable workflow — the enterprise control it intends to be.

### IMP-10 [P1][M] Template version diff + impact preview before publish
- **Files:** `features/templates/template_builder_page.dart`; `server/.../templates/config/PlatformTemplateService.java` (impact endpoints already exist for master entities).
- **Today:** Publishing a v2 gives no preview of what changes for workshops/jobs downstream.
- **Improvement:** Before “Request publish”, show diff vs current published version + impact counts (workshops using it, open jobs — which stay pinned, by design, stated explicitly).
- **Enterprise look/use:** Publish sheet with three sections: Changes (grouped diff list), Impact (“Used by 1 workshop · 0 open jobs affected — snapshots pinned”), Approver picker (excludes self). This turns E6’s invisible snapshot rule into a reassuring, explained feature.

### IMP-11 [P1][S] Workshop templates: surface clone/retire consequences inline
- **Files:** `client/apps/workshop_admin_app/lib/src/features/templates/*` (builder/list); `server/.../templates/api/WorkshopTemplateController.java`.
- **Today:** Retiring a referenced template succeeds silently; list still points currentPublishedVersionId at a retired version (E20).
- **Improvement:** Retire dialog warns “2 jobs snapshot this version; they keep working unchanged”, and the list badge explains Retired vs Published.
- **Enterprise look/use:** Same consequence-sheet pattern as IMP-01; retired rows greyed with “Snapshotted by 2 jobs” link.

## 4. Platform Admin — Documents, Languages, Translations

### IMP-12 [P1][S] Document types: auto-code with preview, required-flag guardrails
- **Files:** `features/documents/document_types_page.dart`; `server/.../documents/PlatformDocumentTypeController.java`.
- **Today:** API requires explicit code (422 CODE_REQUIRED, D-FF-09) although the brief/UI imply auto-code; required-flag edits silently change report composition.
- **Improvement:** Code auto-generated from name (editable, validated unique) shown live under the name field; toggling “Required” shows impact (“Every new report will include this document”).
- **Enterprise look/use:** Name field → code slug preview updates as you type (like Stripe dashboard resource creation). Required toggle opens inline warning with affected reports count.

### IMP-13 [P0][S] Languages: catalogue-driven add (never code-only wrong metadata)
- **Files:** `features/languages/add_language_dialog.dart`, `languages_page.dart`; `server/.../localization/api/PlatformLanguageController.java`, `WellKnownLanguages.java`.
- **Today:** Code-only add created fa as LTR/“fa” (D-FF-06); picker faithfully showed the wrong data.
- **Improvement:** Dialog only offers catalogue entries and sends the full catalogue object (nativeName + direction) server-side; server ignores client-supplied direction mismatches vs catalogue.
- **Enterprise look/use:** Searchable catalogue list with native names + direction chips (LTR/RTL) and live coverage % per language; selecting one shows readiness blockers before confirming. Retire uses the consequence sheet (IMP-01 pattern).

### IMP-14 [P0][M] Translation desk: bulk actions with dry-run preview + undo, per-item generate
- **Files:** `features/localization/translation_review_page.dart`, `translation_review_providers.dart`; `server/.../localization/api/PlatformContentTranslationController.java` (bulk-approve/backfill).
- **Today:** Bulk approve exists but empty-body backfill enqueues 11,551 jobs (A-FF-03); no per-item generate endpoint; safety-critical rows mixed into counts confusingly.
- **Improvement:** Scope required (languages × entity types × optional entity filter); dry-run always shown first (“Will approve 34 · skip 67 safety-critical”); confirm sheet; per-row “Generate” for a single string (scoped backfill by entityId).
- **Enterprise look/use:** Desk header becomes a job composer: choose scope chips → “Preview” → diff list (sample rows + counts by state) → “Run”. Progress bar with job id link to failed-jobs view. This is the difference between a queue tool and a safe operations console.

### IMP-15 [P1][M] Language readiness page: blockers as tasks, not percentages
- **Files:** `features/languages/languages_page.dart`; `server/.../localization/LanguageReadinessService.java`.
- **Today:** Readiness % + blocker codes; backlog groups exist in API but UI is summary-first.
- **Improvement:** Blockers grouped as actionable tasks (“Category names — 3 missing [Review]”) deep-linking to filtered desk queues.
- **Enterprise look/use:** Like a launch checklist: each language card expands to task rows with counts and arrow buttons; completing tasks ticks the card live. Go-live button explains remaining blockers inline.

## 5. Platform Admin — Audit, Config Health, Dashboard

### IMP-16 [P1][M] Audit log: human entities, saved searches, scheduled exports
- **Files:** `features/audit/audit_page.dart`; `server/.../identity/api/PlatformHierarchyController.java` (audit-events/export).
- **Today:** Entity column shows truncated UUIDs; search by job reference misses events (D-FF-08); actor filter needs userId (email returns 0).
- **Improvement:** Resolve entity labels server-side (job reference, workshop name, user name); search matches reference + UUID + actor email; saved searches + CSV/JSON export with column picker.
- **Enterprise look/use:** Audit rows read “Job JOB-44BCB545 · Assessment saved · E2E Tech” with an expandable detail drawer (before/after JSON diff). Top-right: “Save view” and “Export…” (format + date range + columns) — compliance-ready.

### IMP-17 [P0][M] Config health: guided Fix-it flows, dangling-reference checks
- **Files:** `features/governance/config_health_page.dart`; `server/.../governance/PlatformGovernanceController.java`.
- **Today:** Health correctly reports translation backlog (11,402 strings) but never flags dangling references after retirements (E20/Q7).
- **Improvement:** Add checks: retired-but-referenced entities, templates whose currentPublishedVersion is retired, categories with only retired items. Each check gets a guided fix (deep link to the exact list filtered to offenders).
- **Enterprise look/use:** Health page becomes a task list grouped by severity with “Fix” buttons landing on pre-filtered master lists; fixing items ticks checks off live. Currently it is a report; make it a repair console.

### IMP-18 [P2][M] Dashboard: reconcile Flow card with Jobs-by-status; range control responsive
- **Files:** `features/dashboard/dashboard_page.dart`, `dashboard_sections.dart`; `server/.../localization/PlatformDashboardService.java`.
- **Today:** Flow shows Created `0 +37` while Jobs-by-status sums 37 (known D-A2 family, re-verified Q3); 390px range control clips “30D”.
- **Improvement:** Flow totals use the same range predicate as the breakdown (count in-range explicitly, show “37 in last 14d”); range control scrolls/wraps at 390px.
- **Enterprise look/use:** Every number on the dashboard carries its denominator + range (“37 jobs · last 14 days”) and hovering a bar highlights the matching breakdown rows — numbers that agree by construction.

### IMP-19 [P2][S] Profile: sessions view + 2FA enrolment status
- **Files:** `features/profile/profile_page.dart`; `server/.../identity/api/AuthController.java` (2FA endpoints exist).
- **Today:** Profile shows account + language + password change; active sessions/TOTP status invisible despite backend support.
- **Improvement:** “Active sessions” list (device, signed-in, revoke) and TOTP status/enrol CTA for admins.
- **Enterprise look/use:** Security section like GitHub settings: current session highlighted, others revocable; TOTP card with enrol button for platform/workshop admins. Directly supports IMP-09’s approver identity.

## 6. Workshop Admin — Jobs, Staff, Templates, Notifications, Settings

### IMP-20 [P1][M] New-job form: inline VIN validation + required-field honesty
- **Files:** `client/apps/workshop_admin_app/lib/src/features/jobs/*` (job create form); `server/.../jobs/api/*` (validation).
- **Today:** VIN/odometer are secretly required despite “Optional” labels (D-B3, re-verified); fake VIN only fails at submit (422 field error exists but late).
- **Improvement:** Mark truly-required fields; validate VIN format/checksum on blur with inline message; odometer numeric stepper.
- **Enterprise look/use:** Fields show required asterisks honestly; VIN field shows green check on valid entry before submit; submit button enables only when the form is valid (plus server errors still mapped to fields if any slip through).

### IMP-21 [P1][M] Job record: single timeline (status, assignments, submissions, report links)
- **Files:** workshop job detail screens (`features/jobs/*`); `server/.../jobs/api/WorkshopJobAdminController.java` (history endpoint exists).
- **Today:** Status trail, submissions, findings and report actions are spread across cards; pre-submission counts read 0 (D-FF-07).
- **Improvement:** One vertical timeline merging status history + submissions + link events; review header counts derive from the same assessment query as findings (fix D-FF-07 at source).
- **Enterprise look/use:** Timeline like Linear/GitHub activity: “E2E Tech saved Front Shocks — Defect (Major) · 2 photos”, “Approved by Admin A”, “Public link created”, each row expandable to the underlying evidence. The “2/2 assessed” header can never disagree with findings again.

### IMP-22 [P1][S] Staff: transfer wizard + disable consequences
- **Files:** workshop staff screens; `server/.../identity/api/PlatformHierarchyController.java` (transfer), `StaffController.java`.
- **Today:** Transfer exists (platform API, verified A→B→A) but is undiscoverable in workshop UI; disable has no consequence preview.
- **Improvement:** Staff member drawer with tabs (Jobs, Access, Actions: Reset password / Transfer / Disable) — transfer shows target-workshop picker with job-count warning in one direction only (platform-initiated for cross-workshop).
- **Enterprise look/use:** Member drawer pattern (Slack/Gmail admin): avatar, role, status, assigned jobs list, action buttons with consequence sheets (IMP-01 pattern for disable).

### IMP-23 [P1][S] Notifications: bulk read, filters, deep links
- **Files:** workshop notifications UI; `server/.../technician/api/TechnicianNotificationController.java` + workshop notifications endpoints (per-id read only).
- **Today:** List + per-item read work; no mark-all endpoint/UI (P2.4); payloads are JSON strings in row data.
- **Improvement:** “Mark all read”, type filters (Job assigned / Published / …), click navigates to the job; server returns typed payload fields.
- **Enterprise look/use:** Bell panel with tabs All/Unread, mark-all button, and rows that read as sentences (“Job JOB-44BCB545 published — view report”) instead of raw types.

### IMP-24 [P0][S] Settings: persist language + show “applies to” scope
- **Files:** workshop Settings screen (language list + change-password captured Q3); `PUT /i18n/me`.
- **Today:** Settings page looks complete (P2.5 covered visually in AUDIT.1) but scope (device vs account) and persistence-after-reload behaviour are not explained in UI.
- **Improvement:** Label language setting “Applies to your account on all devices”, show effective language + direction; password change shows requirement meter (already present 0/4 — keep) and session note (“other sessions stay signed in / are signed out” — match actual behaviour).
- **Enterprise look/use:** Settings cards with scope captions under each control; saves show a subtle “Saved” tick (optimistic with rollback toast on failure).

## 7. Technician app (390px primary)

### IMP-25 [P0][L] Offline-first done properly: visible queue, verified sync, real conflicts
- **Files:** `client/apps/technician_app/lib/src/features/sync/sync_screen.dart`, `sync_providers.dart`, `offline/sync_service.dart`, `offline/offline_store.dart`; `server/.../technician/TroubleInspectionService.java` (sync), `platform_sync_conflicts`.
- **Today:** Offline evidence sync never drains (D-C2); stale sync mutations apply silently, conflicts table empty (D-FF-11/E21). The queue exists but cannot be trusted.
- **Improvement:** Outbox pattern end-to-end: every mutation queued with idempotency key + baseVersion; reconnect drains in order with per-item status; server rejects stale baseVersion with 409 + field-level diff; conflict resolution UI (Mine/Theirs per field) already partly built (`conflict_diff.dart`) — wire it to real conflicts.
- **Enterprise look/use:** Sync screen becomes a mission-control list: Queued (3) / Failed (1) / Conflicts (1) sections with retry per item, “last synced 09:41”, and conflict cards showing side-by-side field diffs (Result: Mine=Defect vs Server=No Issue) with pick-one buttons. Field-tech trust comes from never losing work silently.

### IMP-26 [P0][M] Evidence rules: honour published rules; explain requirements before capture
- **Files:** `server/.../technician/TechnicianInspectionService.java` (`requirements()` hardcodes ≥1 video); `features/inspection/item_evidence_actions.dart`, `evidence_validation.dart`.
- **Today:** Rule minVideos=0 ignored (D-FF-03); technicians discover requirements only via save failures.
- **Improvement:** Server honours rule values exactly; item sheet header shows live requirement chips (“Defect needs 2 photos · 1 video”) that tick off as evidence is added.
- **Enterprise look/use:** Requirement checklist pinned at top of the sheet (like aviation checklists): items check themselves green as photos land; Save button label becomes “Save — requirements met” only when green. No failed-save surprises in the field.

### IMP-27 [P1][M] Measurement bands: live band preview while typing
- **Files:** `features/inspection/*` (measurement field), `inspection_models.dart` (`MeasurementBand`).
- **Today:** Band outcome appears after entry; server rejects mismatched result codes (good) but the UI suggestion path is the only guidance.
- **Improvement:** As the technician types, a horizontal band scale renders with a marker; crossing a boundary updates the suggested result chip + score instantly.
- **Enterprise look/use:** Like a fuel gauge: green/amber/red segments scaled to the item’s bands, needle at current value, caption “25 mm → Defect (Above 20 mm)”. Glanceable with gloves, no arithmetic.

### IMP-28 [P1][M] Markup editor: full-screen annotate with layer undo
- **Files:** technician evidence/markup screens (`features/inspection/item_evidence_actions.dart` and photo viewer).
- **Today:** Markup exists in demo history but was not re-traced in AUDIT.1; API path used captioned photos.
- **Improvement:** Full-screen editor: pinch-zoom, pen/highlighter/arrow tools, per-stroke undo/redo, save creates a derived “marked copy” linked to original (both kept).
- **Enterprise look/use:** Photo fills screen; bottom toolbar with 4 tools + undo; saving shows side-by-side original/marked thumbnails in the evidence strip with a “Marked” badge. Workshop report prints marked copy with original available on tap.

### IMP-29 [P1][S] Signature: undo/clear + typed fallback, large touch canvas
- **Files:** `features/review/signature_pad_surface.dart`, `signature_footer.dart`, `signature_page.dart`.
- **Today:** Drawn signature works (API-verified); undo/clear not exercised this wave.
- **Improvement:** Explicit Undo stroke / Clear buttons (44px), typed-name fallback where policy allows (SignatureRules methods exist), preview thumbnail on summary.
- **Enterprise look/use:** Canvas with faint baseline guides; footer shows [Undo] [Clear] [Use typed name] [Confirm signature]; summary shows signature thumbnail next to signer name + timestamp.

### IMP-30 [P1][S] Bay: agenda + workload balance for leads
- **Files:** `features/jobs/bay_home_page.dart`, `bay_board_body.dart`, `bay_filter_sheet.dart`.
- **Today:** Bay is personal (KPIs, Done today, next job) — good for technicians; leads have no workshop-wide agenda (workshop Overview is admin-side only).
- **Improvement:** Optional “Workshop today” agenda card (flagged by role): timeline of all jobs, overdue highlights, tap-to-open assigned job.
- **Enterprise look/use:** Vertical day timeline with time bubbles (already present in embryo at 1024 Arabic capture); overdue jobs in amber with “Reschedule” quick action for leads.

### IMP-31 [P2][S] Completed-board item tap + read-only sheet parity
- **Files:** `features/jobs/bay_board_body.dart`, `features/review/summary_*.dart`.
- **Today:** Tapping a completed item row does nothing; summary expansion is the only read path (D-FF-13).
- **Improvement:** Completed items open the same sheet in read-only mode (result, fields, evidence viewer) — one mental model for open/completed.
- **Enterprise look/use:** Identical sheet with a “Read-only — sent for review” banner and disabled controls; evidence thumbnails open the viewer. Consistency technicians already demonstrated they expect (open jobs behave this way).

## 8. Cross-cutting — API, auth, i18n, reports, data/ops

### IMP-32 [P0][M] OpenAPI completeness: errors, security, /r/* public surface
- **Files:** `server/.../shared/error/*` (ApiExceptionHandler), `reports/api/PublicReportController.java`; springdoc config.
- **Today:** 252 ops declare only 200/204; /r/* undocumented (A-FF-01/02).
- **Improvement:** Shared error responses on every op (401/403/404/409/422 with the standard envelope schema), per-op security (permitAll explicit), document public report endpoints (token param, no-auth note).
- **Enterprise look/use:** Generated SDKs/clients get typed errors; integrators see the public-report contract; Swagger UI shows lock icons per endpoint like Stripe’s API explorer.

### IMP-33 [P0][S] Standardise error envelope everywhere (kill the 500 default shape)
- **Files:** `server/.../shared/error/ApiExceptionHandler.java`; `masterdata/api/*` guide-images controller.
- **Today:** guide-images malformed → Spring-default 500 body (A-FF-04) while everything else uses the RFC7807-style envelope.
- **Improvement:** Catch-all handler for the standard envelope with traceId; validation on guide-image create (mime/size) → 422 field errors.
- **Enterprise look/use:** Every error toast in every app reads identically (“Image is required · Code: …”) and support can quote the traceId from user screenshots.

### IMP-34 [P1][M] Idempotency + pagination consistency
- **Files:** mutating controllers across `server/.../jobs/api`, `identity/api`, `templates/*`; list endpoints (items, notifications/paged).
- **Today:** Only 12 mutating ops declare Idempotency-Key; items list unpaginated (78 KB); notifications/paged accepts page=-1 (A-FF-07).
- **Improvement:** Idempotency-Key required on all POST creates (store-key pattern already exists for accounts); shared pagination validation (page≥0, 1≤size≤100) + cursor/limit on big lists.
- **Enterprise look/use:** Double-taps and retries are safe everywhere; lists stream with “Showing 50 of 312” + infinite scroll instead of payloads growing forever.

### IMP-35 [P0][S] Secrets & config: untrack run-backend secrets, per-environment keys
- **Files:** `run-backend.ps1` (lines 4–8), `server/src/main/resources/application*.yml`.
- **Today:** DB password, JWT secret, encryption key and seed password committed in plaintext (A-FF-10).
- **Improvement:** `run-backend.ps1` reads a gitignored `.env.local`; CI/dev docs inject via environment; rotate JWT + encryption keys; add pre-commit secret scan (gitleaks already runs in CI).
- **Enterprise look/use:** Developers copy `.env.example` (keys blank) — zero secret values in git history going forward; rotation is a config change, not a code change.

### IMP-36 [P1][M] i18n bundle: fetch once per session, cache by version
- **Files:** client UI-strings providers in all three apps (`workspace`-level uiStringsProvider); `server/.../uimessages/*` (UiMessageController).
- **Today:** Bundle requested 5× per page load (traced, A-FF-11); server also rewrites tracked i18n JSON resources at runtime (A-FF-12 parity failures).
- **Improvement:** Session-scoped memoised bundle fetch keyed by manifest version; server generates bundles to build output, never rewritten tracked files.
- **Enterprise look/use:** Page loads feel instant (no bundle fan-out), language switch still instant from cache; parity tests green on a clean tree.

### IMP-37 [P1][M] Public reports: branded domain + lifecycle in one place
- **Files:** `reports/api/PublicReportController.java`, `ReportService.java` (revoke reasons), `PublicBaseUrlGuard.java`; workshop report screens.
- **Today:** publicUrl host is `localhost` in dev (D-FF-12); rotate/revoke/unpublish are three similar actions in different spots.
- **Improvement:** Single “Sharing” panel on the job: current link (copy), QR, PDF toggle, Rotate link, Revoke with reason picker (PRIVACY/SECURITY/LEGAL/CUSTOMER_REQUEST/OTHER as friendly labels), expiry options.
- **Enterprise look/use:** Like Vercel/Drive sharing sheets: link row with copy button + status pill, danger zone grouped at bottom with reason select. Customers see reports on the workshop’s branded domain instead of localhost mechanics leaking through.

### IMP-38 [P1][M] Config-health + audit as operations console (scheduled exports, alerts)
- **Files:** `features/governance/config_health_page.dart`, `features/audit/audit_page.dart`; governance/audit services.
- **Today:** Health is a snapshot report; audit export is manual per-click.
- **Improvement:** Health checks on a schedule with trend (backlog count over time); audit export presets (daily CSV to storage/email) with completion log.
- **Enterprise look/use:** Ops home widgets: “Translation backlog 11,402 (+38 today) [Open desk]”, “Last audit export 06:00 · 12 MB [Download]”. Compliance evidence becomes automatic instead of archaeology.

### IMP-39 [P2][L] Command palette + keyboard-first power flows (desktop apps)
- **Files:** platform/workshop shells (`platform_shell.dart` successors), routers.
- **Today:** Mouse-coordinate navigation only; keyboard support is browser-default tabbing (focus ring verified Q3).
- **Improvement:** Cmd/Ctrl-K palette: jump to any screen/job/workshop/template by name/reference; “g j / g t” style shortcuts; visible keyboard hints.
- **Enterprise look/use:** Linear/Raycast pattern: palette with fuzzy search, recent items, and actions (“New job”, “Open audit”). Admins live in it all day; support can reproduce any screen in two keystrokes.

### IMP-40 [P2][M] Test-data hygiene tooling for QA (disposable tenants)
- **Files:** `tools/qa/audit/*` (this audit’s drivers), seed endpoints.
- **Today:** QA creates real objects that cleanup must chase (undeletable category, jobs with no delete, 11.5k backfill jobs from one empty POST).
- **Improvement:** QA namespace conventions already used (`AUDIT-`/`E2E-` prefixes) plus: soft-delete/retire in bulk for test tenants, backfill scope guardrails (IMP-14), and a nightly purge job for objects older than X with the prefix.
- **Enterprise look/use:** QA runs against a disposable tenant/database refreshed nightly; findings reference stable seeded IDs instead of accumulated debris. (Supports Q7 replay work: scratch-DB replay needs a privileged — but throwaway — database grant in CI.)

---

## 9. API & UI gap register (added on request — every known gap, module × file)

### API gaps

| # | Module | File(s) | Gap | Impact | Fix (see IMP) |
|---|---|---|---|---|---|
| GAP-A1 | Reports/public | `server/.../reports/api/PublicReportController.java` | `/r/*` public endpoints (page/pdf/photo/video/vehicle-photo) absent from OpenAPI (252 documented vs 259 code routes) | Clients/integrators cannot discover the customer surface | IMP-32 |
| GAP-A2 | All APIs | springdoc config + every controller | All 252 ops declare only 200/204; no 401/403/404/409/422 documented; no per-op security (global bearer only) | Error handling must be reverse-engineered; permitAll endpoints indistinguishable | IMP-32 |
| GAP-A3 | Translations | `localization/api/PlatformContentTranslationController.java` | No per-item/per-entity generate endpoint (bulk backfill + UI Generate-50 only); empty-body backfill defaults to ALL languages/types → 11,551 jobs (A-FF-03) | Cannot regenerate one string safely; mass-enqueue footgun | IMP-14 |
| GAP-A4 | Translations | `ContentTranslationService` write/review | Create-time translations dropped beyond EN (D-FF-05) | Authors must redo work in desk | IMP-04 |
| GAP-A5 | Identity | `identity/HierarchyService.java` (WorkshopRole enum), `PlatformHierarchyController.java` | No way to create a second PLATFORM_ADMIN (role rejected) → maker-checker approval dead-end (D-FF-02) | Platform template publishing impossible single-admin | IMP-09 |
| GAP-A6 | Identity/workshops | `tenancy/api/PlatformController.java` deactivate | Empty reason accepted; disabled-workshop admin sign-in still succeeds (A-FF-05/D-FF-01) | Deactivation does not mean locked out | IMP-01 |
| GAP-A7 | Jobs | `jobs/api/WorkshopJobAdminController.java` | No job delete (only cancel/close lifecycle); no bulk job actions | Test/erroneous jobs accumulate forever | IMP-40 (test tenants) + backlog: bulk cancel with reason |
| GAP-A8 | Notifications | workshop/tech notification controllers | No mark-all endpoint (per-id read only) | UI cannot offer inbox-zero actions | IMP-23 |
| GAP-A9 | Reference/i18n | `reference/api/ReferenceController.java`, `localization/api/I18nController.java` | Unknown code/entity handling inconsistent: 200-zero-filled vs 422 vs 404 by family (A-FF-06) | Clients cannot rely on 404 semantics | Standardise (S) |
| GAP-A10 | Lists/pagination | items list, notifications/paged | Items list unpaginated (78 KB full payload); paged endpoint accepts page=-1/size=101 (A-FF-07) | Payload grows unbounded; bounds unenforced in places | IMP-34 |
| GAP-A11 | Idempotency | mutating controllers (127 ops) | Idempotency-Key only on 12 ops; double-submit safety uneven | Duplicate creates on retry/double-click possible outside covered paths | IMP-34 |
| GAP-A12 | Governance | `governance/PlatformGovernanceController.java` | Config health never flags dangling references after retire (E20/Q7) | Broken refs invisible to ops | IMP-17 |
| GAP-A13 | Audit | `identity/api/PlatformHierarchyController.java` (audit-events) | Search by job reference misses assessment/sign/publish events (UUID-only metadata, D-FF-08); actor filter needs userId not email | Compliance searches silently incomplete | IMP-16 |
| GAP-A14 | Evidence rules | `technician/TechnicianInspectionService.java` `requirements()` | Published minVideos ignored (hardcoded ≥1, D-FF-03) | Platform cannot configure photo-only items | IMP-26 |
| GAP-A15 | Sync | `technician/TechnicianInspectionService.java` sync path | Stale-baseVersion mutations applied, no conflict recorded (D-FF-11; DB conflicts=0) | Silent last-write-wins data loss risk offline | IMP-25 |
| GAP-A16 | Errors | `masterdata/api/*` guide-images | Malformed create → 500 Spring-default envelope (A-FF-04) | Inconsistent client error handling | IMP-33 |
| GAP-A17 | Documents | `documents/PlatformDocumentTypeController.java` | No auto-code (422 CODE_REQUIRED, D-FF-09); retired type still listed on old job documents | Authoring friction; retire semantics confusing | IMP-12 |
| GAP-A18 | Master data | `masterdata/MasterContentService.java` retireCategory | Category undeletable after items retired (count includes retired, D-FF-10) | Taxonomy cleanup impossible | IMP-06 |

### UI gaps

| # | Module | File(s) | Gap | Impact | Fix (see IMP) |
|---|---|---|---|---|---|
| GAP-U1 | Platform items | `features/master_library/master_library_screen.dart` | Three duplicate “In review” chips (1440+390) | Filter confusion | IMP-08 |
| GAP-U2 | Platform dashboard | `features/dashboard/*` | Flow totals contradict breakdown (0 +37, D-A2 family re-verified); header counts ambiguous | Numbers not trusted in exec reviews | IMP-18 |
| GAP-U3 | Platform (all lists) | list screens + providers | API-down/abort → skeleton forever, no error/retry (D-34 family, reproduced on platform Workshops Q3) | Users cannot distinguish loading vs dead backend | Error-state pattern (see IMP-17/21): skeleton → timeout → error card with Retry |
| GAP-U4 | Responsive (390px) | dashboard range control, items tabs, workshop job chips | Horizontal clipping: “30D”, “Inspection Te…”, “Approved” cut off | Mobile admins lose controls | IMP-09 responsive pass: scrollable chip rows + wrapping segmented controls (S) |
| GAP-U5 | Item edit | `features/master_library/item_edit_page.dart` | Standard Spec shows derived band text, authored text displaced (A-FF-13) | Wrong text visible to authors | IMP-05 |
| GAP-U6 | Technician board | `features/jobs/bay_board_body.dart` | Completed-job item rows don’t open read-only sheet (D-FF-13) | Extra taps via summary to read own work | IMP-31 |
| GAP-U7 | Technician i18n | technician locale bundles | FR partial: several strings stay English (“Done today”, “4 unread”); sign-in AR toggle didn’t flip chrome (FULLFLOW) | Mixed-language screens erode trust | Locale completeness gate in CI (parity test already exists — extend to runtime strings) (S/M) |
| GAP-U8 | Technician evidence | `features/inspection/*` | No live requirement checklist / band gauge while capturing (requirements discovered on failed save) | Field rework, glove-unfriendly retries | IMP-26/27 |
| GAP-U9 | Technician sync | `features/sync/*` | Queue trust gap: offline drain broken (D-C2), conflicts never surface (D-FF-11) | Field data loss risk | IMP-25 |
| GAP-U10 | Workshop review | workshop job review widgets | Pre-submission assessed/evidence counts read 0 (D-FF-07) | Admins misread progress mid-inspection | IMP-21 |
| GAP-U11 | Desktop apps (perf) | uiStrings providers (all apps) | i18n bundle fetched 5× per page load (traced Q4) | Wasteful, slower cold loads | IMP-36 |
| GAP-U12 | Workshop settings/notifications | settings + bell panel | No mark-all-read; payloads raw JSON types; settings scope unexplained | Inbox never reaches zero; settings anxiety | IMP-23/24 |
| GAP-U13 | Keyboard/a11y | shells + forms | Focus ring works, but no command palette/shortcuts; screen-reader names and Escape/Enter flows unverified | Power users mouse-bound; a11y unknown | IMP-39 + a11y sweep (P2) |

---

## 10. AUDIT.2 additions (IMP-41+, appended — do not renumber above)

### IMP-41 [P1][M] Clean-install CI job: flyway migrate on empty DB + seed-twice assert
- **Files:** `.github/workflows/ci.yml` (java job), `server/pom.xml` (flyway plugin if added).
- **Today:** Replay blocked locally for app-user privileges (audit2/MIGRATION.md); proof relies on boot-twice side effects in CI.
- **Improvement:** Dedicated step: fresh schema → `flyway migrate` (timed) → assert 92 applied → boot app → seed counts → restart → assert unchanged.
- **Enterprise look/use:** Release pipeline shows a “Clean install” check with duration + migration count; upgrades become provable instead of assumed.

### IMP-42 [P1][S] A11Y: live-region counters, icon-button labels, chip contrast fix
- **Files:** palette tokens (success text FF15803D → darker), Bay/inbox counters, icon buttons across apps (152 IconButton sites, ~30% tooltip-adjacent per AUDIT.2 scan).
- **Today:** Success chip text contrast 4.48:1 (AA fail by 0.02); counters not live regions; most icon buttons lack tooltips/semantics labels.
- **Improvement:** Darken success token; add `Semantics(liveRegion: true)` to KPI/badge counters; tooltip + semanticsLabel on every icon-only button (lint rule).
- **Enterprise look/use:** Screen-reader users hear “3 jobs, 1 overdue” updates and every icon announces its action; chips pass AA in light/dark.

### IMP-43 [P0][S] i18n go-live gate: no LIVE language at ~100% English
- **Files:** `server/.../localization/LanguageReadinessService.java`, `PlatformLanguageController.java` (go-live), languages UI.
- **Today:** DE is LIVE with 99.8% English-identical bundles (A2-NEW-03); FR leaves visible English strings.
- **Improvement:** Go-live/blocked computation includes identical-to-source ratio ceiling (e.g. >90% identical = not ready) + visible-string completeness for sign-in/bay keys.
- **Enterprise look/use:** Language card shows “German — Blocked: 99.8% English” with a task list; picker hides blocked languages. Honest localisation instead of labelled English.

### IMP-44 [P0][S] Version window: increment version on first assessment save
- **Files:** `server/.../technician/TechnicianInspectionService.java` (assess + sync apply paths).
- **Today:** Create-vs-create lost update: two writers at baseVersion=0 both succeed (A2-NEW-01); sync path shares the window.
- **Improvement:** First save sets version=1 (or compares serverRevision), so the second writer at baseVersion=0 gets 409/conflict.
- **Enterprise look/use:** Second technician sees “Changed by you on another device — review” instead of silently overwriting; no field data loss.

### IMP-45 [P0][M] Conflict detail DTO: return client + server payloads for diff UI
- **Files:** `server/.../technician/api/TechnicianInspectionController.java` (conflict detail), `client/.../features/sync/conflict_diff.dart`.
- **Today:** Resolve works (USE_SERVER verified) but detail DTO lacks payloads — resolution is blind (OBS-42).
- **Improvement:** Detail returns both assessment payloads (parsed field values) so the diff screen can render field-level Mine/Theirs.
- **Enterprise look/use:** Conflict card shows per-field diffs with pick-one toggles (Dropbox/Google Docs conflict pattern), then Resolve applies chosen fields.

### IMP-46 [P1][S] Eager checklist snapshot at job creation (or documented lazy semantics)
- **Files:** `server/.../jobs/*` (job create + checklist materialization).
- **Today:** `platform_job_checklists` row absent until first technician fetch (A2-NEW-05); DB audits undercount new jobs.
- **Improvement:** Materialize snapshot synchronously at create (transactional with job row).
- **Enterprise look/use:** Job creation response includes snapshot hash (already does) and DB audits/support queries see the snapshot immediately — “created” means fully persisted.

### IMP-47 [P1][S] Delivery: surface test-recipient allowlist + channel readiness in settings
- **Files:** `server/.../delivery/*`, workshop report/delivery UI.
- **Today:** Send fails 403 “only configured test recipients” with no discovery path (A2-NEW-04); SMS/WhatsApp show unavailable without explanation.
- **Improvement:** Delivery-channels response includes configured test recipients (masked) + per-channel readiness reason; UI shows it in the send sheet.
- **Enterprise look/use:** Send sheet lists “Test mode: deliveries go to a2.customer@…” with channel pills (Email ready · SMS not configured) instead of a dead-end 403.

### IMP-48 [P1][S] Language readiness: unify/label the two content denominators
- **Files:** `server/.../localization/LanguageReadinessService.java`; languages page + translation desk headers.
- **Today:** Languages page says Content 0/2124 while desk holds thousands REVIEWED (A2-NEW-06).
- **Improvement:** Label metrics precisely (“Approved for live” vs “Reviewed”) on both surfaces, or compute one definition.
- **Enterprise look/use:** One vocabulary everywhere: Reviewed → Approved-for-live → Live, with counts that funnel visibly instead of contradicting.

### IMP-49 [P2][S] Document-type create: show generated code live + post-create activation guidance
- **Files:** `features/documents/document_types_page.dart`; `documents/PlatformDocumentTypeController.java`.
- **Today:** UI dialog hides code generation (dash placeholder) and lands new types in DRAFT with no next-step guidance (OBS-12); API-direct requires explicit code (A2-NEW-02).
- **Improvement:** Live slug preview under Label; server slugifies when code omitted; success toast offers “Activate now”.
- **Enterprise look/use:** Stripe-style creation: name → code preview → save → “Draft created · Activate to include in new reports [Activate]”.

### FIX.1 outcomes (2026-12-13)
- **IMP-35 (secrets): DONE** — rotated to gitignored `server/.env.local`, fail-loud loaders, key-ring decrypt; commits `1956a20d`. Residual: old values in git history (revoked/dead; filter-repo needs approval), CI ephemeral service creds + TestCredentials seed password remain by design.
- **IMP-41 (clean-install CI): PARTIAL** — still boot-twice in CI (no dedicated flyway-migrate job added); local replay unblocked for root-capable environments (`admin` root exists locally but was already in tracked scripts pre-FIX.1 — moved to env file; scratch-DB replay now possible for an operator with root, not re-run in FIX.1).
- **IMP-14 (backfill composer): PARTIAL** — empty-scope 400 guard done (`d25bbf9f`); per-item/per-entity generate endpoint still missing (GAP-A3 open).
- **IMP-01 (deactivate consequences): DONE** — reason required + audit + disabled sign-in 403 + existing-token 401 (`eaf6ebec`). Consequence-count sheet in UI still future work.
- **IMP-43 (i18n go-live gate): DONE (gate half)** — DE demoted to SETUP (V159 `0a5cb1bd`), create→SETUP, go-live readiness-gated. Translating DE to actually pass the gate remains content work.
- Also closed: **A2-NEW-01** lost update (`d8fa5165`, insert-at-version-1 + unique-constraint conflict recording) — beyond the original IMP list, see audit2/CONCURRENCY.md.

### FIX.2 outcomes (2026-12-13)
- **IMP-09 (second approver): DONE (core)** — platform admins can create/list/disable other platform admins (`2c949c2c`: POST/GET `/api/v1/platform/admins`, PATCH `/{id}/disable` with LAST_PLATFORM_ADMIN guard, `PLATFORM_ADMIN_CREATED` audit, seeded `platform.b`, Profile → Administration → Platform admins UI). Residual future work: approvals inbox with ageing/diff viewer (IMP-09b) not built; TOTP enrolment for new admins follows the existing admin flow.
- **IMP-32 (OpenAPI completeness): DONE** — `OpenApiCustomizer` documents 400/401/403/404/409/422/500 + shared ProblemDetail schema (code/messageKey/traceId) on all 255 API ops, domain codes documented, `/r/*`+`/report/*` explicit under “Public reports” (`0873c487`); `OpenApiContractTest` fails future ops without error docs. Per-op security beyond the global bearer + explicit public `/r` remains future polish.
- **GAP-U3 (skeleton-forever): DONE** (`4c991155`) — full `.when` sweep; add-language catalog + translation failed-jobs sheets gained retryable `PtError`; six raw `error.toString()` messages normalized to the localized message. Technician/workshop apps untouched (no GAP-U3 entries).
- **Housekeeping:** tracked `.pyc` removed + `*.pyc` gitignored; CI MySQL service credentials generated per run (no literals in repo) (`9c085ffe`). Evidence: `audit2/FIX2-VERIFY.md`, `audit2/evidence/fix2/FIX2-verify.json`.
- **Left for FIX.3:** offline transport drain (D-FF-11/D-C2), guide-images 500 envelope (A-FF-04/IMP-33), minVideos rules (D-FF-03), translation authoring (D-FF-04/05), approvals inbox/diff (IMP-09b/10).

### FIX.3 outcomes (2026-12-13)
- **IMP-25 (offline-first): DONE (drain core)** — 415 root cause fixed at the drain call site (octet-stream contract), assessments-before-evidence ordering with conflict-skipped evidence, sha-resume idempotency, conflict recording (`ac89da76`). Residual: field-level conflict diff UX polish beyond existing resolve flows.
- **IMP-26 (evidence rules): DONE** — published minimums enforced exactly incl. zeroes, per-result rules, field-specific photo/video messages; client requirement mirrors server (`c70dbc26`). Requirement chips already existed client-side and now reflect true rules.
- **IMP-33 (one envelope): DONE for multipart** — malformed/missing/oversized multipart → standard ProblemDetail (400 BAD_MULTIPART / 413 UPLOAD_TOO_LARGE) (`b48e24cd`). Guide-image mime/size field validation (422) was pre-existing service behavior, unchanged.
- **IMP-03 (publish gate all-at-once): DONE (aggregation + links)** — one 409 lists every blocker (ITEM+ISSUE_FIELD, TEMPLATE+items) with state; platform dialog renders all rows each with its own desk deep link (`4834862e`). Residual: readiness drawer with per-string Generate/Write actions.
- **IMP-04 (persist create-time translations): DONE** — translations map + legacy *Ar fields persist as PENDING_REVIEW rows visible in the desk (`4834862e`).
- **IMP-47 (delivery allowlist): DONE (FIX.4)** — see FIX.4 outcomes below.
- **A-FF-01 follow-up:** known-but-revoked/rotated/expired public links now answer branded **410** (unknown stays 404; binaries bodyless 410) (`20087e51`).
- Evidence: `audit2/FIX3-VERIFY.md`, `audit2/evidence/fix3/FIX3-verify.json`.

### FIX.4 outcomes (2026-12-13)
- **IMP-09 (approvals inbox): DONE** — `?status=PENDING_APPROVAL` filter (400 `INVALID_STATUS_FILTER` otherwise) + additive submitter fields on `TemplateSummaryDto`; templates index pending chip/rows with diff counts; builder version diff (categories by id, items by itemVersionId); self-submitted actions disabled in UI (server 409 unchanged) (`0ff186c0`).
- **IMP-47 (delivery allowlist surfacing): DONE** — `GET /api/v1/workshop/delivery/readiness` (channels, enforced flag, counts only, last outcome, optional per-job verdicts); Settings Delivery card; send-sheet blocked banner with served reason + disabled submit (`c9abd248`).
- **IMP-03 (readiness drawer generate): DONE** — per-string `POST .../{lang}/generate` (MACHINE/PENDING_REVIEW only, audited, idempotent, 409 `TRANSLATION_ALREADY_REVIEWED`, 503 `TRANSLATION_PROVIDER_UNAVAILABLE`/`..._OUTPUT_INVALID`); blocker-dialog rows gain tonal Generate+Write with busy/result/error states, footer primary kept sole (`6013473c`). GAP-A3 closed.
- **IMP-25 (conflict diff polish): DONE** — labelled rows (result/severity/score/band result, per-index measurements with unit+band verdict, per-value issue fields, notes EN/AR, reason), unknown fields humanized, header changed-count, highlight-only-differing at 390px/RTL/200% (`9af036a9`).
- Evidence: `audit2/FIX4-VERIFY.md`, `audit2/evidence/fix4/FIX4-verify.json` (all live re-runs PASS; full-suite determinism fix `23215901`).
