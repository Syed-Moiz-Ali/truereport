"""Perf: p50/p95 for 20 runs (list/detail/dashboard)."""

import json, urllib.request, urllib.error, time, statistics

BASE = "http://127.0.0.1:8080"


def login(e, pw):
    import json as j

    d = j.dumps({"email": e, "password": pw}).encode()
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=d,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(r, timeout=20) as resp:
        return j.loads(resp.read().decode()).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = login(fix["adminA"]["email"], "QaTest#2026!")


def timed(path, query=""):
    import json as j

    r = urllib.request.Request(
        BASE + path + query,
        headers={"Accept": "application/json", "Authorization": f"Bearer {tok}"},
        method="GET",
    )
    t0 = time.perf_counter()
    with urllib.request.urlopen(r, timeout=30) as resp:
        resp.read()
    return (time.perf_counter() - t0) * 1000


out = {}
for name, path, q in [
    ("jobs_list", "/api/v1/workshop/jobs", "?page=0&size=20"),
    ("jobs_counts", "/api/v1/workshop/jobs/counts", ""),
    ("job_detail", f"/api/v1/workshop/jobs/{fix['jobId']}", ""),
    ("dashboard", "/api/v1/workshop/dashboard", ""),
]:
    ts = sorted(timed(path, q) for _ in range(20))
    out[name] = {
        "n": 20,
        "min": round(ts[0], 1),
        "p50": round(statistics.median(ts), 1),
        "p95": round(ts[int(0.95 * 20) - 1], 1),
        "max": round(ts[-1], 1),
    }
    print(name, out[name])
open("docs/evidence/qa-2026-11-30/phase-c/perf/api_p50p95.json", "w").write(
    json.dumps(out, indent=2)
)
