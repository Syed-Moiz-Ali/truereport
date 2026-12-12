"""Phase E flow1: review -> approve -> publish -> link/qr -> report/pdf -> public."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-e"
REQ = EV + "/api/requests"
import os

os.makedirs(REQ, exist_ok=True)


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
    rs2 = rs
    if isinstance(rs, tuple):
        rs2 = {"meta": rs[0]}
    if isinstance(rs2, dict) and "token" in rs2:
        rs2 = dict(rs2)
        rs2["token"] = "REDACTED"
    open(f"{REQ}/{n}.json", "w").write(
        json.dumps(
            {"method": m, "path": p, "status": s, "request": rb, "response": rs2},
            indent=2,
            default=str,
        )[:4000]
    )


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
jobA = fix["jobId"]
jobB = json.load(open(EV + "/second_job.json"))["id"]
print("jobA:", jobA, "jobB:", jobB, flush=True)
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/review", token=admT)
save("review_jobA", "GET", "review", s, None, b)
print(
    "review:",
    s,
    "items:",
    len(b.get("items", [])) if isinstance(b, dict) else "?",
    flush=True,
)
if isinstance(b, dict):
    print(
        "score/grade/cap:",
        b.get("score"),
        b.get("gradeCode"),
        b.get("safetyCapApplied"),
        flush=True,
    )
s, b, _ = call("GET", f"/api/v1/workshop/jobs/counts", token=admT)
save("counts_before", "GET", "counts", s, None, b)
print("counts:", s, json.dumps(b, default=str)[:300], flush=True)
s, b, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/approve",
    token=admT,
    body={"reason": "QA approve E"},
    headers={"Idempotency-Key": "qa-e-approve-A"},
)
save("approve_A", "POST", "approve", s, {"reason": "QA approve E"}, b)
print("approve:", s, json.dumps(b, default=str)[:300], flush=True)
s2, b2, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/approve",
    token=admT,
    body={"reason": "QA approve E"},
    headers={"Idempotency-Key": "qa-e-approve-A"},
)
save("approve_A_replay", "POST", "approve-replay", s2, {"idem": "qa-e-approve-A"}, b2)
print("approve replay:", s2, flush=True)
s, b, _ = call(
    "POST",
    f"/api/v1/workshop/jobs/{jobA}/publish",
    token=admT,
    body={"pdfDownloadEnabled": True},
    headers={"Idempotency-Key": "qa-e-pub-A"},
)
save("publish_A", "POST", "publish", s, {"pdfDownloadEnabled": True}, b)
print("publish:", s, json.dumps(b, default=str)[:500], flush=True)
pub = b if isinstance(b, dict) else {}
open(EV + "/public_link.json", "w").write(
    json.dumps(
        {
            "url": pub.get("publicUrl"),
            "qrUrl": pub.get("qrUrl"),
            "status": pub.get("status"),
        },
        indent=2,
        default=str,
    )
)
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/public-link", token=admT)
save("publiclink_get", "GET", "public-link", s, None, b)
print("public-link:", s, flush=True)
s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}/qr", token=admT)
print("qr:", s, h.get("Content-Type"), h.get("Cache-Control"), flush=True)
if s == 200 and isinstance(b, tuple):
    open(EV + "/qr/jobA.png", "wb").write(b[1])
    save(
        "qr_get",
        "GET",
        "qr",
        s,
        None,
        {"bytes": b[0], "contentType": h.get("Content-Type")},
    )
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/report", token=admT)
save("report_get", "GET", "report", s, None, b)
print("report:", s, json.dumps(b, default=str)[:500], flush=True)
s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}/report/pdf", token=admT)
print(
    "pdf:",
    s,
    h.get("Content-Type"),
    h.get("Content-Disposition"),
    h.get("Cache-Control"),
    flush=True,
)
if s == 200 and isinstance(b, tuple):
    open(EV + "/pdf/jobA.pdf", "wb").write(b[1])
    print("pdf bytes:", len(b[1]), flush=True)
    save(
        "report_pdf",
        "GET",
        "report/pdf",
        s,
        None,
        {
            "bytes": b[0],
            "contentType": h.get("Content-Type"),
            "disposition": h.get("Content-Disposition"),
        },
    )
s, b, _ = call("GET", f"/api/v1/workshop/jobs/{jobA}/documents", token=admT)
save("documents", "GET", "documents", s, None, b)
print("documents:", s, json.dumps(b, default=str)[:300], flush=True)
print("FLOW1 DONE", flush=True)
