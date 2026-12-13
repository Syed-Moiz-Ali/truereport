import os
"""Check OFF2 assessments after offline UI session."""

import json, pymysql

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open("docs/evidence/qa-2026-11-30/phase-d/offline_job2.json"))["id"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT item_code, result_code, state, client_revision, server_revision FROM platform_assessments WHERE job_id=%s",
    (off,),
)
for r in cur.fetchall():
    print(r)
cur.execute(
    "SELECT COUNT(*) FROM platform_sync_conflicts WHERE job_id=%s AND state='OPEN'",
    (off,),
)
print("open conflicts:", cur.fetchone())
