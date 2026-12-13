import os
"""Find recent test jobs."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT reference, status, customer_name, vehicle_plate, scheduled_at, created_at FROM platform_jobs ORDER BY created_at DESC LIMIT 8"
)
for r in cur.fetchall():
    print(r, flush=True)
