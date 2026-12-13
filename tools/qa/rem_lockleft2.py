import os
"""Find lockit row exactly."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute(
    "SELECT email, platform_admin, failed_login_count FROM users WHERE email_normalized = 'qa.lockit@truereport.test'"
)
print("exact:", cur.fetchall())
cur.execute("SELECT COUNT(*) FROM users")
print("total users:", cur.fetchone())
