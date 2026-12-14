#!/usr/bin/env python3
"""FULLTEST S10: load probe — 50 VU x 60 s against five endpoints.

Runs each endpoint for 60 seconds with 50 concurrent threads on the live
local stack and reports request counts, errors, and latency percentiles
(p50/p95/p99/max). Bar: p95 < 500 ms and 0 errors on every endpoint.

Usage: python tools/qa/load_probe.py [--base http://127.0.0.1:8080]
       [--vus 50] [--seconds 60]
Writes evidence/fulltest/s10-load.json.
"""

import argparse
import http.client
import json
import pathlib
import re
import statistics
import sys
import threading
import time
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[2]


def load_password():
    text = (ROOT / "server" / ".env.local").read_text(encoding="utf-8")
    match = re.search(r"DEV_SEED_PASSWORD=([^\r\n]+)", text)
    return match.group(1).strip().strip('"').strip("'")


def login(base, email, password):
    body = json.dumps({"email": email, "password": password}).encode()
    req = urllib.request.Request(
        base + "/api/v1/auth/login",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.loads(resp.read())["accessToken"]


def percentile(sorted_values, pct):
    if not sorted_values:
        return None
    idx = min(len(sorted_values) - 1, int(len(sorted_values) * pct))
    return round(sorted_values[idx], 1)


def run_endpoint(name, path, token, base_parts, vus, seconds):
    host, port = base_parts
    latencies = []
    errors = []
    lock = threading.Lock()
    deadline = time.monotonic() + seconds

    def worker():
        # One persistent connection per VU (keep-alive), like k6: creating a
        # fresh socket per request exhausts Windows ephemeral ports at this
        # rate and manufactures client-side OSErrors (observed: 41k false
        # errors on /actuator/health in the first run).
        conn = http.client.HTTPConnection(host, port, timeout=30)
        headers = {}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        while time.monotonic() < deadline:
            start = time.monotonic()
            try:
                conn.request("GET", path, headers=headers)
                resp = conn.getresponse()
                resp.read()
                elapsed_ms = (time.monotonic() - start) * 1000
                with lock:
                    if resp.status == 200:
                        latencies.append(elapsed_ms)
                    else:
                        errors.append(f"HTTP {resp.status}")
            except Exception as exc:  # noqa: BLE001
                with lock:
                    errors.append(type(exc).__name__)
                try:
                    conn.close()
                except Exception:
                    pass
                conn = http.client.HTTPConnection(host, port, timeout=30)
        conn.close()

    threads = [threading.Thread(target=worker, daemon=True) for _ in range(vus)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()

    latencies.sort()
    result = {
        "endpoint": name,
        "path": path,
        "requests_ok": len(latencies),
        "errors": len(errors),
        "error_sample": errors[:5],
        "p50_ms": percentile(latencies, 0.50),
        "p95_ms": percentile(latencies, 0.95),
        "p99_ms": percentile(latencies, 0.99),
        "max_ms": round(latencies[-1], 1) if latencies else None,
        "mean_ms": round(statistics.mean(latencies), 1) if latencies else None,
    }
    print(
        f"{name}: ok={result['requests_ok']} errors={result['errors']} "
        f"p50={result['p50_ms']}ms p95={result['p95_ms']}ms "
        f"p99={result['p99_ms']}ms max={result['max_ms']}ms"
    )
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="http://127.0.0.1:8080")
    parser.add_argument("--vus", type=int, default=50)
    parser.add_argument("--seconds", type=int, default=60)
    args = parser.parse_args()

    match = re.match(r"https?://([^:/]+):?(\d+)?", args.base)
    host = match.group(1)
    port = int(match.group(2) or 80)

    password = load_password()
    platform_token = login(args.base, "platform@truereport.test", password)
    workshop_token = login(args.base, "admin.a@truereport.test", password)

    endpoints = [
        ("health", "/actuator/health", None),
        ("i18n-languages", "/api/v1/i18n/languages", None),
        ("ui-manifest", "/api/v1/i18n/ui-messages/technician/manifest", None),
        ("platform-overview", "/api/v1/platform/overview", platform_token),
        ("workshop-jobs", "/api/v1/workshop/jobs?page=0&size=20", workshop_token),
    ]

    results = []
    for name, path, token in endpoints:
        print(f"--- {name} ({args.vus} VU x {args.seconds}s) ---")
        results.append(
            run_endpoint(name, path, token, (host, port), args.vus, args.seconds)
        )

    passed = all(r["errors"] == 0 and (r["p95_ms"] or 999999) < 500 for r in results)
    out = ROOT / "evidence" / "fulltest" / "s10-load.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        json.dumps(
            {
                "vus": args.vus,
                "seconds_per_endpoint": args.seconds,
                "bar": "p95 < 500ms and 0 errors per endpoint",
                "passed": passed,
                "endpoints": results,
            },
            indent=1,
        ),
        encoding="utf-8",
    )
    print(f"wrote {out}; passed={passed}")
    sys.exit(0 if passed else 1)


if __name__ == "__main__":
    main()
