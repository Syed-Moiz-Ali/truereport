# Demo script — Monday demo (target 12 minutes)

Rehearsed end-to-end on 2026-12-12 during Phase 4 (E2E-01..16). Accounts:
platform@truereport.test (platform) · admin.a@truereport.test (workshop) ·
tech.a@truereport.test (technician). Password for all: `Truereport#Local123`.
Apps: platform http://127.0.0.1:8143 · workshop http://127.0.0.1:8144 ·
technician http://127.0.0.1:8145 (phone viewport 390x844 for technician segment).
**Pre-demo setup (do not skip):** stack up (backend 8080 healthy), Camry job
JOB-09842249 already Approved+Published with PDF ready (done in rehearsal,
persists), QA job JOB-099C12BF exists In progress with 4 items answered.

## The 12-minute path

| Time | App / account | Do | Say / show |
|---|---|---|---|
| 0:00–1:00 | Platform (platform@) | Open Dashboard | Jobs-by-status breakdown + Quality 98/100. **Do not narrate "Active jobs" or Flow totals** (D-A2: they contradict the breakdown). |
| 1:00–2:30 | Platform | Checklist → Inspection Templates → open Comprehensive 30-Point GCC Standard | Version strip (v1 Published, v2 Draft). Don't linger on index header counts (D-A7) or builder pane header (D-A6). Toggle Categories/Items, reorder once. |
| 2:30–4:00 | Platform | Checklist items → search "Brake Disc" → open Brake Disc Rotors & Runout → Measurements | Bands map ranges to results; Basics shows derived "Standard spec 0–20 MM" as fact. **Never open the Tyre item's Measurements/Add band** (D-A3 crash). Note: brief's "Brake Lines and Hoses" item does not exist in the catalogue. |
| 4:00–5:00 | Workshop (admin.a@) | Jobs → open Camry JOB-09842249 | Findings + evidence counts, status timeline Draft→…→Published. **Don't narrate the Review-status assessed count** for in-progress jobs (D-32). |
| 5:00–6:30 | Workshop | Jobs → New job: QA Demo / QA-9001, Toyota Land Cruiser 2024, **VIN + odometer filled (required despite "Optional" label — D-B3)**, template Comprehensive 30-Point, Technician A, Start immediately → Create job | "Creation appears in the list." If pre-created QA job is used instead, just show it in the list. |
| 6:30–9:00 | Technician 390 (tech.a@) | Bay → filter search QA-9001 → Start → Accept job → Open next (Engine Oil) → No Issue Observed → attach 1 photo + 1 video (gallery) → Save & next. Then Front Shocks item: Defect Found → Issue Type/Location/Component=Strut/Severity/Action/Urgency → attach photo → **Mark photo: draw one stroke → Save marked photo** → Save & next | "Glove-first flow; evidence required per result; markup lands on the customer report." **Stay online. Never demo offline sync (D-C2)** and never open BRK-PAD-01 (D-C1). |
| 9:00–10:30 | Technician | QA job Summary (Not graded, blockers listed, Sign off disabled) → back → open completed Camry (read-only) | "Sign-off is gated until every item is assessed." Signature/completed segment = Camry read-only screens. |
| 10:30–11:30 | Workshop | QA job record (Findings now show the defect item + marked photo) → Camry Report → **Download PDF**, open page 1 | "Workshop sees technician evidence immediately; PDF is the customer document." |
| 11:30–12:00 | Platform | Audit log (Job created / Assignment accepted / Job approved / Job published at top) → open one event → Config health | "Every action is audited. Health: 1 known issue (translation backlog), 5 groups healthy." |

Buffer: ~1 minute of slack built in; the Camry PDF segment can be cut first if running long.

## R-02 Rehearsal record (2026-12-12, Phase 4 run)

Performed end-to-end by the integration session. Path above was executed live
with the adjustments noted in RESULTS.md (E2E-01..16). Hesitations/surprises:

- New-job form silently requires VIN + odometer (D-B3) — first create attempt 422s.
- "Brake Lines and Hoses" item from the brief does not exist; Brake Disc Rotors used.
- Seeded Land Cruiser job no longer exists (prior QA waves changed the data);
  Camry + new QA job carried the flow.
- Offline→online sync fails (D-C2): queue correctly holds offline work, reconnect
  never drains (evidence PUT 415, answer stuck FAILED). **Removed from demo path.**
- BRK-PAD-01 cannot be saved (D-C1, server requires a Component field the
  multi-point UI doesn't reach). Demo items avoid multi-point measurement items.
- Workshop in-progress jobs show "0/30 assessed" while findings exist (D-32) —
  don't narrate that number.
- Tyre item Measurements → Add band crashes the platform app (D-A3). Avoid.

## R-03: Do NOT show live

- Offline sync flow / Sync screen after offline answering (D-C2, S1)
- BRK-PAD-01 and other multi-point measurement items (D-C1, S2)
- Tyre Tread item → Measurements → Add band (D-A3, S1 crash)
- Dashboard Flow card totals + "Active jobs" KPI narration (D-A2)
- Templates index header/card counts close-up (D-A7); builder pane header (D-A6)
- Workshop Overview heading ("Today, {date}" D-B1); job-record Technician card (D-B2)
- Category rename/publish attempts (D-A9); Add-language dialog unfiltered (D-A10)
- Item-sheet headers at 390 close-up (D-C3 counter, D-C5 clipping)

## R-04: Verdict

**READY WITH CAVEATS** — the 12-minute path above avoids every S1 surface and
was rehearsed end-to-end. Must-fix-before-Monday if demo scope changes:
offline sync (D-C2) if the offline story is shown; VIN/odometer hidden
requirement (D-B3) if live job creation is shown without pre-fill; BRK-PAD-01
save (D-C1) if that item is opened. Everything else is S2/S3 polish.
