# Defects — Phase C (workshop admin app, 2026-11-30)

No product code changed. 2FA not tested (product decision). Release verdict stays NO-GO
(QB-7 + QA-A1 carried, plus new QC-1). Harness + evidence only.

## Environment incident (not a product defect)
16:26 — an unrelated backend (`com.geekonsites.backend`, another checkout) took port 8080
after the TrueReport server died; 8 screenshots + 0 API calls fall in the 16:26–16:33 window
and are quarantined under `screenshots/workshop-admin/invalid_hijack/` (re-captured on the
clean stack). TrueReport restarted on :8090 (safe env, seed disabled); apps relaunched on
:8156 (debug) / :8158 (release) against :8090. DB untouched (88 tables, fixtures verified).

| ID | Sev | Slice | Area | Title | Repro | Evidence | Status | Release impact |
|---|---|---|---|---|---|---|---|---|
| QC-1 | S2 | security | AuthN | No lockout or rate limiting on login: 10 rapid wrong passwords → all 401 in <1s, account never locked, no delay. 2FA absent → password-only auth has no brute-force brake | `POST /api/v1/auth/login` ×10 wrong pw on disposable tech → 10×401, ~70ms each; valid login still works after | `phasec/api/requests/sec_lockout.json`, `tools/qa/phase_c_lockout.py` | OPEN | RELEASE BLOCKER per brief §9 (explicit rule) |
| QC-2 | S3 | validation | Jobs | Duplicate VIN accepted: same VIN on 3+ jobs → 201 each, no conflict or documented allow surfaced | `POST /workshop/jobs` with `1HGBH41JXMN109186` ×3 (QA-VOL plates differ) → 201/201/201 | `api/requests/jobs_dup_vin.json`, counts | OPEN (QB-5 recheck: need uniqueness policy) |
| QC-3 | S4 | contract | Jobs | `PUT /jobs/{id}` is full-replace: partial update (one field) → 422 listing all other required fields. No PATCH semantics; UI must resubmit whole object | `PUT {customerName}` → 422 REQUIRED vehicleVin/make/...; full payload → 200/409(state) | `api/requests/jobs_update_C.json`, `jobs_update_full_D.json` | OPEN (contract note; verify UI edit form resubmits full object) |
| QC-4 | S4 | harness | Input | VIN first-char drop seen ONLY with fast synthetic typing (harness artifact suspected); product validation proven correct on submitted values (inline 17-char rule + API 422) | Wizard step-2 rapid typing showed 16-char VIN + correct inline error; controlled read-back inconclusive (harness semantics toggling) | `screenshots/.../ws_wizard_template__1440.png`, `tools/qa/phase_c_vin*.py` | OPEN (needs dev confirmation; NOT filed as product defect) |
| QA-A1 | S2-cand | carry | conventions | Mixed unlabeled timezones (carried; release-gate candidate) | Phase B evidence | Phase B | CARRIED | Needs fix or formal acceptance |
| QB-7 | S2-cand | carry | definitions | overview.issues=5 vs health checks=1 (carried; release-gate candidate) | Phase B evidence | Phase B | CARRIED | Needs fix or formal acceptance |
| QA-A2 | S3 | carry | validation | page=-1/size=0/size=99999 accepted (carried) | Phase B evidence | Phase B | CARRIED | — |
| QA-A4 | S3 | carry | lockout | Superseded by QC-1 (10 attempts, no lockout) | Phase C lockout probe | sec_lockout.json | SUPERSEDED→QC-1 | — |

Resolved / by-design in Phase C (no defect):
- Login returns `requiresTwoFactor=false` for workshop admin + technician; no 2FA challenge anywhere. No-2FA decision holds.
- Review/approve/publish/unpublish/report-pdf on non-submitted job correctly blocked (409/404).
- Public-link GET returns PENDING status only (no live link generated); QR without link → 409 "public link is not active".
- Publish empty template → 422 "must contain at least one item"; retire → 200; TPL-30-GCC untouched (available v1, 30 items).
- Cancel without reason → 422; with reason → 200; assign/unassign works; consent toggle works.
- Cross-workshop: B-tech→A-job assign → 422; A-reads-B-job → 404; B token on platform → 403; tech on /workshop/** → 403; platform on /workshop/** → 403.
- Duplicate staff email → 409; weak password → 400; idempotent tech create + pw-reset replays → same user.
- Legacy counts are 0 while workshop counts show 61 (legacy source deprecated/empty; UI surfaces use workshop endpoints — verify no UI reads legacy).
- Notifications endpoint is per-recipient (admin → [] correct; tech sees own JOB_ASSIGNED).
- requiresTwoFactor=false on all logins.
