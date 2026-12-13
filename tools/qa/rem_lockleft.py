import os
"""Check lock IT leftovers."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT email, failed_login_count, locked_until IS NOT NULL FROM users WHERE email_normalized LIKE 'qa.lock%'"
)
for r in cur.fetchall():
    print(r)
