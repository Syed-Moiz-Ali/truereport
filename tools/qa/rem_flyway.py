import os
"""Flyway head check."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT version, success FROM flyway_schema_history ORDER BY installed_rank DESC LIMIT 3"
)
for r in cur.fetchall():
    print(r)
