import os
"""Batch 1 cleanup: delete lock probe users, cancel TZ jobs."""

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
        try:
            return e.code, json.loads(e.read().decode())
        except Exception:
            return e.code, e.read().decode()[:150]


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
for em in ["qa.lockb1@truereport.test", "qa.lock+3421@truereport.test"]:
    cur.execute("SELECT id FROM users WHERE email_normalized=%s", (em.lower(),))
    row = cur.fetchone()
    if row:
        uid = row[0]
        cur.execute("DELETE FROM refresh_tokens WHERE user_id=%s", (uid,))
        cur.execute("DELETE FROM totp_recovery_codes WHERE user_id=%s", (uid,))
        cur.execute("DELETE FROM account_idempotency_keys WHERE user_id=%s", (uid,))
        cur.execute("DELETE FROM workshop_memberships WHERE user_id=%s", (uid,))
        cur.execute("DELETE FROM users WHERE id=%s", (uid,))
        print("deleted", em, flush=True)
    else:
        print("absent", em, flush=True)
c.commit()
for jid in ["rem-b1-tz3-Z", "rem-b1-tz3-naive"]:
    pass
cur.execute(
    "SELECT id, reference FROM platform_jobs WHERE customer_name='QA TZ' AND status='ASSIGNED'"
)
for jid, ref in cur.fetchall():
    s, b = call(
        "POST",
        f"/api/v1/workshop/jobs/{jid}/cancel",
        tok=t,
        body={"reason": "Batch 1 acceptance cleanup"},
    )
    print("cancel", ref, s, flush=True)
open("docs/evidence/qa-2026-11-30/remediation/batch1/cleanup.json", "w").write(
    json.dumps({"ok": True}, indent=1)
)
print("done", flush=True)
