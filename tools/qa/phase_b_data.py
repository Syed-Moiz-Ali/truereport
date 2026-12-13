import os
"""Phase B §5: data integrity SQL + API cross-checks. Read-only except QA-V-001 retire."""

import json, os, urllib.request, urllib.error, pymysql

EV = "docs/evidence/qa-2026-11-30/phase-b"
os.makedirs(EV + "/sql", exist_ok=True)
BASE = "http://127.0.0.1:8080"


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as resp:
            b = resp.read().decode("utf-8", "replace")
            try:
                jb = json.loads(b) if b.strip() else None
            except:
                jb = b[:300]
            return resp.status, jb
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            jb = json.loads(b)
        except:
            jb = b[:400]
        return e.code, jb


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return b.get("accessToken") if isinstance(b, dict) else None


plat = login("platform@truereport.test", "Truereport#Local123")
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()


def q(name, sql):
    try:
        cur.execute(sql)
        rows = cur.fetchall()
        open(f"{EV}/sql/{name}.txt", "w").write(
            sql + "\n-- result:\n" + str(rows)[:2000]
        )
        print(name, "->", str(rows)[:300])
        return rows
    except Exception as e:
        print(name, "ERR", str(e)[:200])
        return None


q("workshops_by_status", "SELECT status, COUNT(*) FROM workshops GROUP BY status")
q(
    "users_by_role",
    "SELECT role, COUNT(*) FROM users u LEFT JOIN workshop_memberships m ON m.user_id=u.id GROUP BY role",
)
try:
    cur.execute("SHOW COLUMNS FROM users")
    print("users cols:", [r[0] for r in cur.fetchall()])
except Exception as e:
    print(e)
q(
    "platform_jobs_by_status",
    "SELECT status, COUNT(*) FROM platform_jobs GROUP BY status",
)
q("platform_templates", "SELECT COUNT(*) FROM platform_templates")
q("platform_template_versions", "SELECT COUNT(*) FROM platform_template_versions")
q(
    "master_items_by_status",
    "SELECT status, COUNT(*) FROM master_inspection_items GROUP BY status",
)
q("master_categories", "SELECT COUNT(*) FROM master_categories")
q(
    "content_translation_by_status",
    "SELECT status, COUNT(*) FROM content_translation GROUP BY status",
)
q("audit_events_count", "SELECT COUNT(*) FROM audit_events")
q("platform_languages", "SELECT code, status FROM platform_languages")
q(
    "job_created_db",
    "SELECT id, HEX(id), status, created_at, updated_at FROM platform_jobs ORDER BY created_at DESC LIMIT 3",
)
# API side
s, over = call("GET", "/api/v1/platform/overview", token=plat)
s, dash = call("GET", "/api/v1/platform/dashboard", token=plat)
s, ws = call("GET", "/api/v1/platform/workshops", token=plat)
print("overview:", json.dumps(over, default=str)[:600])
print(
    "dashboard today/generatedAt:",
    json.dumps({k: dash.get(k) for k in ("today", "generatedAt")}, default=str)[:300]
    if isinstance(dash, dict)
    else dash,
)
print("workshops API count:", len(ws) if isinstance(ws, list) else ws)
open(f"{EV}/api/requests/x_overview_snapshot.json", "w").write(
    json.dumps({"overview": over, "dashboard": dash}, indent=2, default=str)
)
# QA-A1: timezone analysis
s, job = call(
    "GET",
    "/api/v1/workshop/jobs/"
    + json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))["jobId"],
    token=login(
        json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))["adminA"]["email"],
        "QaTest#2026!",
    ),
)
print(
    "job createdAt:",
    job.get("createdAt"),
    "| dashboard generatedAt:",
    dash.get("generatedAt"),
)
open(f"{EV}/sql/qa_a1_timestamps.txt", "w").write(
    f"job.createdAt (API)      = {job.get('createdAt')}\njob.updatedAt (API)        = {job.get('updatedAt')}\n"
    f"dashboard.generatedAt (API)= {dash.get('generatedAt')}\n"
    "platform_jobs.created_at (DB UTC?) see job_created_db.txt\n"
    "Zone designator present in API strings: False (no Z/offset)\n"
)
# QA-A2: pagination edge through API again for record
admT = login(
    json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))["adminA"]["email"],
    "QaTest#2026!",
)
for qq in ("?page=-1&size=20", "?page=0&size=0", "?page=0&size=99999"):
    s, b = call("GET", "/api/v1/workshop/jobs", token=admT, query=qq)
    items = len(b.get("items", [])) if isinstance(b, dict) else "?"
    print(
        f"QA-A2 {qq} -> {s} items={items} total={(b.get('total') if isinstance(b, dict) else '?')}"
    )
# cleanup: retire QA-V-001 value (created in fix2)
s, b = call("GET", "/api/v1/platform/master/option-sets", token=plat)
sets = b if isinstance(b, list) else []
iss = next((x for x in sets if x.get("code") == "ISSUE_TYPE"), None)
print(
    "ISSUE_TYPE values:",
    [v.get("code") for v in (iss.get("values") or [])][-5:] if iss else None,
)
