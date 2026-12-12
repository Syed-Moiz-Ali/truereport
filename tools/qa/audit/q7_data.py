import sys, os, re, json, subprocess, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

evdir("Q7")
rb = open(os.path.join(ROOT, "run-backend.ps1"), encoding="utf-8").read()
user = re.search(r"DB_USER='([^']+)'", rb).group(1)
pw = re.search(r"DB_PASSWORD='([^']+)'", rb).group(1)
conn = pymysql.connect(
    host="127.0.0.1",
    port=3306,
    user=user,
    password=pw,
    database="truereport",
    cursorclass=pymysql.cursors.DictCursor,
)
cur = conn.cursor()


def q(label, sql):
    try:
        cur.execute(sql)
        rows = cur.fetchall()
        print(f"{label}: {rows}")
        return rows
    except Exception as e:
        print(f"{label}: ERROR {e}")
        return {"error": str(e)}


inv = {}
inv["table_count"] = q(
    "table_count",
    "SELECT COUNT(*) n FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='truereport'",
)
inv["flyway"] = q(
    "flyway",
    "SELECT COUNT(*) applied, MAX(CAST(version AS UNSIGNED)) maxv FROM flyway_schema_history WHERE success=1",
)
tables = [
    r["TABLE_NAME"]
    for r in q(
        "tables",
        "SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='truereport' ORDER BY TABLE_NAME",
    )
]
print("tables:", tables)
save("Q7/tables.json", tables)


def cols(t):
    cur.execute(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME=%s",
        (t,),
    )
    return [r["COLUMN_NAME"] for r in cur.fetchall()]


for pat in ["%assess%", "%evidence%", "%job%", "%member%", "%translat%", "%template%"]:
    cur.execute(
        "SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME LIKE %s",
        (pat,),
    )
    print(pat, [r["TABLE_NAME"] for r in cur.fetchall()])

# Invariants (schema-adaptive guesses, each guarded)
candidates = [
    (
        "assessments_without_job",
        "SELECT COUNT(*) n FROM job_item_assessments a LEFT JOIN jobs j ON j.id=a.job_id WHERE j.id IS NULL",
    ),
    ("evidence_rows", "SELECT COUNT(*) n FROM job_evidence"),
    (
        "evidence_without_assessment",
        "SELECT COUNT(*) n FROM job_evidence e LEFT JOIN job_item_assessments a ON a.job_id=e.job_id AND a.item_code=e.item_code WHERE a.id IS NULL",
    ),
    (
        "jobs_without_template_version",
        "SELECT COUNT(*) n FROM jobs WHERE template_version_id IS NULL",
    ),
    ("jobs_by_status", "SELECT status, COUNT(*) n FROM jobs GROUP BY status"),
    (
        "duplicate_active_memberships",
        "SELECT COUNT(*) n FROM (SELECT user_id, workshop_id, COUNT(*) c FROM workshop_memberships WHERE status='ACTIVE' GROUP BY user_id, workshop_id HAVING c>1) x",
    ),
    (
        "orphan_translations_item_draft",
        "SELECT COUNT(*) n FROM content_translations ct WHERE ct.entity_type='ITEM' AND ct.entity_id NOT IN (SELECT id FROM master_item_versions) AND ct.entity_id NOT IN (SELECT id FROM inspection_item_versions)",
    ),
]
for label, sql in candidates:
    inv[label] = q(label, sql)
# discover actual assessment/evidence table names and cols for the record
for t in tables:
    if any(k in t for k in ("assess", "evidence")):
        print(t, cols(t)[:20])
save("Q7/invariants.json", inv)
conn.close()
print("invariants done")

# Migration replay on scratch DB via mysql.exe
MYSQL = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
mig_root = os.path.join(ROOT, "server/src/main/resources/db/migration")
files = []
for dp, _, fns in os.walk(mig_root):
    for fn in fns:
        if fn.endswith(".sql"):
            files.append(os.path.join(dp, fn))


def vkey(p):
    m = re.search(r"[Vv](\d+)__", os.path.basename(p))
    return (0, int(m.group(1))) if m else (1, os.path.basename(p))


files.sort(key=vkey)
print(
    f"migration sql files recursive: {len(files)} first/last:",
    [os.path.basename(x) for x in files[:3]],
    [os.path.basename(x) for x in files[-3:]],
)
env = dict(os.environ)


def mysql_run(db, sql=None, infile=None):
    args = [MYSQL, "-h127.0.0.1", "-P3306", f"-u{user}", f"-p{pw}"]
    if db:
        args.append(db)
    inp = sql.encode() if sql else None
    if infile:
        inp = open(infile, "rb").read()
    r = subprocess.run(args, input=inp, capture_output=True, timeout=300)
    return r.returncode, (r.stdout + r.stderr).decode("utf-8", "replace")[-1500:]


replay = {"files": len(files), "started": time.strftime("%H:%M:%S")}
rc, out = mysql_run(None, sql="CREATE DATABASE IF NOT EXISTS truereport_audit_tmp;")
print("create tmp db rc", rc, out[-300:])
replay["create_db_rc"] = rc
ok = fail = 0
failures = []
t0 = time.time()
for f in files:
    rc, out = mysql_run("truereport_audit_tmp", infile=f)
    if rc == 0:
        ok += 1
    else:
        fail += 1
        failures.append({"file": os.path.relpath(f, ROOT), "rc": rc, "err": out[-400:]})
        print("FAIL", os.path.basename(f), out[-300:])
print(f"replay ok={ok} fail={fail} seconds={time.time() - t0:.1f}")
replay.update(
    {
        "ok": ok,
        "fail": fail,
        "seconds": round(time.time() - t0, 1),
        "failures": failures[:20],
    }
)
save("Q7/migration_replay.json", replay)
if rc == 0 or ok:
    # drop scratch db
    rc2, out2 = mysql_run(None, sql="DROP DATABASE IF EXISTS truereport_audit_tmp;")
    print("drop tmp db rc", rc2)
print("Q7 done")
