import os
"""QC-2 direct debug on known duplicate-VIN jobs."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            BASE + "/api/v1/auth/login",
            data=json.dumps(
                {"email": fix["adminA"]["email"], "password": "QaTest#2026!"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT id FROM platform_jobs WHERE reference IN ('JOB-2817BC3D','JOB-66D9416B')"
)
for (jid,) in cur.fetchall():
    s, b = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=t)
    print(jid[:8], s, (b.get("warnings") if isinstance(b, dict) else b), flush=True)
