"""Phase E flow2: deliveries + webhook + authz + report/link alternates (pre-publish safe parts)."""

import json, urllib.request, urllib.error, os, hmac, hashlib

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    raw=None,
    ct="application/json",
    qs="",
):
    url = BASE + path + qs
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json"}
    if data is not None:
        h["Content-Type"] = ct
    if token:
        h["Authorization"] = "Bearer " + token
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as resp:
            b = resp.read()
            ctype = resp.headers.get("Content-Type", "")
            if "json" in ctype or (b[:1] in (b"{", b"[")):
                try:
                    return (
                        resp.status,
                        json.loads(b.decode() or "null"),
                        dict(resp.headers),
                    )
                except Exception:
                    return resp.status, f"<{len(b)}b>", dict(resp.headers)
            return resp.status, (f"<{len(b)}b:{ctype}>", b), dict(resp.headers)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b), dict(e.headers)
        except Exception:
            return e.code, b[:600], dict(e.headers)


def login(e, pw):
    s, b, _ = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


def save(n, m, p, s, rb, rs):
    if isinstance(rs, tuple):
        rs = {"meta": rs[0]}
    if isinstance(rs, dict) and "token" in rs:
        rs = dict(rs)
        rs["token"] = "REDACTED"
    open(f"{REQ}/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs},
            indent=2,
            default=str,
        )[:4000]
    )


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
admBT = login(fix["adminB"]["email"], "QaTest#2026!")
techT = login(fix["techA1"]["email"], "QaTest#2026!")
platT = login("platform@truereport.test", "Truereport#Local123")
jobA = fix["jobId"]
rows = []


def rec(m, p, sc, st, res, note=""):
    rows.append(
        {
            "method": m,
            "path": p,
            "scenario": sc,
            "status": st,
            "result": res,
            "notes": note,
        }
    )


# delivery channels
s, b, _ = call("GET", "/api/v1/workshop/delivery-channels", token=admT)
save("channels", "GET", "delivery-channels", s, None, b)
print("channels:", s, json.dumps(b, default=str)[:300], flush=True)
# authz matrix on workshop routes (jobA)
for tok, label, exp in [
    (None, "anon", 401),
    (techT, "techA1", 403),
    (platT, "platform", 403),
    (admBT, "workshopB", 404),
]:
    s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}", token=tok)
    ok = (s == exp) or (label == "workshopB" and s in (403, 404))
    rec(
        "GET",
        "/workshop/jobs/{id}",
        label,
        s,
        "PASS" if ok else "CHECK",
        f"expected {exp}",
    )
    print(label, s, flush=True)
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/public-link", token=admBT)
print("workshopB public-link:", s, flush=True)
import csv

with open(EV + "/api/report_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(
        f, fieldnames=["method", "path", "scenario", "status", "result", "notes"]
    )
    w.writeheader()
    w.writerows(rows)
print("FLOW2-part DONE", flush=True)
