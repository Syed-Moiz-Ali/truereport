import os
"""Find QA TZ jobs."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT reference, status, scheduled_at FROM platform_jobs WHERE customer_name='QA TZ'"
)
for r in cur.fetchall():
    print(r, flush=True)
