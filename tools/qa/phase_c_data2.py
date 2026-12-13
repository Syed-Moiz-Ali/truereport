import os
"""Phase C §6 fix: string UUID scope for platform_jobs."""

import json, pymysql

EV = "docs/evidence/qa-2026-11-30/phase-c"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
WSA = fix["workshopA"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()


def q(name, sql):
    cur.execute(sql)
    rows = cur.fetchall()
    open(f"{EV}/sql/{name}.txt", "w").write(sql + "\n-- result:\n" + str(rows)[:1500])
    print(name, "->", str(rows)[:400])


q(
    "wsA_jobs_by_status",
    f"SELECT status, COUNT(*) FROM platform_jobs WHERE workshop_id='{WSA}' GROUP BY status",
)
q("wsA_jobs_total", f"SELECT COUNT(*) FROM platform_jobs WHERE workshop_id='{WSA}'")
q(
    "wsB_jobs_total",
    f"SELECT COUNT(*) FROM platform_jobs WHERE workshop_id='{fix['workshopB']}'",
)
q(
    "wsA_notifications_unread",
    "SELECT COUNT(*) FROM platform_notifications WHERE read_at IS NULL",
)
q(
    "wsA_notifications_by_ws",
    "SELECT workshop_id, COUNT(*) FROM platform_notifications GROUP BY workshop_id",
)
q(
    "report_documents_failed",
    "SELECT status, COUNT(*) FROM platform_report_documents GROUP BY status",
)
q(
    "wsA_staff_active",
    f"SELECT member_role, COUNT(*) FROM workshop_memberships WHERE workshop_id=UNHEX(REPLACE('{WSA}','-','')) AND status='ACTIVE' GROUP BY member_role",
)
