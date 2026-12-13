import os
"""Debug QC-2 warnings."""

import json, urllib.request, urllib.error, pymysql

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
        return e.code, e.read().decode()[:200]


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
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT id, reference, status, vehicle_vin FROM platform_jobs WHERE vehicle_vin='1HGBH41JXMN109199'"
)
rows = cur.fetchall()
print("rows:", [(r[1], r[2], r[3]) for r in rows], flush=True)
for jid, ref, st, vin in rows:
    s, b = call("GET", f"/api/v1/workshop/jobs/{jid}", tok=t)
    print(ref, s, (b.get("warnings") if isinstance(b, dict) else b), flush=True)
