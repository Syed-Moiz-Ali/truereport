import os
"""QA-A1 jobC: scheduledAt API vs DB."""

import pymysql, json

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT reference, scheduled_at, created_at FROM platform_jobs WHERE status='CANCELLED' LIMIT 5"
)
for r in cur.fetchall():
    print(r)
