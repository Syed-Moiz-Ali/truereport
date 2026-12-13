import os
"""Full OFF2 ENG row."""

import json, pymysql

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open("docs/evidence/qa-2026-11-30/phase-d/offline_job2.json"))["id"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT id, item_code, result_code, state, version, server_revision, client_revision, updated_at FROM platform_assessments WHERE job_id=%s",
    (off,),
)
for r in cur.fetchall():
    print(r)
cur.execute("SELECT COUNT(*) FROM platform_sync_conflicts WHERE job_id=%s", (off,))
print("all conflicts:", cur.fetchone())
