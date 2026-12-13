import os
"""Audit scheduled_at rows for backfill."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT COUNT(*), COUNT(scheduled_at), MIN(scheduled_at), MAX(scheduled_at) FROM platform_jobs"
)
print("total/with/min/max:", cur.fetchone(), flush=True)
cur.execute(
    "SELECT COUNT(*) FROM platform_jobs WHERE scheduled_at IS NOT NULL AND (scheduled_at < '2024-01-01' OR scheduled_at > '2030-01-01')"
)
print("out-of-range:", cur.fetchone(), flush=True)
cur.execute(
    "SELECT reference, status, scheduled_at, created_at FROM platform_jobs WHERE scheduled_at IS NOT NULL ORDER BY scheduled_at DESC LIMIT 8"
)
for r in cur.fetchall():
    print(r, flush=True)
cur.execute(
    "SELECT TABLE_NAME FROM information_schema.columns WHERE table_schema='truereport' AND column_name='scheduled_at'"
)
print("tables with scheduled_at:", cur.fetchall(), flush=True)
