"""One-off: drop the stray lone-comma line in rem_gate_b6.py."""

import ast

path = r"E:\syed_moiz_ali\bitlogix\truereport\tools\qa\rem_gate_b6.py"
lines = open(path, encoding="utf-8").readlines()
out = []
skipped = 0
for ln in lines:
    if ln.strip() == "," and skipped == 0:
        skipped += 1
        continue
    out.append(ln)
open(path, "w", encoding="utf-8", newline="").write("".join(out))
ast.parse(open(path, encoding="utf-8").read())
print("lone comma removed, syntax ok, skipped=", skipped)
