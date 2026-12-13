import os
"""Phase E data integrity + perf."""

import json, urllib.request, urllib.error, pymysql, time, statistics

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"


def call(
    method,
    path,
    token=None,
    body=None,
    raw=None,
    ct="application/json",
    qs="",
    accept="application/json",
):
    url = BASE + path + qs
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": accept}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            b = resp.read()
            try:
                return resp.status, json.loads(b.decode() or "null")
            except Exception:
                return resp.status, f"<{len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except Exception:
            return e.code, b[:300]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
jobA = fix["jobId"]
jobB = json.load(open(EV + "/second_job.json"))["id"]
c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()


def q(name, sql, args=None):
    cur.execute(sql, args or ())
    rows = cur.fetchall()
    open(f"{EV}/sql/{name}.txt", "w").write(sql + "\n-- result:\n" + str(rows)[:1500])
    print(name, "->", str(rows)[:250], flush=True)


q(
    "jobA_status",
    "SELECT status, review_status, publication_status, score, grade_code FROM platform_jobs WHERE id=%s",
    (jobA,),
)
q(
    "jobB_status",
    "SELECT status, review_status, score, grade_code FROM platform_jobs WHERE id=%s",
    (jobB,),
)
q(
    "report_version",
    "SELECT id, version_no, snapshot_hash, created_at FROM platform_report_versions WHERE job_id=%s",
    (jobA,),
)
q(
    "report_docs",
    "SELECT document_type_code, language, status, bytes FROM platform_report_documents WHERE report_version_id=(SELECT id FROM platform_report_versions WHERE job_id=%s ORDER BY version_no DESC LIMIT 1)",
    (jobA,),
)
q(
    "public_link",
    "SELECT status, pdf_download_enabled, activated_at, revoked_at FROM platform_public_links WHERE job_id=%s",
    (jobA,),
)
q(
    "evidence_counts_A",
    "SELECT type, status, COUNT(*) FROM platform_evidence_assets WHERE job_id=%s GROUP BY type, status",
    (jobA,),
)
q(
    "audit_A",
    "SELECT action_code, COUNT(*) FROM platform_audit_events WHERE entity_id=%s GROUP BY action_code",
    (jobA,),
)
q(
    "audit_B",
    "SELECT action_code, COUNT(*) FROM platform_audit_events WHERE entity_id=%s GROUP BY action_code",
    (jobB,),
)
s, b = call("GET", f"/api/v1/workshop/jobs/{jobA}/report", token=admT)
print(
    "api report version/status:",
    b.get("version"),
    b.get("generationStatus"),
    b.get("snapshotHash"),
    flush=True,
)
s, b = call("GET", f"/api/v1/workshop/jobs/{jobA}/public-link", token=admT)
print("api link:", b.get("status"), str(b.get("publicUrl"))[:60], flush=True)


def timed(path, accept="application/json"):
    r = urllib.request.Request(
        BASE + path,
        headers={"Accept": accept, "Authorization": "Bearer " + admT},
        method="GET",
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(r, timeout=60) as resp:
        resp.read()
    return (time.perf_counter() - t0) * 1000


out = {}
for name, path, acc in [
    ("review", f"/api/v1/workshop/jobs/{jobA}/review", "application/json"),
    ("report", f"/api/v1/workshop/jobs/{jobA}/report", "application/json"),
    ("report_pdf", f"/api/v1/workshop/jobs/{jobA}/report/pdf", "application/pdf"),
    ("public_link", f"/api/v1/workshop/jobs/{jobA}/public-link", "application/json"),
    ("dashboard", "/api/v1/workshop/dashboard", "application/json"),
]:
    ts = sorted(timed(path, acc) for _ in range(10))
    out[name] = {"p50": round(statistics.median(ts), 1), "p95": round(ts[8], 1)}
    print(name, out[name], flush=True)
pub = json.load(open(EV + "/public_link.json"))
token = pub["url"].rsplit("/r/", 1)[-1]
t0 = time.perf_counter()
urllib.request.urlopen(
    urllib.request.Request(BASE + f"/r/{token}", headers={"Accept": "text/html"}),
    timeout=60,
).read()
out["public_page_ms"] = round((time.perf_counter() - t0) * 1000, 1)
print("public_page_ms:", out["public_page_ms"], flush=True)
open(f"{EV}/perf/api_p50p95.json", "w").write(json.dumps(out, indent=2))
print("done integ", flush=True)
