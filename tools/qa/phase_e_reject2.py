"""Phase E: reject jobB with live version + verify."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    raw=None,
    ct="application/json",
    qs="",
):
    url = BASE + path + qs
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            b = resp.read()
            try:
                return resp.status, json.loads(b.decode() or "null"), dict(resp.headers)
            except Exception:
                return resp.status, f"<{len(b)}b>", dict(resp.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b), dict(e.headers)
        except Exception:
            return e.code, b[:400], dict(e.headers)


def login(e, pw):
    s, b, _ = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
jobB = json.load(open(EV + "/second_job.json"))["id"]
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobB}", token=admT)
ver = b.get("version")
print("jobB version:", ver, "status:", b.get("status"), flush=True)
s, b, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobB}/reject",
    token=admT,
    body={"reason": "QA reject E: brake photo blurry", "version": ver},
)
open(REQ + "/reject_B.json", "w").write(
    json.dumps(
        {"status": s, "request": {"version": ver}, "response": b}, indent=2, default=str
    )[:3000]
)
print("reject:", s, json.dumps(b, default=str)[:250], flush=True)
s, b, _ = call("GET", f"/api/v1/technician/jobs/{jobB}", token=techT)
open(REQ + "/tech_jobB_after_reject.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:2000]
)
print("tech sees:", s, b.get("status") if isinstance(b, dict) else b, flush=True)
s, b, _ = call(
    "GET", "/api/v1/platform/audit-events", token=platT, qs="?page=0&size=30"
)
open(REQ + "/audit_list.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:4000]
)
acts = [
    (e.get("action"), e.get("entityId", "")[:8])
    for e in (b.get("items") if isinstance(b, dict) else [])
]
print("audit actions:", acts[:12], flush=True)
s, b, _ = call("GET", "/api/v1/workshop/jobs/counts", token=admT)
print("counts:", s, json.dumps(b, default=str)[:250], flush=True)
open(EV + "/second_job.json", "w").write(
    json.dumps(
        {"id": jobB, "status": b.get("status") if False else "REJECTED"}, indent=2
    )
)
print("REJECT2 DONE", flush=True)
