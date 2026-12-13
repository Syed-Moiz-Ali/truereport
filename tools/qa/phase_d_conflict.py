import os
"""True conflict: baseVersion 5 vs server 0 -> conflict row; then resolve."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None):
    import json as j

    url = BASE + path
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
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
    open(f"{EV}/api/requests/{n}.json", "w").write(
        json.dumps({"status": s, "request": rb, "response": rs}, indent=2, default=str)[
            :2500
        ]
    )


m = {
    "idempotencyKey": "qa-sync-201",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 5,
    "clientRevision": 301,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 301, "mutations": [m]},
)
save("sync_conflict", s, m, b)
print("conflict attempt:", s, json.dumps(b, default=str)[:600])
s, b = call("GET", f"/api/v1/technician/jobs/{off}/summary", token=tok)
save("summary_conflict", s, None, b)
print("summary:", s, json.dumps(b, default=str)[:400])
import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT item_code, state FROM platform_sync_conflicts WHERE job_id=%s", (off,)
)
print("conflict rows:", cur.fetchall())
# resolve with correct baseVersion
m2 = {
    "idempotencyKey": "qa-sync-202",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 302,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 302, "mutations": [m2]},
)
save("sync_resolve", s, m2, b)
print("resolve:", s, json.dumps(b, default=str)[:300])
cur.execute(
    "SELECT item_code, state FROM platform_sync_conflicts WHERE job_id=%s", (off,)
)
print("conflict rows after:", cur.fetchall())
print("done")
