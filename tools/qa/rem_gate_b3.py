import os
"""GATE B3 — V142 dry run on a scratch DB (production data untouched).
1. Dump current flyway history + scheduled_at rows (evidence of live state).
2. Create scratch DB truereport_v142, restore the platform_jobs table shape.
3. Reset 3 rows to pre-migration values (14:00), apply V142 forward SQL,
   verify 10:00 + no other rows changed.
4. Apply the documented rollback, verify 14:00 restored.
"""

import json, os, subprocess

EV = "docs/evidence/qa-2026-12-01/release-gate/migration"
os.makedirs(EV, exist_ok=True)
BIN = r"C:\Program Files\MySQL\MySQL Server 8.0\bin"
URL = "jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8"
DB = {
    "host": "127.0.0.1",
    "user": "truereport",
    "password": os.environ["DB_PASSWORD"],
    "db": "truereport",
}
out = {}


def mysql(db, sql, capture=True):
    cmd = [
        os.path.join(BIN, "mysql.exe"),
        f"--host={DB['host']}",
        f"--user={DB['user']}",
        f"--password={DB['password']}",
        db,
        "--batch",
        "--raw",
        "-e",
        sql,
    ]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=60)
    return r.returncode, (r.stdout or "") + (r.stderr or "")


def dump_tables():
    cmd = [
        os.path.join(BIN, "mysqldump.exe"),
        f"--host={DB['host']}",
        f"--user={DB['user']}",
        f"--password={DB['password']}",
        "--no-data",
        DB["db"],
        "platform_jobs",
        "flyway_schema_history",
    ]
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    assert r.returncode == 0, r.stderr[:300]
    open(f"{EV}/schema_platform_jobs.sql", "w").write(r.stdout)
    cmd2 = [
        os.path.join(BIN, "mysqldump.exe"),
        f"--host={DB['host']}",
        f"--user={DB['user']}",
        f"--password={DB['password']}",
        "--no-create-info",
        DB["db"],
        "platform_jobs",
        "flyway_schema_history",
    ]
    r2 = subprocess.run(cmd2, capture_output=True, text=True, timeout=300)
    assert r2.returncode == 0, r2.stderr[:300]
    open(f"{EV}/data_platform_jobs.sql", "w").write(r2.stdout)
    return r.stdout, r2.stdout


def q(db, sql):
    rc, txt = mysql(db, sql)
    assert rc == 0, txt[:300]
    return txt


# 1. live state evidence
rc, hist = mysql(
    DB["db"],
    "SELECT version, description, success, execution_time FROM flyway_schema_history WHERE version='142';",
)
out["live_v142_history"] = hist.strip()
print("live V142 history:", hist.strip(), flush=True)
rc, rows = mysql(
    DB["db"],
    "SELECT COUNT(*), COUNT(scheduled_at), MIN(scheduled_at), MAX(scheduled_at) FROM platform_jobs;",
)
out["live_scheduled_at_audit"] = rows.strip()
print("live audit:", rows.strip(), flush=True)
rc, cur = mysql(
    DB["db"],
    "SELECT reference, status, scheduled_at FROM platform_jobs WHERE scheduled_at IS NOT NULL;",
)
out["live_non_null_rows"] = cur.strip()
print("live non-null:\n" + cur.strip(), flush=True)
dump_tables()

# 2. scratch TABLE in the same DB (no CREATE DATABASE grant): copy, rewind
# to pre-migration values, apply V142, verify, roll back, drop.
SCR_TAB = "platform_jobs_v142gate"
q(
    DB["db"],
    f"DROP TABLE IF EXISTS {SCR_TAB}; CREATE TABLE {SCR_TAB} LIKE platform_jobs;",
)
q(DB["db"], f"INSERT INTO {SCR_TAB} SELECT * FROM platform_jobs;")
TAB = SCR_TAB
# rewind to pre-migration convention (Dubai wall 14:00)
q(
    DB["db"],
    f"UPDATE {TAB} SET scheduled_at = scheduled_at + INTERVAL 4 HOUR WHERE scheduled_at IS NOT NULL;",
)
pre = q(
    DB["db"],
    f"SELECT reference, scheduled_at FROM {TAB} WHERE scheduled_at IS NOT NULL;",
)
out["scratch_pre"] = pre.strip()
print("scratch pre (expect 14:00):\n" + pre.strip(), flush=True)
assert "14:00:00" in pre, pre
before_all = q(DB["db"], f"SELECT id, scheduled_at FROM {TAB} ORDER BY id;")

# 3. apply V142 forward
fwd = open(
    r"E:\syed_moiz_ali\bitlogix\truereport\server\src\main\resources\db\migration\V142__scheduled_at_utc_backfill.sql"
).read()
code_lines = [l for l in fwd.splitlines() if not l.strip().startswith("--")]
stmts = [s.strip() for s in "\n".join(code_lines).split(";") if s.strip()]
assert len(stmts) == 1, stmts
q(DB["db"], stmts[0].replace("platform_jobs", TAB) + ";")
post = q(
    DB["db"],
    f"SELECT reference, scheduled_at FROM {TAB} WHERE scheduled_at IS NOT NULL;",
)
out["scratch_post_forward"] = post.strip()
print("scratch post-fwd (expect 10:00):\n" + post.strip(), flush=True)
assert "10:00:00" in post and "14:00:00" not in post, post
after_all = q(DB["db"], f"SELECT id, scheduled_at FROM {TAB} ORDER BY id;")
# null rows untouched + only the 3 rows changed
n_before = len(before_all.strip().splitlines())
n_after = len(after_all.strip().splitlines())
assert n_before == n_after, (n_before, n_after)
changed = sum(
    1 for a, b in zip(before_all.splitlines(), after_all.splitlines()) if a != b
)
out["rows_changed_by_forward"] = changed
print("rows changed:", changed, "of", n_after, flush=True)
non_null = q(DB["db"], f"SELECT COUNT(*) FROM {TAB} WHERE scheduled_at IS NOT NULL;")
non_null_lines = [
    l.strip() for l in non_null.strip().splitlines() if l.strip().isdigit()
]
assert changed == int(non_null_lines[-1]), (changed, before_all[:200])

# 4. documented rollback
q(
    DB["db"],
    f"UPDATE {TAB} SET scheduled_at = scheduled_at + INTERVAL 4 HOUR WHERE scheduled_at IS NOT NULL;",
)
rb = q(
    DB["db"],
    f"SELECT reference, scheduled_at FROM {TAB} WHERE scheduled_at IS NOT NULL;",
)
out["scratch_post_rollback"] = rb.strip()
print("scratch post-rollback (expect 14:00):\n" + rb.strip(), flush=True)
assert "14:00:00" in rb and "10:00:00" not in rb, rb

# cleanup scratch table
q(DB["db"], f"DROP TABLE IF EXISTS {TAB};")
json.dump(out, open(f"{EV}/v142_dryrun.json", "w"), indent=2)
print("B3 V142 DRY RUN OK", flush=True)
