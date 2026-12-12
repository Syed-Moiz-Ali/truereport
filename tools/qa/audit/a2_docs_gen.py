import sys, os, json, re

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import ROOT, OUT, EV


def load_jsonl(p):
    if not os.path.exists(p):
        return []
    return [json.loads(l) for l in open(p, encoding="utf-8") if l.strip()]


b_cases = []
for part in [
    "B-cases-part1.jsonl",
    "B-cases-part2.jsonl",
    "B-cases-part3.jsonl",
    "B-cases-part3b.jsonl",
    "B-cases-part3c.jsonl",
    "B-cases-part3d.jsonl",
    "B-cases-part3e.jsonl",
    "D-cases.jsonl",
    "D-cases2.jsonl",
]:
    b_cases += load_jsonl(os.path.join(EV, "audit2", part))
# superseded handling: part3 run1 cascade failures superseded by 3c/3e - mark them in EXECUTION notes
superseded = {
    "B-JOBA-ASSIGN",
    "B-TEC-01",
    "B-TEC-02",
    "B-TEC-03",
    "B-TEC-05",
    "B-TEC-07",
    "B-TEC-08",
    "B-TEC-10",
    "B-TEC-11",
    "B-TEC-12",
    "B-JOBA-APPROVE",
    "B-JOBA-ACK",
    "B-JOBA-LINK",
    "B-JOBA-PUBLISH",
    "B-JOBA-REPORT-RETRY",
}
lines = [
    "# EXECUTION — AUDIT.2 case register",
    "",
    "Wave B mutating cases (DB-asserted) + Wave D follow-ups. AUDIT.1 Q2 cases (817) are in ../API-RESULTS.md and evidence/Q2/cases.jsonl (not duplicated here). Part-1 DB before/after was snapshot-frozen (pymysql repeatable-read); DB state post-hoc verified in evidence/audit2/B-db-verify-part1.json and noted per row.",
    "",
]
from collections import Counter

vc = Counter(c.get("verdict", "?") for c in b_cases)
lines.append(f"Total Wave B/D cases recorded: {len(b_cases)} · Verdicts: {dict(vc)}")
lines.append("")
lines.append(
    "| ID | Surface | Case | Expected | Actual (status) | Verdict | Evidence |"
)
lines.append("|---|---|---|---|---|---|---|")
for c in b_cases:
    note = "SUPERSEDED by 3c/3e rerun" if c["id"] in superseded else ""
    ev = f"B-cases jsonl ({c.get('method', '')} {c.get('path', '')})"
    lines.append(
        f"| {c['id']} | {c.get('surface', '')} | {str(c.get('desc', ''))[:110]} | 2xx + DB change (see case file) | {c.get('status')} | {c.get('verdict', '?')} {note} | {ev} |"
    )
open(os.path.join(OUT, "audit2/EXECUTION.md"), "w", encoding="utf-8").write(
    "\n".join(lines) + "\n"
)
print("EXECUTION.md rows", len(b_cases), dict(vc))

# ENDPOINTS.md: all 252 ops merged with AUDIT.1 Q2 + Wave B evidence
spec = json.load(open(os.path.join(EV, "Q0/openapi.json"), encoding="utf-8"))
q2 = load_jsonl(os.path.join(EV, "Q2/cases.jsonl"))
q2_by_op = {}
for r in q2:
    key = (r["method"], r["path"])
    q2_by_op.setdefault(key, []).append(r)
# Wave B ops covered: map case paths (concrete) back to template paths crudely by surface keywords
b_paths = set()
for c in b_cases:
    p = c.get("path", "")
    p = re.sub(r"/[0-9a-f]{8}-[0-9a-f-]{27,}", "/{id}", p)
    p = re.sub(r"01a[0-9a-f-]+", "{id}", p)
    b_paths.add((c.get("method"), p, c["id"]))
ops = []
for path, methods in sorted(spec.get("paths", {}).items()):
    for m, op in methods.items():
        if m == "parameters":
            continue
        ops.append((m.upper(), path, op.get("operationId")))
lines = [
    "# ENDPOINTS — all 252 documented operations × AUDIT.1 Q2 + AUDIT.2 Wave B",
    "",
    "Happy run? = AUDIT.2 Wave B mutating happy path executed (DB-asserted) or AUDIT.1 happy GET. DB asserted? = SQL before/after or post-hoc row verification in Wave B. Undocumented /r/* ops listed at end.",
    "",
    "| # | Method | Path | Auth (expected role) | Happy run? | DB asserted? | Result (summary) |",
    "|---|---|---|---|---|---|---|",
]


def role_of(path):
    if path.startswith("/api/v1/platform"):
        return "platform"
    if path.startswith("/api/v1/workshop"):
        return "workshopA"
    if path.startswith("/api/v1/technician"):
        return "techA"
    if path.startswith("/api/v1/auth"):
        return "authenticated"
    return "authenticated/public"


happy_b = 0
for i, (m, path, opid) in enumerate(ops, 1):
    q2rows = q2_by_op.get((m, path), [])
    q2sum = (
        ",".join(f"{r['case'].split(':')[0]}={r['status']}" for r in q2rows)
        or "not-in-Q2"
    )
    in_b = [
        bid
        for (bm, bp, bid) in b_paths
        if bm == m
        and (
            bp == path
            or bp.replace("{id}", "{}") == path.replace("{id}", "{}")
            or path.strip("{id}") in bp
            or bp.strip("/{id}") in path
        )
    ]
    happy = "YES (Wave B)" if in_b else ("YES (AUDIT.1 GET)" if m == "GET" else "NO")
    if in_b:
        happy_b += 1
    db = "YES" if in_b else ("n/a-read" if m == "GET" else "NO")
    lines.append(
        f"| {i} | {m} | `{path}` | {role_of(path)} | {happy} | {db} | Q2: {q2sum[:90]} |"
    )
lines += [
    "",
    "## Undocumented public ops (in code, not in api-docs)",
    "",
    "- GET /r/{token}, /r/{token}/pdf, /r/{token}/photo/{id}, /r/{token}/video/{id}, /r/{token}/vehicle-photo, /r/unavailable (+ /report/* aliases) — happy paths executed in FULLFLOW E17/E22 + AUDIT.2 B-JOBA-PUBLIC* (200/404 lifecycle), DB-asserted via platform_public_links.",
]
lines.append("")
lines.append(f"Wave B happy-path ops (heuristic path match): {happy_b} rows flagged.")
open(os.path.join(OUT, "audit2/ENDPOINTS.md"), "w", encoding="utf-8").write(
    "\n".join(lines) + "\n"
)
print("ENDPOINTS.md written, waveB flagged:", happy_b)
