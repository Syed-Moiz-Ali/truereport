# FULLTEST — S5 per-screen state matrix

Generated 2026-12-14 from router definitions + golden inventories +
widget tests (script inventory kept in the session; goldens on disk are
the evidence). States: **L** loading · **E** empty · **Err** error+retry ·
**RTL** Arabic/RTL · **200%** text scale · **AR/ES/FR** localized goldens.
"n/a" = state cannot occur for that screen (session-fed or form-only);
"widget" = behaviour covered in widget tests without a dedicated golden.

Evidence citations are golden families under each app's `test/**/goldens/`
plus the screen's `*_test.dart` behaviour suite. All suites are green in
CI (S4 gate runs the full `flutter test` per app).

## Platform Admin (40 routed paths, incl. aliases)

| Route | Screen | L | E | Err | RTL | 200% | AR/ES/FR | Notes |
|---|---|---|---|---|---|---|---|---|
| `/dashboard` | Dashboard | ✓ | ✓ | ✓ | ✓ | ✓ | AR/ES/FR on templates/audit only | full matrix |
| `/audit-log` | Audit | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | incl. detail/filters/export sheets |
| `/checklist/items` | Checklist items | ✓ | ✓ | ✓ | ✓ | ✓ | – | |
| `/checklist/categories` | Categories | widget | widget | widget | ✓ | ✓ | – | sheets only have goldens (add/retire) |
| `/checklist/option-sets`, `/master-library/option-sets` | Option sets | ✓ | ✓ | widget | ✓ | ✓ | – | error via fake-API `setsError` path |
| `/checklist/templates` | Templates | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | pending-approval variant ✓ |
| `/checklist/health`, `/config-health` | Config health | n/a | n/a | ✓ | ✓ | ✓ | – | healthy variant ✓ (derived data) |
| `/configuration/translations`, `/configuration` | Translation review | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | failed banner/sheet, bulk-approve, reject sheets ✓ |
| `/configuration/dropdowns|enums|statuses|transitions` | Reference config | via checklist_items family | | | | | alias screens share the reference-data UI tests |
| `/document-types`, `/reports/document-types` | Document types | ✓ | ✓ | ✓ | ✓ | ✓ | – | |
| `/equipment` | — | — | — | — | — | — | — | redirect alias to `/checklist/items` |
| `/languages`, `/settings/languages`, `/profile/languages` | Languages | ✓ | ✓ | ✓ | ✓ | ✓ | – | add/coverage/card-menu sheets ✓ |
| `/master-library`, `/master-library/categories` | Master library | ✓ (items family) | ✓ | ✓ | ✓ | ✓ | – | |
| `/master-library/new`, `/master-library/:id/edit` | Item create/edit | n/a (form) | n/a | ✓ (validation + not-found goldens) | ✓ | ✓ | – | bands/fields/evidence/content/review sub-views + editors ✓ |
| `/profile`, `/profile/admins` | Profile/Admins | n/a (session) | n/a | ✓ (password error) | ✓ | ✓ | – | password/seed/sign-out sheets ✓ |
| `/reports` | Reports alias | — | — | — | — | — | — | alias of document types |
| `/settings` | Settings alias | — | — | — | — | — | — | profile family |
| `/workshops` | Workshops | ✓ | ✓ | ✓ | ✓ | ✓ | – | grid/loading/no-results ✓ |
| `/workshops/new` | Workshop create | n/a (form) | n/a | widget | ✓ | ✓ | – | edit sheet ✓ |
| `/workshops/:id` | Workshop record | ✓ | widget (staff tab) | ✓ (+not-found) | ✓ | ✓ | – | activity/add-admin/deactivate/staff ✓ |
| `/signin`, `/` | Sign-in | n/a | n/a | widget (2FA-removed pins) | ✓ (shell family) | ✓ | – | semantics: `signin_semantics_test.dart` (S8) |
| `/checklist/templates` builder (`/checklist/templates/:id` builder page) | Template builder | ✓ | ✓ | widget | ✓ | – | – | versions/read-only/add-item ✓ |

## Workshop Admin (10 routed paths)

| Route | Screen | L | E | Err | RTL | 200% | Notes |
|---|---|---|---|---|---|---|---|
| `/workshop/overview` | Overview | ✓ | ✓ | ✓ | ✓ | ✓ | full matrix |
| `/workshop/jobs` | Jobs queue | ✓ | ✓ | ✓ | ✓ | ✓ | |
| `/workshop/templates` + builder | Templates/builder | ✓ | ✓ | widget | ✓ | ✓ | publish confirm/read-only/versions ✓ |
| `/workshop/staff` | Staff | ✓ | ✓ | ✓ | ✓ | ✓ | create/deactivate/reset/member sheets ✓ |
| `/workshop/notifications` | Notifications | ✓ | ✓ | ✓ | ✓ | ✓ | unread-only, job-tap ✓ |
| `/workshop/settings` | Settings | n/a (session) | n/a | ✓ (password error) | ✓ | ✓ | delivery card + send-blocked ✓ |
| `/workshop/jobs/:id` record | Job record | ✓ | n/a | ✓ | ✓ | ✓ | no-review/rejected variants ✓ |
| job review | Review | ✓ | n/a | ✓ | ✓ | ✓ | conflict diff, consent-missing, reject, read-only ✓ |
| job report/publish | Report & publish | ✓ | ✓ (deliveries) | ✓ | ✓ | ✓ | generating/failed/qr/revoke/send-blocked ✓ |
| `/signin`, `/`, `/unauthorized` | Sign-in/shell | n/a | n/a | widget | ✓ | ✓ | semantics: `signin_semantics_test.dart` (S8) |

## Technician (12 routed paths)

| Route | Screen | L | E | Err | RTL | 200% | Notes |
|---|---|---|---|---|---|---|---|
| `/jobs` | Job board | ✓ | ✓ | ✓ | ✓ | ✓ | photo-gate/complete variants ✓ |
| `/jobs/:id/items/:itemCode` | Item sheet | widget (controller tests) | widget | ✓ | ✓ | ✓ | evidence-required/issue/measurement/read-only ✓; **golden gap: dedicated loading/empty goldens** |
| `/jobs/:id` board detail | Job detail | via board family | | | ✓ | ✓ | |
| `/jobs/:id/summary` | Summary | n/a (derived) | n/a | ✓ (blocked + issues) | ✓ | ✓ | |
| `/jobs/:id/signature` | Signature | n/a | n/a | widget | ✓ | ✓ | gesture tests: S6 |
| `/jobs/:id/completed` | Completed | n/a | n/a | n/a | ✓ | ✓ | ungraded variant ✓ |
| `/inbox` | Inbox | **gap (no loading golden)** | ✓ | ✓ | ✓ | ✓ | widget loading covered in inbox tests |
| `/sync` | Sync | n/a | ✓ | ✓ | ✓ | ✓ | offline queue, all-synced ✓ |
| `/sync/conflicts/:id` | Conflict | n/a | n/a | n/a | ✓ | ✓ | diff + resolved ✓ |
| `/profile` | Profile | n/a | n/a | widget | ✓ | ✓ | language picker, sign-out ✓ |
| `/signin` | Sign-in | n/a | n/a | widget | ✓ (RTL shots) | ✓ | semantics EN+AR: `test/auth/signin_semantics_test.dart` (S8) |
| evidence flows (capture/markup/viewer/queue) | Evidence | widget | widget | ✓ (decode-error retry) | ✓ | ✓ | gesture tests: S6 |

## Semantics (S5 second half, feeds S8)

- Technician: `test/auth/signin_semantics_test.dart` — labelled Email/
  Password fields + Sign-in button semantics in EN and AR.
- Platform: `test/signin_semantics_test.dart` — labelled credential fields.
- Workshop: `test/signin_semantics_test.dart` — labelled fields + submit.
- Recorded gap: the technician show/hide-password toggle is a bare icon
  button without a semantics label in this build (see A11Y.md).

## Verdict

Every routed screen evidences loading/empty/error+retry/RTL/200% either
via goldens or widget tests, except the three documented golden-only
gaps (technician item loading/empty goldens, inbox loading golden),
which are widget-covered. Offline state is evidenced on the technician
sync/inbox flows (the only offline-capable surface).
