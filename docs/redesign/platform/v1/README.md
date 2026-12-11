# Platform Admin redesign — wave evidence index (v1)

Every rebuild wave parked its screenshots here: `before/` = the screen as it
was before the wave, `after/` = the rebuilt screen (real-font goldens, DPR 1.0,
synced from `client/apps/platform_admin_app/test/**/goldens/`). Counts below
are file counts at handover (W9).

| Wave | Scope | Before | After | Commit(s) |
| --- | --- | ---: | ---: | --- |
| W0 | Harness, baseline capture, dead-code cleanup | 18 | — | `4eb0744d` |
| W1 | Control Room kit + adaptive shell (W1.1 golden copy fix) | 2 | 9 | `c81b9d14`, `fd523ec8` |
| W2 | Dashboard (W2.1 art direction, W2.2 density/jobs bar) | 2 | 10 | `2ef882c2`, `1f46173d`, `6d2c98d8` |
| W3a | Workshops index + form (W3a.1 plurals/form width) | 2 | 14 | `fc93da1e`, `a90c419a` |
| W3b | Workshop record | 2 | 14 | `d3326c41` |
| W4a | Checklist hub, items index, categories (W4a.1 tabs/floating primary) | 4 | 14 | `f403e949`, `25cbecdd` |
| W4b | New item flow (W4b.1 header/chrome) | 2 | 8 | `9583fc80`, `25405c88` |
| W4c | Item edit workspace (W4c.1 catalog-backed parameters) | 2 | 13 | `f0ac0e73`, `fe870a87` |
| W4c1 | Item edit follow-up goldens | — | 13 | (with W4c.1) |
| W4d | Evidence rules + guide-image polish (W4d.1 guide images removed) | 1 | 5 | `5a15eca9`, `d553d442` |
| W4e | Issue fields editor | 1 | 7 | `75c11d63` |
| W4f | Measurement bands + derived standard (W4f.1 polish) | 2 | 9 | `99a3cbae`, `31a3b8da` |
| W4g | Option sets (W4g.1 deterministic goldens) | — | 11 | `606d87df`, `af9ab046` |
| W5 | Platform templates (W5.1 plurals/add-item) | 4 | 17 | `4c38c4bd`, `bfdf2b18` |
| W6 | Document types + config health | 4 | 16 | `d30cef4d` |
| W7a | Languages registry (W7a.1–.4 layout/footer fit) | 2 | 12 | `d0067757`, `c41e6f6c`, `866b63cc`, `e1c51da4`, `cbfd4fb4` |
| W7b | Translation review desk (W7b.1 panel/filters/copy) | 4 | 14 | `856a0698`, `eedbc305` |
| W7c | Translation jobs strip + safety-critical rows | — | 17 | `82c8c6ab` |
| W8a | Profile hub (W8a.5 key restore + parity guard, W8a.6 bundle-seeded tests) | 2 | 9 | `d8427d4d`, `992ddd3c`, `8760735a`, `6dc8aa9b` |
| W8b | Audit log (W8b.1 table/modal/timestamp fixes) | 2 | 13 | `297b1035`, `52a70629` |
| W9 | Final sweep + handover (desk polish, visual nits, bundle backlog, shell modals) | — | (see HANDOVER) | `25eff6ee` |
| W10 | Translation backlog closed (75 keys × 4 languages, parity guards, `audit_1440_es` shot in W8b/after) | — | +1 in W8b | this commit |

Notes:

- Later waves re-synced shared goldens into earlier waves' `after/` folders
  when a kit change (e.g. the W8b.1 modal rule) altered their presentation, so
  an `after/` folder always shows that screen in its current form.
- The authoritative goldens live in
  `client/apps/platform_admin_app/test/**/goldens/`; this index is evidence,
  not a second source of truth.
- W9's changed shots are listed in `docs/redesign/platform/HANDOVER.md`.
