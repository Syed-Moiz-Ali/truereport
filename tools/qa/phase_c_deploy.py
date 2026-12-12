"""Deployment lens (static + headers). Read-only."""

import urllib.request, urllib.error, json, ssl

BASE = "http://127.0.0.1:8080"


def get(path):
    r = urllib.request.Request(BASE + path, headers={"Accept": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=15) as resp:
            return resp.status, dict(resp.headers), resp.read().decode()[:400]
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read().decode()[:400]
    except Exception as e:
        return -1, {}, "ERR " + str(e)[:150]


for p in [
    "/actuator/health",
    "/actuator/info",
    "/actuator/prometheus",
    "/v3/api-docs",
    "/swagger-ui.html",
]:
    s, h, b = get(p)
    print(
        p,
        "->",
        s,
        "| server:",
        h.get("Server"),
        "|content-type:",
        str(h.get("Content-Type"))[:40],
    )
print("--- security headers on /api/v1/auth/login (OPTIONS) ---")
r = urllib.request.Request(BASE + "/api/v1/auth/login", method="OPTIONS")
try:
    with urllib.request.urlopen(r, timeout=15) as resp:
        for k in (
            "Strict-Transport-Security",
            "Content-Security-Policy",
            "X-Content-Type-Options",
            "X-Frame-Options",
            "Access-Control-Allow-Origin",
        ):
            print(k, "=", resp.headers.get(k))
except urllib.error.HTTPError as e:
    for k in (
        "Strict-Transport-Security",
        "Content-Security-Policy",
        "X-Content-Type-Options",
        "X-Frame-Options",
        "Access-Control-Allow-Origin",
    ):
        print(k, "=", e.headers.get(k))
open("docs/evidence/qa-2026-11-30/phase-c/deploy_headers.json", "w").write("checked")
