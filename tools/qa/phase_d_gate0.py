import os
"""Phase D gate 0: verify 8090 = TrueReport, fixtures intact."""

import json, urllib.request, urllib.error, pymysql

BASE = "http://127.0.0.1:8090"


def call(method, path, body=None):
    import json as j

    url = BASE + path
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json", "Content-Type": "application/json"}
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, j.loads(resp.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


print("--- health ---")
print(call("GET", "/actuator/health"))
print("--- swagger (expect 404 prod-style? dev may 200) ---")
print(call("GET", "/v3/api-docs")[0])
print("--- logins ---")
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
ok = True
for label, em, pw in [
    ("platform", "platform@truereport.test", "Truereport#Local123"),
    ("adminA", fix["adminA"]["email"], "QaTest#2026!"),
    ("techA1", fix["techA1"]["email"], "QaTest#2026!"),
]:
    s, b = call("POST", "/api/v1/auth/login", body={"email": em, "password": pw})
    tok = b.get("accessToken") if isinstance(b, dict) else None
    r2f = b.get("requiresTwoFactor") if isinstance(b, dict) else "?"
    print(label, s, "token" if tok else "NO TOKEN", "2FA=" + str(r2f))
    ok = ok and bool(tok) and r2f is False
print("--- counts ---")
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
exp = {"platform_jobs": 62, "workshops": 5, "users": 17}
for t, e in exp.items():
    cur.execute(f"SELECT COUNT(*) FROM {t}")
    n = cur.fetchone()[0]
    print(t, n, "expected~" + str(e), "OK" if n == e else "MISMATCH")
    ok = ok and (n == e)
cur.execute(
    "SELECT member_role, COUNT(*) FROM workshop_memberships WHERE status='ACTIVE' AND member_role='TECHNICIAN'"
)
print("active technicians:", cur.fetchone())
open("docs/evidence/qa-2026-11-30/phase-d_00_verify.json", "w").write(
    json.dumps({"ok": ok}, indent=1)
)
print(
    "GATE0:", "PASS - backend is TrueReport, fixtures intact" if ok else "FAIL - STOP"
)
