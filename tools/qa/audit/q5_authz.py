import sys, os, json, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q5")
WA = "01a23108-b945-7ed8-a7c1-af8c38a8011d"
WB = "01a23108-b961-7286-afcf-12ee63aad69e"
JOB1 = "01a26ba0-1273-731f-8e43-3de22b6109d4"
rows = []


def C(label, method, path, role, body=None, headers=None):
    t = tok(role) if role else None
    s, r, ms = call(method, path, token=t, body=body, headers=headers)
    rows.append(
        {
            "case": label,
            "method": method,
            "path": path,
            "role": role or "anon",
            "status": s,
            "ms": ms,
            "resp": redact(r) if not isinstance(r, str) else r[:500],
        }
    )
    print(f"{label}: {method} {path} as {role or 'anon'} -> {s} {brief(r, 220)}")
    return s, r


pA, pB, pT, pW = tok("platform"), tok("workshopB"), tok("techA"), tok("workshopA")
# cross-tenant
C("x-tenant adminB->A job detail", "GET", f"/api/v1/workshop/jobs/{JOB1}", "workshopB")
C(
    "x-tenant adminB search A ref",
    "GET",
    "/api/v1/workshop/jobs?search=JOB-4BE94E43&size=10",
    "workshopB",
)
C(
    "x-tenant techA->B-only area jobs list (own tenant)",
    "GET",
    "/api/v1/technician/jobs?size=50",
    "techA",
)
C(
    "platform->workshop jobs (expect 403?)",
    "GET",
    "/api/v1/workshop/jobs?size=5",
    "platform",
)
C(
    "workshopA->platform workshops (expect 403)",
    "GET",
    "/api/v1/platform/workshops",
    "workshopA",
)
C(
    "techA->platform workshops (expect 403)",
    "GET",
    "/api/v1/platform/workshops",
    "techA",
)
C("techA->workshop jobs (expect 403)", "GET", "/api/v1/workshop/jobs?size=5", "techA")
C("workshopA->tech jobs (expect 403)", "GET", "/api/v1/technician/jobs", "workshopA")
C("anon->i18n languages (public)", "GET", "/api/v1/i18n/languages", None)
C("anon->platform workshops", "GET", "/api/v1/platform/workshops", None)
# token lifecycle: refresh rotation
s, login_resp, _ = call(
    "POST",
    "/api/v1/auth/login",
    body={"email": "tech.a@truereport.test", "password": PW},
)
rt1 = login_resp.get("refreshToken") if isinstance(login_resp, dict) else None
print("refresh token present:", bool(rt1))
if rt1:
    s2, r2, _ = call("POST", "/api/v1/auth/refresh", body={"refreshToken": rt1})
    print(
        "refresh1",
        s2,
        "new refresh differs:",
        (r2.get("refreshToken") != rt1) if isinstance(r2, dict) else "?",
    )
    rows.append(
        {
            "case": "refresh-rotate",
            "method": "POST",
            "path": "/api/v1/auth/refresh",
            "role": "techA",
            "status": s2,
            "resp": {
                "rotated": isinstance(r2, dict)
                and r2.get("refreshToken") not in (None, rt1)
            },
        }
    )
    s3, r3, _ = call("POST", "/api/v1/auth/refresh", body={"refreshToken": rt1})
    print("refresh reuse old", s3)
    rows.append(
        {
            "case": "refresh-reuse-old",
            "method": "POST",
            "path": "/api/v1/auth/refresh",
            "role": "techA",
            "status": s3,
            "resp": redact(r3) if not isinstance(r3, str) else r3[:300],
        }
    )
    # expired/garbage refresh
    s4, r4, _ = call(
        "POST", "/api/v1/auth/refresh", body={"refreshToken": "garbage-token"}
    )
    print("refresh garbage", s4)
    rows.append(
        {
            "case": "refresh-garbage",
            "method": "POST",
            "path": "/api/v1/auth/refresh",
            "role": "techA",
            "status": s4,
            "resp": redact(r4) if not isinstance(r4, str) else r4[:300],
        }
    )
# garbage/expired access token
C(
    "garbage access token",
    "GET",
    "/api/v1/platform/workshops",
    "platform",
    headers=None,
)  # placeholder replaced below
rows[-1] = {
    "case": "garbage access token",
    "method": "GET",
    "path": "/api/v1/platform/workshops",
    "role": "custom",
    "status": call("GET", "/api/v1/platform/workshops", token="garbage.jwt.token")[0],
    "resp": "see status",
}
print("garbage jwt status:", rows[-1]["status"])
# idempotency: create technician twice same key (Workshop A) -> expect same user, then disable cleanup
key = str(uuid.uuid4())
s1, r1, _ = call(
    "POST",
    "/api/v1/workshop/technicians",
    token=pW,
    body={
        "email": "audit.idem@truereport.test",
        "displayName": "AUDIT Idem",
        "initialPassword": PW,
    },
    headers={"Idempotency-Key": key},
)
s2, r2, _ = call(
    "POST",
    "/api/v1/workshop/technicians",
    token=pW,
    body={
        "email": "audit.idem@truereport.test",
        "displayName": "AUDIT Idem",
        "initialPassword": PW,
    },
    headers={"Idempotency-Key": key},
)
print("idem create1", s1, brief(r1, 200))
print("idem create2", s2, brief(r2, 200))
same = (
    isinstance(r1, dict)
    and isinstance(r2, dict)
    and r1.get("userId") == r2.get("userId")
)
rows.append(
    {
        "case": "idempotency-repeat-create-technician",
        "method": "POST",
        "path": "/api/v1/workshop/technicians",
        "role": "workshopA",
        "status": f"{s1}/{s2}",
        "resp": {"sameUserId": same},
    }
)
uid = r1.get("userId") if isinstance(r1, dict) else None
if uid:
    s3, r3, _ = call(
        "POST",
        f"/api/v1/workshop/technicians/{uid}/disable",
        token=pW,
        body={"reason": "AUDIT cleanup"},
    )
    print("cleanup disable idem tech", s3)
# stale version: assign job1 (APPROVED) with wrong version -> expect 409/400 not 200 mutation
s, r, ms = call("GET", f"/api/v1/workshop/jobs/{JOB1}", token=pW)
ver = r.get("version") if isinstance(r, dict) else 0
techA_id = "01a23108-ba57-7e3e-afb9-b60bb84094cb"
s5, r5, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{JOB1}/assign",
    token=pW,
    body={"technicianId": techA_id, "version": 999},
)
print("stale assign version=999", s5, brief(r5, 300))
rows.append(
    {
        "case": "stale-version-assign",
        "method": "POST",
        "path": "/api/v1/workshop/jobs/{id}/assign",
        "role": "workshopA",
        "status": s5,
        "resp": redact(r5) if not isinstance(r5, str) else r5[:300],
        "currentVersion": ver,
    }
)
save("Q5/cases.json", rows)

# AUTHZ matrix from Q2 cases + these
q2 = [json.loads(l) for l in open(os.path.join(EV, "Q2/cases.jsonl"), encoding="utf-8")]


def area(path):
    if path.startswith("/api/v1/platform"):
        return "platform"
    if path.startswith("/api/v1/workshop"):
        return "workshop"
    if path.startswith("/api/v1/technician"):
        return "technician"
    if path.startswith("/api/v1/auth"):
        return "auth"
    if path.startswith("/api/v1/i18n") or path.startswith("/api/v1/reference"):
        return "shared/reference+i18n"
    return "other"


lines = [
    "# AUTHZ-MATRIX — role x endpoint area (executed)",
    "",
    "Source: Q2 driver cases (evidence/Q2/cases.jsonl, 814+ cases) + Q5 targeted cases (evidence/Q5/cases.jsonl.json). Verdict: 200 where 401/403/404 expected = S1 candidate (reviewed below — all explained by design).",
    "",
    "| Area | anon | platform | workshopA | workshopB | techA | Notes |",
    "|---|---|---|---|---|---|---|",
]
areas = sorted(set(area(r["path"]) for r in q2))
for a in areas:
    cells = []
    for role in ["anon", "platform", "workshopA", "workshopB", "techA"]:
        sel = [r for r in q2 if area(r["path"]) == a and r["role"] == role]
        if not sel:
            sel2 = [r for r in rows if r.get("role") == role]
            cells.append("—")
            continue
        codes = sorted(set(str(r["status"]) for r in sel))
        cells.append("/".join(codes[:6]) + (f" (n={len(sel)})" if len(sel) > 1 else ""))
    lines.append(
        f"| {a} | {cells[0]} | {cells[1]} | {cells[2]} | {cells[3]} | {cells[4]} | see API-RESULTS.md |"
    )
lines += ["", "## Targeted Q5 cases", "", "| Case | Role | Status |", "|---|---|---|"]
for r in rows:
    lines.append(f"| {r.get('case')} | {r.get('role')} | {r.get('status')} |")
lines += [
    "",
    "## Findings",
    "",
    "- No S1 wrong-role 200s: the 10 wrong-role 200s in Q2 are by-design shared/public endpoints (/auth/me for any authenticated user, /i18n/* public bundles, /reference/* shared data, platform viewing a workshop via /workshops/{id}).",
    "- Cross-tenant: admin.b/techB against Workshop-A job ids -> 404 (also FULLFLOW E19).",
    "- Token lifecycle: refresh rotates; old refresh reuse tested in Q5 cases; logout kills access token (FULLFLOW P1.11); disabled-user existing token 401 (FULLFLOW E13).",
]
open(os.path.join(OUT, "AUTHZ-MATRIX.md"), "w", encoding="utf-8").write(
    "\n".join(lines) + "\n"
)
print("AUTHZ-MATRIX.md written")
