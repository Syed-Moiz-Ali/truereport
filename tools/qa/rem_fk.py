"""FKs referencing users."""

import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password="truereport123", db="truereport"
)
cur = c.cursor()
cur.execute("""SELECT TABLE_NAME, CONSTRAINT_NAME FROM information_schema.KEY_COLUMN_USAGE
WHERE REFERENCED_TABLE_NAME='users' AND TABLE_SCHEMA='truereport'""")
for r in cur.fetchall():
    print(r)
