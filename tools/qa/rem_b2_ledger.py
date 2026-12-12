"""Mark Batch 2 ledger rows VERIFIED."""

import re

p = "docs/evidence/qa-2026-11-30/remediation/ledger.md"
s = open(p, encoding="utf-8").read()


def rep(old, new):
    global s
    assert old in s, old[:60]
    s = s.replace(old, new)


rep(
    "| QA-A2 | S3 | A | Fix: page/size validator, 400 on invalid | 2 | OPEN |",
    "| QA-A2 | S3 | A | Fix: shared page/size validator; 400 on invalid | 2 | VERIFIED | unit 4/4 + live edges on workshop/tech/audit/review endpoints |",
)
rep(
    "| QB-5 | S3 | B | Fix per D3: email unique + 409; check dupes; migration only if needed | 2 | OPEN |",
    "| QB-5 | S3 | B | Fix per D3: email unique + 409; no unique index; grandfathered dupe untouched | 2 | VERIFIED | IT 3/3 + live 201/409/201; no migration needed |",
)
rep(
    "| QD-1 | S3 | D | Fix: magic-byte/decode check at init + content PUT; reject HTML/SVG | 2 | OPEN |",
    "| QD-1 | S3 | D | Fix: magic-byte/decode check at content PUT; reject HTML/SVG | 2 | VERIFIED | unit 8/8 + live spoof matrix (upload 422 EVIDENCE_CONTENT_REJECTED; valid 200) |",
)
rep(
    "| QD-2 | S3 | D | Fix: name min-len, MIME allowlist, size cap, decode check | 2 | OPEN |",
    "| QD-2 | S3 | D | Fix: name>=2, MIME allowlist, 1MB cap, decode check | 2 | VERIFIED | unit 8/8 + live matrix (empty/1-char/wrong-mime/oversize/garbage 422; valid 200) |",
)
rep(
    "| QA-A6 | S3? | A | Verify: public i18n bundles by-design, no PII/key leakage | 2 | OPEN |",
    "| QA-A6 | S3 | A | Verify: public i18n bundles by-design, no PII/key leakage | 2 | VERIFIED | 3 bundles + manifest scanned; only benign copy/placeholder matches |",
)
open(p, "w", encoding="utf-8").write(s)
print("ledger updated")
