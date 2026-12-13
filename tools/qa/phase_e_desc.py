import os
"""Describe report/delivery tables."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
for t in ["report", "public", "deliver", "webhook", "audit"]:
    cur.execute("SHOW TABLES LIKE '%" + t + "%'")
    print(t, cur.fetchall())
for t in [
    "platform_report_versions",
    "platform_report_documents",
    "platform_public_links",
    "platform_audit_events",
    "delivery_requests",
    "delivery_webhook_events",
]:
    try:
        cur.execute("DESCRIBE " + t)
        print("==", t)
        for r in cur.fetchall():
            print("  ", r[0], r[1])
    except Exception as e:
        print("==", t, "ERR", e)
