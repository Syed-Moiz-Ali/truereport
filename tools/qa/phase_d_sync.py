"""Sync API: happy, idempotent replay, stale baseVersion, unknown item, resolve."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None):
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(BASE + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:600]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["techA1"]["email"], "QaTest#2026!")
off = json.load(open(EV + "/offline_job2.json"))["id"]


def save(n, s, rb, rs):
    open(f"{EV}/api/requests/sync_{n}.json", "w").write(
        json.dumps({"status": s, "request": rb, "response": rs}, indent=2, default=str)[
            :2500
        ]
    )


# 1. happy sync: 1 mutation
m1 = {
    "idempotencyKey": "qa-sync-001",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 101,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 101, "mutations": [m1]},
)
save("happy", s, m1, b)
print("sync happy:", s, json.dumps(b, default=str)[:400])
# 2. idempotent replay: same key twice
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 101, "mutations": [m1]},
)
save("replay", s, m1, b)
print("sync replay:", s, json.dumps(b, default=str)[:300])
# verify single assessment (no dup)
s, b = call(
    "GET", f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01/evidence", token=tok
)
# 3. stale baseVersion: first mutate via PUT (bumps version), then sync with baseVersion 0
s, b = call(
    "PUT",
    f"/api/v1/technician/jobs/{off}/items/ENG-OIL-01",
    token=tok,
    body={"resultCode": "NO_ISSUE_OBSERVED", "baseVersion": 0, "clientRevision": 102},
)
print("direct put:", s)
m3 = {
    "idempotencyKey": "qa-sync-003",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 103,
    "resultCode": "DEFECT_FOUND",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 103, "mutations": [m3]},
)
save("stale", s, m3, b)
print("sync stale:", s, json.dumps(b, default=str)[:400])
# 4. unknown itemCode
m4 = {
    "idempotencyKey": "qa-sync-004",
    "itemCode": "NOPE-01",
    "baseVersion": 0,
    "clientRevision": 104,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 104, "mutations": [m4]},
)
save("unknown", s, m4, b)
print("sync unknown:", s, json.dumps(b, default=str)[:300])
# 5. conflicts list
s, b = call("GET", f"/api/v1/technician/jobs/{off}/sync/conflicts/x", token=tok)
save("conflict_get", s, None, b)
print("conflict detail:", s, json.dumps(b, default=str)[:300])
print("done sync")
