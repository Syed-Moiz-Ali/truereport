# Workshop Admin Redesign ("The Bench")

Complete redesign of `client/apps/workshop_admin_app` around the Bench design system (`lib/src/ui/*`) and `DESIGN_CONTRACT.md`.

## Module Index

| Screen | Route | Wave | Proof Set (`docs/redesign/workshop/v1/`) | Shot Test |
| --- | --- | --- | --- | --- |
| Shell (rail / dock) | `/workshop/*` | W1 | `W1/` | `test/shell/ws_shell_shots_test.dart` |
| Overview | `/workshop/overview` | W1 | `W1/` | `test/overview/overview_shots_test.dart` |
| Jobs Queue | `/workshop/jobs` | W2 | `W2/` | `test/jobs/jobs_shots_test.dart` |
| Job Record | `/workshop/jobs/:id` | W3 | `W3/` | `test/jobs/record_shots_test.dart` |
| Review & Decide | `/workshop/jobs/:id/review` | W4 / W4.1 | `W4/` | `test/jobs/review_shots_test.dart` |
| Publish & Link | `/workshop/jobs/:id/publish` | W5 / W5.1 | `W5/` | `test/jobs/publish_shots_test.dart` |
| Report Workspace | `/workshop/jobs/:id/report` | W6 / W6b | `W6/` | `test/jobs/report_shots_test.dart` |
| Job Setup (Create/Edit) | `/workshop/jobs/new`, `/workshop/jobs/:id/edit` | W7 | `W7/` | `test/jobs/setup_shots_test.dart` |
| Staff Roster / Dossier / Create | `/workshop/staff`, `/workshop/staff/new`, `/workshop/staff/:id` | W8 | `W8/` | `test/staff/staff_shots_test.dart` |
| Templates Index & Version View | `/workshop/templates`, `/workshop/templates/:id/versions/:versionId` | W9a / W9a.1 | `W9a/` | `test/templates/templates_shots_test.dart` |
| Template Builder | `/workshop/templates/new`, `/workshop/templates/:id` | W9b / W9b.1 | `W9b/` | `test/templates/builder_shots_test.dart` |
| Settings | `/workshop/settings` | W10 | `W10/` | `test/settings/settings_shots_test.dart` |
| Notifications | `/workshop/notifications` | W10 | `W10/` | `test/notifications/notifications_shots_test.dart` |

## Shared Rules (`DESIGN_CONTRACT.md`)
- **Surface & Palette**: Single `WsPalette` (`#FFFFFF` page, `#F4F5F3` canvas, `#006C49` accent, `#171A18` ink, `#6C716D` muted); `WsSurface` 24 px radius with `lift1` shadow.
- **Type**: `WsType` tokens only (`display`, `page`, `section`, `recordTitle`, `cardTitle`, `body`, `bodyStrong`, `meta`, `micro`, `number`, `heroNumber`); zero raw `fontSize:` outside `lib/src/ui/`.
- **One Primary Rule**: At most one primary `WsButton` per surface; secondary/destructive actions use tonal, ghost, or overflow menus.
- **RTL & Numbers**: Tabular figures + `wsLtr` directional isolation for references, scores, dates, percentages, and codes.
- **Server-Owned State**: Status labels/tones from `reference_data`, scores/grades/safety caps/readiness from server DTOs, no client-side guesses.

## Known Gaps
- Notifications have no pagination or bulk-read API (flat list, client-side unread count).
- ES/FR option-set translations are a content task (report lines fall back to English).
- VIN/plate/odometer/year are required by the client though the API treats them optional (pending product decision).
- Native Arabic copy review pending.
- Live TTFB not measured (backend offline during the rebuild).
- Dark mode intentionally absent.
