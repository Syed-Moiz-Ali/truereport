import sys, os, re, json, urllib.request, urllib.error

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

evdir("audit2")
rb_text = open(os.path.join(ROOT, "run-backend.ps1"), encoding="utf-8").read()
DBU = re.search(r"DB_USER='([^']+)'", rb_text).group(1)
DBP = re.search(r"DB_PASSWORD='([^']+)'", rb_text).group(1)
conn = pymysql.connect(
    host="127.0.0.1",
    port=3306,
    user=DBU,
    password=DBP,
    database="truereport",
    cursorclass=pymysql.cursors.DictCursor,
    autocommit=True,
)
cur = conn.cursor()


def SQL(sql, params=None):
    try:
        cur.execute(sql, params or ())
        if sql.strip().upper().startswith("SELECT"):
            return cur.fetchall()
        conn.commit()
        return {"rowcount": cur.rowcount}
    except Exception as e:
        return {"error": str(e)[:200]}


JOB = "01a26c0c-10e2-754d-9eff-234451718fd6"
at = login("a2.tech@truereport.test")["accessToken"]
wa = tok("workshopA")
CASES = []


def C(cid, surface, desc, method, path, token, body=None):
    s, r, ms = call(method, path, token=token, body=body)
    CASES.append(
        {
            "id": cid,
            "surface": surface,
            "desc": desc,
            "method": method,
            "path": path,
            "role": "a2tech" if token == at else "workshopA",
            "status": s,
            "resp": redact(r) if isinstance(r, dict) else str(r)[:400],
        }
    )
    print(f"{cid} {method} {path} -> {s} {brief(r, 350)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


# openapi resolve schema
spec = json.load(open(os.path.join(EV, "Q0/openapi.json"), encoding="utf-8"))
op = (
    spec["paths"]
    .get("/api/v1/technician/jobs/{id}/sync/conflicts/{itemCode}/resolve", {})
    .get("post", {})
)
print("resolve op:", op.get("requestBody"))
ref = (
    op.get("requestBody", {})
    .get("content", {})
    .get("application/json", {})
    .get("schema", {})
    .get("$ref", "")
)
if ref:
    print("schema:", spec["components"]["schemas"].get(ref.split("/")[-1]))

s, confs = C(
    "B-CONF-01",
    "sync/conflict",
    "list conflicts",
    "GET",
    f"/api/v1/technician/jobs/{JOB}/sync/conflicts",
    at,
)
print("conflicts list:", brief(confs, 600))
dbv = SQL("SELECT item_code,state FROM platform_sync_conflicts WHERE job_id=%s", (JOB,))
CASES[-1]["db_after"] = dbv
verdict(
    "B-CONF-01",
    "PASS" if s == 200 and isinstance(confs, list) and len(confs) >= 1 else "FAIL",
    f"DB={dbv}",
)
# get single conflict detail
s, det = C(
    "B-CONF-02",
    "sync/conflict",
    "conflict detail",
    "GET",
    f"/api/v1/technician/jobs/{JOB}/sync/conflicts/A2-ITEM-01",
    at,
)
verdict("B-CONF-02", "PASS" if s == 200 else "FAIL", brief(det, 300))
# try resolve shapes in order
resolved = False
for body in [
    {"action": "KEEP_SERVER"},
    {"action": "SERVER"},
    {"strategy": "SERVER"},
    {"resolution": "KEEP_SERVER"},
    {"choice": "SERVER"},
]:
    s, r = C(
        "B-CONF-03",
        "sync/conflict",
        f"resolve attempt {body}",
        "POST",
        f"/api/v1/technician/jobs/{JOB}/sync/conflicts/A2-ITEM-01/resolve",
        at,
        body,
    )
    print("  try", body, "->", s, brief(r, 250))
    if s == 200:
        resolved = True
        dbv = SQL(
            "SELECT result_code,server_revision FROM platform_assessments WHERE job_id=%s AND item_code='A2-ITEM-01'",
            (JOB,),
        )
        dbc = SQL("SELECT state FROM platform_sync_conflicts WHERE job_id=%s", (JOB,))
        CASES[-1]["db_after"] = {"assessment": dbv, "conflict": dbc}
        verdict("B-CONF-03", "PASS", f"body={body} DB assessment={dbv} conflict={dbc}")
        break
if not resolved:
    verdict("B-CONF-03", "FAIL", "no resolve shape accepted (see attempts above)")
# summary + complete
s, summ = C(
    "B-CONF-04",
    "sign-off",
    "summary after resolve",
    "GET",
    f"/api/v1/technician/jobs/{JOB}/summary",
    at,
)
verdict("B-CONF-04", "PASS" if s == 200 else "FAIL", brief(summ, 250))
import time

s, r = C(
    "B-CONF-05",
    "sign-off",
    "complete after resolve",
    "POST",
    f"/api/v1/technician/jobs/{JOB}/complete",
    at,
    {"clientRevision": int(time.time() * 1000) % 100000000},
)
dbv = SQL(
    "SELECT status,review_status,score,grade_code FROM platform_jobs WHERE id=%s",
    (JOB,),
)
CASES[-1]["db_after"] = dbv
verdict("B-CONF-05", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
if s == 200:
    s, r = C(
        "B-JOBA-APPROVE3",
        "reports",
        "approve",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/approve",
        wa,
        {},
    )
    dbv = SQL("SELECT status,review_status FROM platform_jobs WHERE id=%s", (JOB,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-APPROVE3", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-ACK3",
        "reports",
        "acknowledge",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/acknowledge",
        wa,
        {},
    )
    verdict("B-JOBA-ACK3", "PASS" if s == 200 else "FAIL", brief(r, 150))
    s, r = C(
        "B-JOBA-LINK3",
        "reports/public-links",
        "activate link",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/report/link",
        wa,
        {},
    )
    dbv = SQL(
        "SELECT status FROM platform_public_links WHERE job_id=%s ORDER BY created_at DESC LIMIT 1",
        (JOB,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-LINK3", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-PUBLISH3",
        "reports/public-links",
        "publish",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/publish",
        wa,
        {},
    )
    tokA = r.get("token") if isinstance(r, dict) else None
    dbv = SQL("SELECT status,publication_status FROM platform_jobs WHERE id=%s", (JOB,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-PUBLISH3", "PASS" if s == 200 and tokA else "FAIL", f"DB={dbv}")
    if tokA:
        try:
            with urllib.request.urlopen(
                urllib.request.Request(f"http://127.0.0.1:8080/r/{tokA}"), timeout=30
            ) as resp:
                code = resp.status
                ln = len(resp.read())
        except urllib.error.HTTPError as e:
            code = e.code
            ln = 0
        CASES.append(
            {
                "id": "B-JOBA-PUBLIC3",
                "surface": "public-links",
                "desc": "public page no-auth",
                "method": "GET",
                "path": "/r/<token>",
                "role": "anon",
                "status": code,
                "verdict": "PASS" if code == 200 else "FAIL",
                "resp": {"bytes": ln},
            }
        )
        # email delivery attempt (jobA approved+published)
        s, r = C(
            "B-DEL-03",
            "delivery",
            "send email delivery for published job",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/deliveries",
            wa,
            {"channel": "EMAIL", "recipient": "a2.customer@truereport.test"},
        )
        verdict("B-DEL-03", "INFO", f"status {s} {brief(r, 200)}")
        s, r = C(
            "B-JOBA-REVOKE3",
            "reports/public-links",
            "revoke link",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/report/link/revoke",
            wa,
            {"reasonCode": "CUSTOMER_REQUEST", "note": "AUDIT.2 cleanup"},
        )
        dbv = SQL(
            "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (JOB,)
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-JOBA-REVOKE3", "PASS" if s == 200 else "FAIL", f"DB={dbv}")

with open(os.path.join(EV, "audit2/B-cases-part3d.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print("3D done", [(c["id"], c.get("verdict"), c["status"]) for c in CASES])
