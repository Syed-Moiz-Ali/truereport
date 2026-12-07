# Coverage Matrix — Technician App (J0 Baseline)

Legend:
- **PASS**: Screenshot exists and was produced from HEAD.
- **GAP**: No evidence at HEAD.
- **BLOCKED**: Cannot capture; exact reason recorded.
- **N/A**: Not applicable to this surface.

| Screen | 360 | 390 | 744 | 768 | 1024 | 1440 | Loading | Empty | Error | Offline | Read-only | RTL | 200% text |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `/signin` | GAP | PASS | GAP | GAP | GAP | PASS | PASS (submitting) | N/A | PASS | GAP | N/A | PASS | PASS |
| Shell (`TechnicianShell`) | GAP | PASS | GAP | GAP | PASS | PASS | N/A | N/A | N/A | GAP | N/A | PASS | GAP |
| `/jobs` | GAP | PASS | GAP | PASS | PASS | GAP | GAP | PASS | GAP | GAP | N/A | GAP | GAP |
| `/profile` | GAP | PASS | GAP | GAP | PASS | PASS | GAP | N/A | GAP | PASS | N/A | GAP | GAP |
| `/sync` | GAP | PASS | GAP | GAP | PASS | GAP | GAP | PASS | GAP | PASS | N/A | GAP | GAP |
| `/sync/conflicts/:id` | GAP | PASS | GAP | GAP | PASS | GAP | GAP | N/A | GAP | GAP | N/A | GAP | GAP |
| `/jobs/:id` (Hub) | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP |
| `/jobs/:id/items/:itemCode` | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP |
| Photo Markup | GAP | PASS (Tier B) | GAP | GAP | GAP | GAP | N/A | N/A | N/A | N/A | N/A | GAP | GAP |
| `/jobs/:id/summary` | GAP | PASS | GAP | PASS | PASS | GAP | GAP | GAP | PASS | GAP | PASS | PASS | GAP (1.5x only) |
| `/jobs/:id/signature` | GAP | PASS | GAP | PASS | PASS | GAP | PASS (submitting) | PASS | PASS | GAP | N/A | PASS | GAP (1.5x only) |
| `/jobs/:id/completed` | GAP | GAP | GAP | GAP | GAP | GAP | GAP | N/A | GAP | GAP | N/A | GAP | GAP |
| Notification Inbox | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | GAP | N/A | GAP | GAP |
| `404` | GAP | PASS (Tier B) | GAP | GAP | GAP | GAP | N/A | N/A | N/A | N/A | N/A | GAP | GAP |
| `/unauthorized` | GAP | GAP | GAP | GAP | GAP | GAP | N/A | N/A | N/A | N/A | N/A | GAP | GAP |

## Totals
- **15 screens**, **195 cells** (15 × 13)
- **PASS**: 36
- **GAP**: 132
- **BLOCKED**: 0 (Live-run Tier C was `LIVE-RUN BLOCKED` due to API down)
- **N/A**: 27
