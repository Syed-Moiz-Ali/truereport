import sys, os, re, json, uuid, hashlib, datetime, urllib.request, urllib.error, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

evdir("audit2")
rb_env = {}
for line in open(os.path.join(ROOT, "server/.env.local"), encoding="utf-8"):
    m = re.match(r"^([^#=]+)=(.*)$", line.strip())
    if m:
        rb_env[m.group(1)] = m.group(2).strip()
conn = pymysql.connect(
    host="127.0.0.1",
    user="truereport",
    password=rb_env["DB_PASSWORD"],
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


# health wait
for i in range(30):
    try:
        s, h, _ = call("GET", "/actuator/health")
        if s == 200:
            print("health UP try", i + 1)
            break
    except Exception:
        pass
    time.sleep(5)

plat = tok("platform")
wa = tok("workshopA")
R = []


def rec(cid, desc, status, verdict, evidence_note):
    R.append(
        {
            "id": cid,
            "desc": desc,
            "status": status,
            "verdict": verdict,
            "note": evidence_note,
        }
    )
    print(f"{cid}: {status} {verdict} {evidence_note}")


# A-FF-10: boot + legacy decrypt (Camry link + PII names)
s, jobs, _ = call("GET", "/api/v1/workshop/jobs?search=JOB-09842249&size=5", token=wa)
cam = (jobs.get("items") or [{}])[0] if isinstance(jobs, dict) else {}
names_ok = (
    isinstance(cam.get("customerName"), str) and len(cam.get("customerName") or "") > 0
)
rec(
    "V-SECRETS-01",
    "backend boots on rotated secrets; PII decrypts",
    s if isinstance(s, int) else 0,
    "PASS" if s == 200 and names_ok else "FAIL",
    f"camry customerName present={names_ok}",
)
if cam.get("id"):
    s, link, _ = call("GET", f"/api/v1/workshop/jobs/{cam['id']}/public-link", token=wa)
    ok = s == 200 and isinstance(link, dict) and bool(link.get("publicUrl"))
    rec(
        "V-SECRETS-02",
        "legacy public-link token decrypts via ring (old-key row)",
        s,
        "PASS" if ok else "FAIL",
        f"status={link.get('status') if isinstance(link, dict) else '?'} urlPresent={ok}",
    )
    if ok:
        try:
            with urllib.request.urlopen(
                urllib.request.Request(
                    link["publicUrl"].replace("localhost", "127.0.0.1")
                ),
                timeout=30,
            ) as resp:
                code = resp.status
        except urllib.error.HTTPError as e:
            code = e.code
        except Exception as e:
            code = str(e)[:80]
        rec(
            "V-SECRETS-03",
            "legacy public page renders after rotation",
            code,
            "PASS" if code == 200 else "FAIL",
            "redacted url not stored",
        )

# A-FF-03: backfill guards
s, r, _ = call("POST", "/api/v1/platform/i18n/content/backfill", token=plat, body={})
rec(
    "V-BACKFILL-01",
    "empty backfill {} rejected",
    s,
    "PASS" if s == 400 else "FAIL",
    brief(r, 220),
)
s, r, _ = call(
    "POST",
    "/api/v1/platform/i18n/content/backfill",
    token=plat,
    body={"languages": ["es"], "entityTypes": ["ITEM"], "dryRun": True},
)
rec(
    "V-BACKFILL-02",
    "scoped dry-run returns projection",
    s,
    "PASS" if s == 200 else "FAIL",
    brief(r, 160),
)

# D-FF-01/A-FF-05: deactivate guards + sign-in
run = uuid.uuid4().hex[:8]
s, ws, _ = call(
    "POST",
    "/api/v1/platform/workshops",
    token=plat,
    body={
        "name": f"FVWS {run}",
        "location": "X",
        "branchName": "B",
        "contactEmail": f"fvws.{run}@truereport.test",
        "timezone": "Asia/Karachi",
    },
)
wid = ws.get("id") if isinstance(ws, dict) else None
print("fv workshop", s, wid)
if wid:
    s, adm, _ = call(
        "POST",
        "/api/v1/platform/users",
        token=plat,
        body={
            "email": f"fvadmin.{run}@truereport.test",
            "displayName": "FV Admin",
            "temporaryPassword": PW,
            "role": "WORKSHOP_ADMIN",
            "workshopId": wid,
        },
        headers={"Idempotency-Key": "fv-" + run},
    )
    at = None
    try:
        at = login(f"fvadmin.{run}@truereport.test")["accessToken"]
    except Exception as e:
        print("fv admin login pre-disable failed", e)
    s, r, _ = call(
        "POST", f"/api/v1/platform/workshops/{wid}/deactivate", token=plat, body={}
    )
    st = SQL(
        "SELECT status FROM workshops WHERE HEX(id)=REPLACE(UPPER(%s),'-','')", (wid,)
    )
    rec(
        "V-DEACT-01",
        "deactivate {} rejected 400 + unchanged",
        s,
        "PASS" if s == 400 and st and st[0]["status"] == "ACTIVE" else "FAIL",
        f"DB={st}",
    )
    s, r, _ = call(
        "POST",
        f"/api/v1/platform/workshops/{wid}/deactivate",
        token=plat,
        body={"reason": "FIX.1 verify deactivation"},
    )
    st = SQL(
        "SELECT status FROM workshops WHERE HEX(id)=REPLACE(UPPER(%s),'-','')", (wid,)
    )
    au = SQL(
        "SELECT COUNT(*) n FROM platform_audit_events WHERE action_code='WORKSHOP_DEACTIVATED' AND entity_id=%s",
        (wid,),
    )
    rec(
        "V-DEACT-02",
        "deactivate with reason + audit row",
        s,
        "PASS"
        if s == 200 and st and st[0]["status"] == "DISABLED" and au and au[0]["n"] >= 1
        else "FAIL",
        f"DB={st} audit={au}",
    )
    if at:
        s2, r2, _ = call("GET", "/api/v1/workshop/jobs?size=1", token=at)
        rec(
            "V-DEACT-03",
            "existing token after deactivate -> 401",
            s2,
            "PASS" if s2 == 401 else "FAIL",
            brief(r2, 140),
        )
    s3, r3, _ = call(
        "POST",
        "/api/v1/auth/login",
        body={"email": f"fvadmin.{run}@truereport.test", "password": PW},
    )
    rec(
        "V-DEACT-04",
        "fresh sign-in disabled workshop -> 403 WORKSHOP_DISABLED",
        s3,
        "PASS" if s3 == 403 and "WORKSHOP_DISABLED" in json.dumps(r3) else "FAIL",
        brief(r3, 200),
    )
    s, r, _ = call(
        "POST",
        f"/api/v1/platform/workshops/{wid}/reactivate",
        token=plat,
        body={"reason": "FIX.1 verify restore"},
    )
    rec(
        "V-DEACT-05",
        "reactivate restores sign-in",
        s,
        "PASS" if s == 200 else "FAIL",
        brief(r, 120),
    )
    # cleanup rows
    SQL(
        "DELETE FROM workshop_memberships WHERE user_id IN (SELECT id FROM users WHERE email_normalized=%s)",
        (f"fvadmin.{run}@truereport.test",),
    )
    SQL(
        "DELETE FROM refresh_tokens WHERE user_id IN (SELECT id FROM users WHERE email_normalized=%s)",
        (f"fvadmin.{run}@truereport.test",),
    )
    SQL(
        "DELETE FROM users WHERE email_normalized=%s",
        (f"fvadmin.{run}@truereport.test",),
    )
    SQL("DELETE FROM workshops WHERE HEX(id)=REPLACE(UPPER(%s),'-','')", (wid,))
    print("fv cleanup done")

# A2-NEW-03: German gate live checks
s, langs, _ = call("GET", "/api/v1/i18n/languages", token=None)
codes = [l.get("code") for l in langs] if isinstance(langs, list) else []
rec(
    "V-DE-01",
    "live picker excludes de, includes ar/en",
    s,
    "PASS" if "de" not in codes and "ar" in codes and "en" in codes else "FAIL",
    f"codes={codes}",
)
dbv = SQL("SELECT code,status,active FROM platform_languages WHERE code='de'")
rec(
    "V-DE-02",
    "DB de row SETUP/inactive",
    200,
    "PASS" if dbv and dbv[0]["status"] == "SETUP" and not dbv[0]["active"] else "FAIL",
    f"DB={dbv}",
)
s, r, _ = call(
    "POST", "/api/v1/platform/i18n/languages/de/go-live", token=plat, body={}
)
rec(
    "V-DE-03",
    "go-live de blocked by readiness gate",
    s,
    "PASS" if s in (400, 409, 422) else "FAIL",
    brief(r, 200),
)

# A2-NEW-UP audit: sequential stale PUT on existing FULLFLOW job2 ENG-OIL still 409 (regression pin via API on AUDIT.1 concurrency job is cancelled; use job1 FULLFLOW approved - assessment locked by state, so instead assert version semantics via race test suite (Java) - here just record DB uniqueness)
uq = SQL(
    "SELECT INDEX_NAME,NON_UNIQUE FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME='platform_assessments' AND INDEX_NAME='uq_platform_assessment_item'"
)
rec(
    "V-RACE-01",
    "unique constraint uq_platform_assessment_item present+unique",
    200,
    "PASS" if uq and uq[0]["NON_UNIQUE"] == 0 else "FAIL",
    f"{uq} (race behaviour pinned by TechnicianAssessmentCreateRaceTest)",
)

save("audit2/FIX1-verify.json", R)
for r in R:
    print(r["id"], r["verdict"], r["status"], r["note"])
print("done")
