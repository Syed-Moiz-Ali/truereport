import os
"""Phase C §6: workshop-A scoped KPI cross-checks."""

import json, urllib.request, urllib.error, pymysql

BASE = "http://127.0.0.1:8080"
EV = "docs/evidence/qa-2026-11-30/phase-c"


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
WSA = fix["workshopA"]


def q(name, sql, args=None):
    try:
        cur.execute(sql, args or ())
        rows = cur.fetchall()
        open(f"{EV}/sql/{name}.txt", "w").write(
            sql + "\n-- result:\n" + str(rows)[:1500]
        )
        print(name, "->", str(rows)[:250])
        return rows
    except Exception as e:
        print(name, "ERR", str(e)[:150])
        return None


q(
    "wsA_jobs_by_status",
    "SELECT status, COUNT(*) FROM platform_jobs WHERE workshop_id=UNHEX(REPLACE(%s,'-','')) GROUP BY status",
    (WSA,),
)
q(
    "wsA_members",
    "SELECT member_role, status, COUNT(*) FROM workshop_memberships WHERE workshop_id=UNHEX(REPLACE(%s,'-','')) GROUP BY member_role, status",
    (WSA,),
)
q("wsA_templates", "SELECT COUNT(*) FROM workshop_templates")
q(
    "wsA_platform_jobs_total",
    "SELECT COUNT(*) FROM platform_jobs WHERE workshop_id=UNHEX(REPLACE(%s,'-',''))",
    (WSA,),
)
for t in ["platform_notifications", "platform_report_documents"]:
    try:
        cur.execute(f"SHOW COLUMNS FROM {t}")
        print(t, "cols:", [r[0] for r in cur.fetchall()][:10])
    except Exception as e:
        print(t, "ERR", str(e)[:120])
s, b = call("GET", "/api/v1/workshop/jobs/counts", token=admA)
print("API counts:", b)
s, d = call("GET", "/api/v1/workshop/dashboard", token=admA)
open(f"{EV}/api/requests/ws_dashboard_snapshot.json", "w").write(
    json.dumps({"counts": b, "dashboard": d}, indent=2, default=str)[:4000]
)
print("dashboard keys:", list(d.keys()) if isinstance(d, dict) else d)
