import os
"""Look up where a 'duplicate' video sha lives in the DB."""

import hashlib, glob, json, os, subprocess

files = sorted(
    glob.glob(os.path.join("C:/Users/sanja/AppData/Local/Temp", "gate_vid_*.mp4"))
)
hs = [hashlib.sha256(open(f, "rb").read()).hexdigest() for f in files]
print("sample sha:", hs[5])
BIN = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
q = (
    "SELECT job_id, item_code, type, status, created_at FROM platform_evidence_assets "
    "WHERE sha256 = '" + hs[5] + "'"
)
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
        q,
    ],
    capture_output=True,
    text=True,
    timeout=30,
)
print("STDOUT:", r.stdout[-900:])
print("STDERR:", r.stderr[:200])
