# Platform Admin Redesign — W0 Audit & Baseline

## 1. Locked Direction, Shell Rule, and Wave Plan
- **Direction**: **Control Room** — one shared `Pt*` UI kit (`PtPalette`, `PtType`, `PtShape`, `PtSurface`, `PtField`, `PtPill`, `PtBanner`) replacing the four diverging local token sets.
- **Shell rule**: Persistent navigation **rail at `>= 1024` px**; compact **dock below `1024` px**.
- **10-Wave Plan**:
  - **W0**: Test harness, baseline screenshots (`390` / `1440`), dead-code removal, palette audit & ratchet.
  - **W1**: Control Room UI kit (`Pt*`), adaptive shell (rail `>=1024` / dock `<1024`), sign-in.
  - **W2**: Dashboard rebuild.
  - **W3**: Workshops index, create/edit form, and detail workspace.
  - **W4**: Master checklist library (items, item editor, categories, option sets).
  - **W5**: Master templates index & template builder.
  - **W6**: Config health & report document types.
  - **W7**: Translation review & languages.
  - **W8**: Profile, audit log, and `ReferenceTransitionsScreen` decision (rebuild & expose vs delete).
  - **W9**: Final sweep, zero-ratchet hygiene/i18n/a11y parity, evidence pack & handover.

## 2. Route Inventory & Screen Sizes
All 18 active routes (plus `/configuration/transitions` redirect and 404) are verified in `test/route_matrix_test.dart`. Baseline screenshots were captured at `390x844` and `1440x900` in `docs/redesign/platform/v1/W0/before/`:

| Route | Screen | Baseline Shots (`390`, `1440`) | Notes |
|---|---|---|---|
| `/dashboard` | `DashboardScreen` | `dashboard_390.png`, `dashboard_1440.png` | Uses `Trellis` local tokens |
| `/workshops` | `WorkshopsScreen` | `workshops_390.png`, `workshops_1440.png` | **Pre-existing 72 px horizontal RenderFlex overflow at 390 px** |
| `/workshops/new` | `WorkshopFormPage` | — | Static route ordered before `:id` |
| `/workshops/:id` | `WorkshopDetailScreen` | `workshop_detail_390.png`, `workshop_detail_1440.png` | Calls `platformApiProvider.workshopDetail` in `initState` |
| `/checklist/items` | `MasterLibraryScreen` | `master_items_390.png`, `master_items_1440.png` | Uses `catalog_ui.dart` |
| `/checklist/items/new` | `MasterItemEditorScreen` | — | Create mode |
| `/checklist/items/:id/edit` | `MasterItemEditorScreen` | `item_editor_390.png`, `item_editor_1440.png` | Edit mode |
| `/checklist/categories` | `CategoriesScreen` | — | |
| `/checklist/option-sets` | `OptionSetsScreen` | — | |
| `/checklist/templates` | `TemplatesScreen` | — | |
| `/checklist/templates/:id` | `TemplateBuilderScreen` | — | |
| `/checklist/health` | `ConfigHealthScreen` | — | |
| `/configuration/translations` | `TranslationReviewScreen` | `translation_review_390.png`, `translation_review_1440.png` | |
| `/reports/document-types` | `DocumentTypesScreen` | — | |
| `/profile` | `PlatformProfileScreen` | `profile_390.png`, `profile_1440.png` | Uses `settings_tokens.dart` (`Deck*`) |
| `/profile/languages` | `LanguagesScreen` | `languages_390.png`, `languages_1440.png` | |
| `/audit-log` | `AuditLogScreen` | `audit_log_390.png`, `audit_log_1440.png` | |
| `/configuration/transitions` | — (removed) | — | Removed (redirect to `/profile`) |
| `*` (unknown) | `_PlatformNotFoundPage` | — | Explicit 404 with Back to dashboard |

## 3. Token Systems & Duplicated Tint Values
Platform Admin currently mixes four separate token systems:
1. **`PtTheme`** (`lib/src/platform_theme.dart`): `controlHeight = 48`, `controlRadius = 999`, `fieldHeight = 56`, `fieldRadius = 16`, `chipHeight = 30`, `chipRadius = 999`; 11 raw colours.
2. **`Trellis`** (`lib/src/features/dashboard/trellis/trellis_ui.dart`): `surfaceRadius = 16`, `buttonRadius = 999`, `pillHeight = 30`; 16 raw colours (tints, dark header gradient, 5 rail colours).
3. **`Atlas`** (`lib/src/features/workshops/atlas/atlas_ui.dart`): `surfaceRadius = 16`, `buttonRadius = 999`, `fieldRadius = 16`; 8 raw colours.
4. **`DeckRadius` / `DeckSize` / `DeckPalette`** (`lib/src/features/settings/settings_tokens.dart`): diverges from `999` pill buttons with `button = 14`, `card = 16`, `hero = 20`, `chipHeight = 28`; 20 raw colours.

**Duplicated tint values across `Trellis` and `Atlas`**:
- `0xFFE9F3EF` (`Trellis.tint` = `Atlas.accentTint`)
- `0xFF04523A` (`Trellis.tintDeep` = `Atlas.accentDeep`)
- `0xFFFBF1E2` (`Trellis.amberTint` = `Atlas.amberTint`)
- `0xFFFCEBEF` (`Trellis.roseTint` = `Atlas.roseTint`)

## 4. Raw-Colour Inventory (`Color(0x...)`)
Pre-cleanup total was **109** (`86` in active `lib/` + `23` in deleted `lib/preview/dashboard_directions_preview.dart`).
Post-W0 active `lib/` total is **86** across **15** files, locked by `test/hygiene_test.dart`:

| File | Count |
|---|---:|
| `lib/src/features/settings/settings_tokens.dart` | 20 |
| `lib/src/features/dashboard/trellis/trellis_ui.dart` | 16 |
| `lib/src/platform_theme.dart` | 11 |
| `lib/src/features/dashboard/platform_charts.dart` | 10 |
| `lib/src/features/checklist/catalog/catalog_ui.dart` | 8 |
| `lib/src/features/workshops/atlas/atlas_ui.dart` | 8 |
| `lib/src/features/dashboard/trellis/trellis_ribbon.dart` | 3 |
| `lib/src/components/platform_chips.dart` | 2 |
| `lib/src/features/master_library/master_library_screen.dart` | 2 |
| `lib/src/components/platform_shell_sheets.dart` | 1 |
| `lib/src/features/dashboard/platform_quality_charts.dart` | 1 |
| `lib/src/features/dashboard/trellis/trellis_attention_sheet.dart` | 1 |
| `lib/src/features/dashboard/trellis/trellis_modules.dart` | 1 |
| `lib/src/features/master_library/master_item_editor_screen.dart` | 1 |
| `lib/src/features/reference/reference_rows.dart` | 1 |
| **Total (active `lib/`)** | **86** |

## 5. Test Baseline
- **Before W0**: 7 test files (`bulk_approve_label_test.dart`, `login_no_2fa_test.dart`, `platform_dashboard_charts_test.dart`, `platform_dock_navigation_test.dart`, `platform_router_404_test.dart`, `platform_templates_models_test.dart`, `workshop_grid_view_test.dart`), **0 goldens**, no font harness.
- **Added in W0**:
  - `test/flutter_test_config.dart` + `test/support/font_harness_test.dart` (loads real Plus Jakarta Sans + Noto Sans Arabic + Material Icons)
  - `test/support/shot.dart` (`pumpShot`, `expectShot`)
  - `test/support/overrides.dart` (`fixturePlatformSession`, `platformBaseOverrides`, `mountInShell`, `platformScreenOverrides`)
  - `test/route_matrix_test.dart` (all 18 routes + `/configuration/transitions` redirect)
  - `test/hygiene_test.dart` (raw `Color(0x...)` ratchet + hardcoded `Text('...')` ratchet)
  - 18 baseline screenshots in `docs/redesign/platform/v1/W0/before/`

## 6. Dead Code Removed & Transitions Note
- **Deleted** `lib/preview/dashboard_directions_preview.dart` (2,565 lines, 0 references).
- **Deleted** unused static `platformRouter` from `lib/src/platform_router.dart` (0 references; kept `_PlatformNotFoundPage` used by `platformRouterProvider`).
- **Date formatting** in `lib/main.dart`: initialized `es` and `fr` alongside `en` and `ar`.
- **W8 decision note (`ReferenceTransitionsScreen` / `workflowEditingEnabledProvider`)**: kept untouched in W0; in **W8** decide whether to rebuild and expose workflow transitions editing or delete both the screen and feature flag. **TRAN.1 decision (2026-12): deleted** — screen, flag and route removed (route redirects to `/profile`); the server `status_transition` table/endpoints remain deliberately unexposed because no service consumes them. Re-introducing requires wiring enforcement first.
