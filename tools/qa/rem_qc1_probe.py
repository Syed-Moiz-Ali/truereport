import os
"""QC-1 diagnosis: disposable tech, bad logins, DB state after each."""

import json, urllib.request, urllib.error, pymysql, time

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
        with urllib.request.urlopen(r, timeout=20) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read().decode())
        except Exception:
            return e.code, e.read().decode()[:150]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return s, b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
s, b = login(fix["adminA"]["email"], "QaTest#2026!")
adm = b.get("accessToken")
import random

em = f"qa.lock+{random.randint(1000, 9999)}@truereport.test"
s, b = call(
    "POST",
    "/api/v1/workshop/technicians",
    body={"email": em, "displayName": "Lock Probe", "initialPassword": "QaTest#2026!"},
    tok=adm,
)
print("create tech:", s)
# need idempotency key header; retry with raw
if s != 201:
    import urllib.request as u

    d = json.dumps(
        {"email": em, "displayName": "Lock Probe", "initialPassword": "QaTest#2026!"}
    ).encode()
    r = u.Request(
        BASE + "/api/v1/workshop/technicians",
        data=d,
        headers={
            "Accept": "application/json",
            "Content-Type": "application/json",
            "Authorization": "Bearer " + adm,
            "Idempotency-Key": "qa-lock-1",
        },
        method="POST",
    )
    try:
        with u.urlopen(r, timeout=20) as x:
            print("create tech2:", x.status)
    except u.HTTPError as e:
        print("create tech2:", e.code, e.read().decode()[:200])
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()


def db():
    cur.execute(
        "SELECT failed_login_count, locked_until FROM users WHERE email_normalized=%s",
        (em.lower(),),
    )
    return cur.fetchone()


for i in range(1, 8):
    s, b = login(em, "Wrong#0000!")
    print(f"attempt {i}:", s, db(), flush=True)
s, b = login(em, "QaTest#2026!")
print("valid after 7 bad:", s, db(), flush=True)
open("docs/evidence/qa-2026-11-30/remediation/qc1_probe.json", "w").write(
    json.dumps({"email": em, "note": "disposable lockout probe"}, indent=1)
)
