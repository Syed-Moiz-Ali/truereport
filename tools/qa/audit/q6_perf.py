import sys, os, json, statistics, urllib.request, urllib.error

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q6")
wa = tok("workshopA")
plat = tok("platform")
ta = tok("techA")
# revoke accidentally reactivated job1 link first
s, r, ms = call(
    "POST",
    "/api/v1/workshop/jobs/01a26ba0-1273-731f-8e43-3de22b6109d4/report/link/revoke",
    token=wa,
    body={
        "reasonCode": "CUSTOMER_REQUEST",
        "note": "AUDIT driver accidentally reactivated; revoking",
    },
)
print("job1 accidental link revoke:", s, brief(r, 200))
save("Q6/revoke_accidental_job1_link.json", {"status": s, "body": redact(r)})

ENDPOINTS = [
    ("platform workshops list", "GET", "/api/v1/platform/workshops", plat),
    (
        "platform items list",
        "GET",
        "/api/v1/platform/master/items?lang=en&size=50",
        plat,
    ),
    ("platform dashboard", "GET", "/api/v1/platform/dashboard", plat),
    ("config health", "GET", "/api/v1/platform/config-health", plat),
    ("audit recent", "GET", "/api/v1/platform/audit-events?limit=50", plat),
    ("workshop jobs size=10", "GET", "/api/v1/workshop/jobs?size=10", wa),
    ("workshop jobs size=50", "GET", "/api/v1/workshop/jobs?size=50", wa),
    ("workshop jobs size=100", "GET", "/api/v1/workshop/jobs?size=100", wa),
    ("workshop dashboard", "GET", "/api/v1/workshop/dashboard", wa),
    ("tech jobs list", "GET", "/api/v1/technician/jobs?size=50", ta),
    (
        "workshop available templates",
        "GET",
        "/api/v1/workshop/template-versions/available",
        wa,
    ),
    ("i18n languages", "GET", "/api/v1/i18n/languages", None),
]
results = []
for label, method, path, token in ENDPOINTS:
    times = []
    codes = []
    size_bytes = 0
    for i in range(10):
        s, r, ms = call(method, path, token=token)
        times.append(ms)
        codes.append(s)
        size_bytes = len(json.dumps(r, default=str)) if r is not None else 0
    times_sorted = sorted(times)
    p50 = statistics.median(times)
    p95 = (
        times_sorted[int(0.95 * len(times_sorted)) - 1]
        if len(times_sorted) >= 1
        else times_sorted[-1]
    )
    results.append(
        {
            "endpoint": label,
            "method": method,
            "path": path,
            "codes": codes,
            "p50ms": p50,
            "p95ms": p95,
            "maxms": max(times),
            "respBytes": size_bytes,
        }
    )
    print(
        f"{label}: p50={p50}ms p95={p95}ms max={max(times)}ms codes={set(codes)} bytes={size_bytes}"
    )
save("Q6/perf.json", results)

# Public report timing (bogus token expected substitute for a live one - use job2 token? revoked. Use /r/bogus timing as 404 path) + PDF generation timing via workshop report pdf for job1 (approved)
for label, method, path, token in [
    (
        "workshop report pdf job1",
        "GET",
        "/api/v1/workshop/jobs/01a26ba0-1273-731f-8e43-3de22b6109d4/report/pdf",
        wa,
    ),
]:
    times = []
    for i in range(3):
        s, r, ms = call(method, path, token=token)
        times.append(ms)
        print(label, i, s, ms, type(r))
    results.append(
        {"endpoint": label, "p50ms": statistics.median(times), "times": times}
    )
save("Q6/perf.json", results)

# Hygiene scan over Q2 cases
cases = [
    json.loads(l) for l in open(os.path.join(EV, "Q2/cases.jsonl"), encoding="utf-8")
]
hyg = {
    "stack_trace_like": 0,
    "sql_like": 0,
    "password_like": 0,
    "jwt_like": 0,
    "public_token_like": 0,
}
examples = []
for c in cases:
    blob = json.dumps(c.get("resp"), default=str)
    low = blob.lower()
    if "stacktrace" in low or "exception" in low and "at com.truereport" in low:
        hyg["stack_trace_like"] += 1
        examples.append(("stack", c["path"], blob[:200]))
    if "select " in low or "insert into" in low:
        hyg["sql_like"] += 1
    if "password" in low and "truereport#" in low:
        hyg["password_like"] += 1
    if "eyj" in low[:2000]:
        hyg["jwt_like"] += 1
    if "/r/im9wtlt6" in low or "publicurl" in low:
        hyg["public_token_like"] += 1
print("hygiene:", hyg)
for e in examples[:5]:
    print(e)
save("Q6/hygiene.json", {"counts": hyg, "examples": examples[:10]})

lines = [
    "# NFR — performance (Q6)",
    "",
    "Server-side timings from audit_lib call() (includes client overhead on localhost; 10 runs each). Flag threshold 500ms per brief.",
    "",
    "| Endpoint | p50 ms | p95 ms | Max ms | Codes | Resp bytes |",
    "|---|---|---|---|---|---|",
]
for r in results:
    if "p95ms" in r:
        flag = " **>500ms**" if r["p95ms"] > 500 else ""
        lines.append(
            f"| {r['endpoint']} | {r['p50ms']} | {r['p95ms']}{flag} | {r['maxms']} | {sorted(set(r['codes']))} | {r['respBytes']} |"
        )
    else:
        lines.append(
            f"| {r['endpoint']} | {r.get('p50ms')} | - | - | - | times={r.get('times')} |"
        )
lines += [
    "",
    f"Hygiene scan over {len(cases)} Q2 cases: {hyg}",
    "",
    'SQL query counting (N+1): BLOCKED in this run — enabling SQL logging requires restart/config change on the shared dev stack; not performed (tester-only, no product config change). Indirect evidence: mvn test log line "Published job list SQL questions: one row=8, twenty rows=8" (constant query count vs rows) suggests no N+1 on that path (see Q7).',
]
open(os.path.join(OUT, "NFR.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("NFR.md written (perf section; a11y/i18n/offline appended after UI waves)")
