import sys, os, re, json, time, urllib.request, urllib.error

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
    print(f"{cid} {method} {path} -> {s} {brief(r, 300)}")
    return s, r


def verdict(cid, ok, note=""):
    for c in CASES:
        if c["id"] == cid:
            c["verdict"] = ok
            c["note"] = note
    print(f"  verdict {cid}: {ok} {note}")


s, r = C(
    "B-CONF-06",
    "sync/conflict",
    "resolve USE_SERVER",
    "POST",
    f"/api/v1/technician/jobs/{JOB}/sync/conflicts/A2-ITEM-01/resolve",
    at,
    {"resolution": "USE_SERVER"},
)
dbv = SQL(
    "SELECT result_code,server_revision FROM platform_assessments WHERE job_id=%s AND item_code='A2-ITEM-01'",
    (JOB,),
)
dbc = SQL(
    "SELECT state,COUNT(*) n FROM platform_sync_conflicts WHERE job_id=%s GROUP BY state",
    (JOB,),
)
CASES[-1]["db_after"] = {"assessment": dbv, "conflicts": dbc}
verdict(
    "B-CONF-06", "PASS" if s == 200 else "FAIL", f"assessment={dbv} conflicts={dbc}"
)
s, confs = C(
    "B-CONF-07",
    "sync/conflict",
    "conflicts after resolve",
    "GET",
    f"/api/v1/technician/jobs/{JOB}/sync/conflicts",
    at,
)
verdict("B-CONF-07", "PASS" if s == 200 else "FAIL", brief(confs, 250))
s, summ = C(
    "B-CONF-08",
    "sign-off",
    "summary after resolve (blockers cleared?)",
    "GET",
    f"/api/v1/technician/jobs/{JOB}/summary",
    at,
)
print("summary blockers:", summ.get("blockers") if isinstance(summ, dict) else summ)
if isinstance(summ, dict) and summ.get("blockers"):
    # resolve again if a second conflict remains open
    s, r = C(
        "B-CONF-09",
        "sync/conflict",
        "resolve second conflict USE_SERVER",
        "POST",
        f"/api/v1/technician/jobs/{JOB}/sync/conflicts/A2-ITEM-01/resolve",
        at,
        {"resolution": "USE_SERVER"},
    )
    verdict("B-CONF-09", "PASS" if s == 200 else "FAIL", brief(r, 200))
    s, summ = C(
        "B-CONF-10",
        "sign-off",
        "summary after second resolve",
        "GET",
        f"/api/v1/technician/jobs/{JOB}/summary",
        at,
    )
    print(
        "summary2 blockers:", summ.get("blockers") if isinstance(summ, dict) else summ
    )
s, r = C(
    "B-CONF-11",
    "sign-off",
    "complete after conflict resolution",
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
verdict("B-CONF-11", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
if s == 200:
    s, r = C(
        "B-JOBA-APPROVE4",
        "reports",
        "approve",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/approve",
        wa,
        {},
    )
    dbv = SQL("SELECT status,review_status FROM platform_jobs WHERE id=%s", (JOB,))
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-APPROVE4", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-ACK4",
        "reports",
        "acknowledge",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/acknowledge",
        wa,
        {},
    )
    verdict("B-JOBA-ACK4", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-JOBA-LINK4",
        "reports/public-links",
        "activate link",
        "POST",
        f"/api/v1/workshop/jobs/{JOB}/report/link",
        wa,
        {},
    )
    verdict("B-JOBA-LINK4", "PASS" if s == 200 else "FAIL", brief(r, 140))
    s, r = C(
        "B-JOBA-PDFTOGGLE4",
        "reports",
        "pdf toggle off",
        "PUT",
        f"/api/v1/workshop/jobs/{JOB}/report/pdf-download",
        wa,
        {"enabled": False},
    )
    dbv = SQL(
        "SELECT pdf_download_enabled FROM platform_public_links WHERE job_id=%s ORDER BY created_at DESC LIMIT 1",
        (JOB,),
    )
    CASES[-1]["db_after"] = dbv
    verdict("B-JOBA-PDFTOGGLE4", "PASS" if s == 200 else "FAIL", f"DB={dbv}")
    s, r = C(
        "B-JOBA-PDFTOGGLE24",
        "reports",
        "pdf toggle on",
        "PUT",
        f"/api/v1/workshop/jobs/{JOB}/report/pdf-download",
        wa,
        {"enabled": True},
    )
    verdict("B-JOBA-PDFTOGGLE24", "PASS" if s == 200 else "FAIL", brief(r, 120))
    s, r = C(
        "B-JOBA-PUBLISH4",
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
    verdict("B-JOBA-PUBLISH4", "PASS" if s == 200 and tokA else "FAIL", f"DB={dbv}")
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
                "id": "B-JOBA-PUBLIC4",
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
        s, r = C(
            "B-DEL-04",
            "delivery",
            "send EMAIL delivery",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/deliveries",
            wa,
            {"channel": "EMAIL", "recipient": "a2.customer@truereport.test"},
        )
        dbv = (
            SQL(
                "SELECT channel,status FROM delivery_requests WHERE job_id=%s ORDER BY created_at DESC LIMIT 2",
                (JOB,),
            )
            if True
            else None
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-DEL-04", "INFO", f"status {s} DB={dbv}")
        s, r = C(
            "B-JOBA-RETRY4",
            "reports",
            "report retry",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/report/retry",
            wa,
            {},
        )
        verdict("B-JOBA-RETRY4", "PASS" if s == 200 else "FAIL", brief(r, 140))
        req = urllib.request.Request(BASE + f"/api/v1/workshop/jobs/{JOB}/report/pdf")
        req.add_header("Authorization", "Bearer " + wa)
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                pdf = resp.read()
                pcode = resp.status
        except urllib.error.HTTPError as e:
            pdf = b""
            pcode = e.code
        CASES.append(
            {
                "id": "B-JOBA-PDF4",
                "surface": "reports",
                "desc": "workshop PDF bytes",
                "method": "GET",
                "path": "/workshop/jobs/{id}/report/pdf",
                "role": "workshopA",
                "status": pcode,
                "verdict": "PASS" if pcode == 200 and len(pdf) > 10000 else "FAIL",
                "resp": {"bytes": len(pdf)},
            }
        )
        s, r = C(
            "B-JOBA-ROTATE4",
            "reports/public-links",
            "rotate",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/rotate-token",
            wa,
            {},
        )
        verdict("B-JOBA-ROTATE4", "PASS" if s == 200 else "FAIL", brief(r, 120))
        s, r = C(
            "B-JOBA-REVOKE4",
            "reports/public-links",
            "revoke CUSTOMER_REQUEST",
            "POST",
            f"/api/v1/workshop/jobs/{JOB}/report/link/revoke",
            wa,
            {"reasonCode": "CUSTOMER_REQUEST", "note": "AUDIT.2 cleanup"},
        )
        dbv = SQL(
            "SELECT status,publication_status FROM platform_jobs WHERE id=%s", (JOB,)
        )
        CASES[-1]["db_after"] = dbv
        verdict("B-JOBA-REVOKE4", "PASS" if s == 200 else "FAIL", f"DB={dbv}")

with open(os.path.join(EV, "audit2/B-cases-part3e.jsonl"), "w", encoding="utf-8") as f:
    for c in CASES:
        f.write(json.dumps(c, default=str) + "\n")
print("3E done", [(c["id"], c.get("verdict"), c["status"]) for c in CASES])
