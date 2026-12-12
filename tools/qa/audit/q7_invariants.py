import sys, os, re, json

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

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


def cols(t):
    cur.execute(
        "SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='truereport' AND TABLE_NAME=%s ORDER BY ORDINAL_POSITION",
        (t,),
    )
    return [r["COLUMN_NAME"] for r in cur.fetchall()]


inv = {}
for t in [
    "platform_jobs",
    "platform_assessments",
    "platform_evidence_assets",
    "content_translation",
    "platform_job_checklists",
]:
    print(t, cols(t))
inv["assessments_without_job"] = q(
    "awj",
    "SELECT COUNT(*) n FROM platform_assessments a LEFT JOIN platform_jobs j ON j.id=a.job_id WHERE j.id IS NULL",
)
inv["evidence_without_assessment"] = q(
    "ewa",
    "SELECT COUNT(*) n FROM platform_evidence_assets e LEFT JOIN platform_assessments a ON a.id=e.assessment_id WHERE e.assessment_id IS NOT NULL AND a.id IS NULL",
)
inv["evidence_total"] = q(
    "evtot",
    "SELECT COUNT(*) n, SUM(CASE WHEN category='PHOTO' THEN 1 ELSE 0 END) photos FROM platform_evidence_assets",
)
inv["jobs_without_template"] = q(
    "jwt", "SELECT COUNT(*) n FROM platform_jobs WHERE template_version_id IS NULL"
)
inv["jobs_by_status"] = q(
    "jbs", "SELECT status, COUNT(*) n FROM platform_jobs GROUP BY status"
)
inv["jobs_by_workshop"] = q(
    "jbw", "SELECT workshop_id, COUNT(*) n FROM platform_jobs GROUP BY workshop_id"
)
inv["checklists_without_job"] = q(
    "clwj",
    "SELECT COUNT(*) n FROM platform_job_checklists c LEFT JOIN platform_jobs j ON j.id=c.job_id WHERE j.id IS NULL",
)
inv["orphan_content_translations"] = q(
    "oct",
    "SELECT COUNT(*) n FROM content_translation ct WHERE ct.entity_type='ITEM' AND ct.entity_id NOT IN (SELECT id FROM platform_item_versions)",
)
inv["flyway_by_type"] = q(
    "flyway_by_type",
    "SELECT type, COUNT(*) n, MAX(version) maxv FROM flyway_schema_history GROUP BY type",
)
inv["duplicate_memberships"] = q(
    "dupmem",
    "SELECT COUNT(*) n FROM (SELECT user_id, workshop_id, COUNT(*) c FROM workshop_memberships WHERE status='ACTIVE' GROUP BY user_id, workshop_id HAVING c>1) x",
)
inv["users"] = q(
    "users", "SELECT COUNT(*) n, SUM(is_platform_admin) platform_admins FROM users"
)
inv["audit_events"] = q("audit", "SELECT COUNT(*) n FROM platform_audit_events")
inv["sync_conflicts"] = q("conflicts", "SELECT COUNT(*) n FROM platform_sync_conflicts")
inv["null_required"] = q(
    "nulls",
    "SELECT (SELECT COUNT(*) FROM platform_jobs WHERE customer_name IS NULL) job_null_customer, (SELECT COUNT(*) FROM platform_assessments WHERE result_code IS NULL) assess_null_result",
)
save("Q7/invariants2.json", inv)
conn.close()
print("done")
