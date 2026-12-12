"""Remove duplicated QC-2/3/4 ledger rows (keep first occurrence)."""

import re

p = "docs/evidence/qa-2026-11-30/remediation/ledger.md"
lines = open(p, encoding="utf-8").read().split("\n")
seen = set()
out = []
for ln in lines:
    m = re.match(r"^\| (Q[CDB]-[A-Z0-9]+|QA-[A-Z0-9]+|F-[a-z0-9]+) \|", ln)
    if m:
        key = m.group(1)
        if key in seen:
            continue
        seen.add(key)
    out.append(ln)
open(p, "w", encoding="utf-8").write("\n".join(out))
print("rows kept issue-rows:", len(seen))
