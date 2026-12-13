import os
"""QA-A1: scheduledAt/createdAt API vs DB."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT reference, scheduled_at, created_at FROM platform_jobs ORDER BY created_at DESC LIMIT 5"
)
for r in cur.fetchall():
    print(r)
