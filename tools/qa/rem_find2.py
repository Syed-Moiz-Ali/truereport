import os
"""Find the QC-2 jobs."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT reference, status, vehicle_vin, created_at FROM platform_jobs ORDER BY created_at DESC LIMIT 6"
)
for r in cur.fetchall():
    print(r, flush=True)
