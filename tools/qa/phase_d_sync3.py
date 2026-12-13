import os
"""Verify no-duplicate + genuine stale-baseVersion conflict."""

import json, urllib.request, urllib.error, pymysql

BASE = "http://127.0.0.1:8090"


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
off = json.load(open("docs/evidence/qa-2026-11-30/phase-d/offline_job2.json"))["id"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT COUNT(*) FROM platform_assessments WHERE job_id=%s AND item_code='ENG-OIL-01'",
    (off,),
)
print("assessment rows for OFF2/ENG-OIL-01:", cur.fetchone())
# genuine stale: valid NO_ISSUE, baseVersion 0 (server at 1), new key
m = {
    "idempotencyKey": "qa-sync-105",
    "itemCode": "ENG-OIL-01",
    "baseVersion": 0,
    "clientRevision": 205,
    "resultCode": "NO_ISSUE_OBSERVED",
}
s, b = call(
    "POST",
    f"/api/v1/technician/jobs/{off}/sync",
    token=tok,
    body={"clientRevision": 205, "mutations": [m]},
)
print("stale-valid:", s, json.dumps(b, default=str)[:700])
open("docs/evidence/qa-2026-11-30/phase-d/api/requests/sync_stale2.json", "w").write(
    json.dumps({"status": s, "response": b}, indent=2, default=str)[:2500]
)
cur.execute(
    "SELECT COUNT(*) FROM platform_assessments WHERE job_id=%s AND item_code='ENG-OIL-01'",
    (off,),
)
print("rows after stale:", cur.fetchone())
