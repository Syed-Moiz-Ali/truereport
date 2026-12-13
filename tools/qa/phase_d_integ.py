import os
"""Phase D data integrity + perf (API)."""

import json, urllib.request, urllib.error, pymysql, time, statistics

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"


def call(method, path, token=None, body=None, query=""):
    import json as j

    url = BASE + path + query
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT = login(fix["techA1"]["email"], "QaTest#2026!")
job = fix["jobId"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()


def q(name, sql, args=None):
    cur.execute(sql, args or ())
    rows = cur.fetchall()
    open(f"{EV}/sql/{name}.txt", "w").write(sql + "\n-- result:\n" + str(rows)[:1200])
    print(name, "->", str(rows)[:200])


q(
    "techA1_assignments",
    "SELECT COUNT(*) FROM platform_job_assignments WHERE technician_id=%s AND unassigned_at IS NULL",
    (fix["techA1"]["id"],),
)
q(
    "jobA_assess",
    "SELECT COUNT(*), SUM(CASE WHEN state='COMPLETE' THEN 1 ELSE 0 END) FROM platform_assessments WHERE job_id=%s",
    (job,),
)
q(
    "jobA_evidence",
    "SELECT type, status, COUNT(*) FROM platform_evidence_assets WHERE job_id=%s GROUP BY type, status",
    (job,),
)
q(
    "jobA_results",
    "SELECT status, score, grade_code, safety_cap_applied FROM platform_jobs WHERE id=%s",
    (job,),
)
q(
    "jobA_times",
    "SELECT created_at, updated_at, completed_at FROM platform_jobs WHERE id=%s",
    (job,),
)
q(
    "jobA_sig",
    "SELECT signer_name, method, signed_at FROM platform_job_signatures WHERE job_id=%s",
    (job,),
)
s, b = call("GET", f"/api/v1/technician/jobs/{job}/summary", token=techT)
print(
    "api summary score/grade:",
    b.get("score"),
    b.get("gradeCode"),
    b.get("status") if isinstance(b, dict) else b,
)


def timed(path):
    import json as j

    r = urllib.request.Request(
        BASE + path,
        headers={"Accept": "application/json", "Authorization": "Bearer " + techT},
        method="GET",
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(r, timeout=30) as resp:
        resp.read()
    return (time.perf_counter() - t0) * 1000


out = {}
for name, path in [
    ("jobs_list", "/api/v1/technician/jobs?page=0&size=20"),
    ("job_detail", f"/api/v1/technician/jobs/{job}"),
    ("checklist", f"/api/v1/technician/jobs/{job}/checklist"),
    ("summary", f"/api/v1/technician/jobs/{job}/summary"),
]:
    ts = sorted(timed(path) for _ in range(20))
    out[name] = {"p50": round(statistics.median(ts), 1), "p95": round(ts[18], 1)}
    print(name, out[name], flush=True)
open(f"{EV}/perf/api_p50p95.json", "w").write(json.dumps(out, indent=2))
print("done integrity")
