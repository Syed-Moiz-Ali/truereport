import os
"""Inspect evidence rows for the B6 smoke job's failing item."""

import json, subprocess

JID = "01a2308f-10c6-7473-8ae3-34931b69eb6"
BIN = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"


def q(sql):
    r = subprocess.run(
        [
            BIN,
            "-h127.0.0.1",
            "-utruereport",
            "-p" + os.environ["DB_PASSWORD"],
            "truereport",
            "--batch",
            "--raw",
            "-e",
            sql,
        ],
        capture_output=True,
        text=True,
        timeout=30,
    )
    return r.stdout


print(
    q(
        "SELECT id, item_code, type, status, LEFT(sha256,12), created_at "
        "FROM platform_evidence_assets WHERE job_id = '" + JID + "' "
        "AND item_code = 'SUS-REA-01' AND status <> 'DELETED'"
    )
)
print(q("SELECT COUNT(*) FROM platform_evidence_assets WHERE status <> 'DELETED'"))
print(q("SELECT COUNT(*) FROM platform_sync_conflicts WHERE job_id = '" + JID + "'"))
