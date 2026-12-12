"""Mark Batch 1 rows VERIFIED with evidence pointers."""

p = "docs/evidence/qa-2026-11-30/remediation/ledger.md"
s = open(p, encoding="utf-8").read()
s = s.replace(
    "| 1 | FIXED-UNVERIFIED (manual acceptance pending) | `LoginFailureRecorder` (REQUIRES_NEW — rollback was the root cause); `UserLockoutTest` 4/4; `LoginLockoutIT` 1/1 |",
    "| 1 | VERIFIED | live: 5x401 + valid-during-lock 401 on :8090; `UserLockoutTest` 4/4; `LoginLockoutIT` 1/1; evidence `remediation/batch1/acceptance*.json` |",
)
s = s.replace(
    "| 1 | FIXED-UNVERIFIED (manual acceptance pending) | `PublicBaseUrlGuard` + guard test; compose requires var; README updated |",
    "| 1 | VERIFIED | re-publish → `http://localhost:8090/r/...`; old token 404; `PublicBaseUrlGuardTest` 2/2; evidence `remediation/batch1/qa_e1_*.json` |",
)
s = s.replace(
    "| 1 | FIXED-UNVERIFIED (manual acceptance pending) | showcase dataUris + template fallback; `ReportPdfPhotoDataUriTest` 3/3 |",
    "| 1 | VERIFIED | regenerated PDF: 12pp/30 images (was 2 icons); admin==public bytes; `ReportPdfPhotoDataUriTest` 3/3; `remediation/batch1/jobA_batch1.pdf` |",
)
s = s.replace(
    "| 1 | FIXED-UNVERIFIED (manual acceptance pending) | `InstantTimes` + V142 (3 rows → UTC) + wizard Z + `docs/api/contracts.md` |",
    "| 1 | VERIFIED | Z→Z + naive→same-instant round-trip live; V142 3 rows 14:00→10:00 UTC; wizard sends Z; `InstantTimesTest` 7/7; tech widget tests green |",
)
s = s.replace(
    "| 1 | FIXED-UNVERIFIED (manual acceptance pending) | EN/ES/FR `platform_admin` bundles + fallback strings |",
    '| 1 | VERIFIED | dashboard shows "Namespaces missing EN/AR content"; bundle + screenshot `remediation/batch1/platform_dashboard_qb7__1440.png` |',
)
open(p, "w", encoding="utf-8").write(s)
print("ledger updated")
