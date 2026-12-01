"""Phase E: reject jobB -> verify status/audit/tech-visible; rotate+revoke jobA link."""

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


def save(n, m, p, s, rb, rs):
    if isinstance(rs, tuple):
        rs = {"meta": rs[0]}
    if isinstance(rs, dict) and "token" in rs:
        rs = dict(rs)
        rs["token"] = "REDACTED"
    open(f"{REQ}/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs},
            indent=2,
            default=str,
        )[:4000]
    )


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
jobB = json.load(open(EV + "/second_job.json"))["id"]
jobA = fix["jobId"]
s, b, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobB}/reject",
    token=admT,
    body={"reason": "QA reject E: brake photo blurry", "version": 1},
)
save("reject_B", "POST", "reject", s, {"reason": "QA reject E"}, b)
print("reject:", s, json.dumps(b, default=str)[:300], flush=True)
s, b, _ = call("GET", f"/api/v1/technician/jobs/{jobB}", token=techT)
save("tech_jobB_after_reject", "GET", "tech-job", s, None, b)
print("tech sees:", s, json.dumps(b, default=str)[:250], flush=True)
s, b, _ = call(
    "GET", f"/api/v1/platform/audit-events", token=platT, qs="?page=0&size=20"
)
save("audit_list", "GET", "audit-events", s, None, b)
print("audit:", s, json.dumps(b, default=str)[:400], flush=True)
# rotate then revoke jobA link
pub = json.load(open(EV + "/public_link.json"))
oldtok = pub["url"].rsplit("/r/", 1)[-1]
s, b, _ = call(
    "POST", f"/api/v1/workshop/jobs/{jobA}/rotate-token", token=admT, body={}
)
save("rotate_A", "POST", "rotate-token", s, None, b)
print("rotate:", s, flush=True)
newtok = b.get("token") if isinstance(b, dict) else None
import urllib.request as u


def pubget(t):
    try:
        r = u.Request(BASE + f"/r/{t}", headers={"Accept": "text/html"}, method="GET")
        with u.urlopen(r, timeout=30) as resp:
            return resp.status
    except u.HTTPError as e:
        return e.code


print("old token after rotate:", pubget(oldtok), flush=True)
if newtok:
    print("new token after rotate:", pubget(newtok), flush=True)
    s, b, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{jobA}/revoke",
        token=admT,
        body={"reason": "QA revoke E"},
    )
    save("revoke_A", "POST", "revoke", s, {"reason": "QA revoke E"}, b)
    print("revoke:", s, flush=True)
    print("new token after revoke:", pubget(newtok), flush=True)
    print("old token after revoke:", pubget(oldtok), flush=True)
    s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/public-link", token=admT)
    save("publiclink_after_revoke", "GET", "public-link", s, None, b)
    print("link state:", s, json.dumps(b, default=str)[:250], flush=True)
print("REJECT DONE", flush=True)
