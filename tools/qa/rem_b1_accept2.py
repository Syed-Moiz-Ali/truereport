"""Batch 1 acceptance v2: publish-state aware + pdf poll."""

import json, urllib.request, urllib.error, time, io

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/remediation/batch1"
import os

os.makedirs(EV, exist_ok=True)


def call(
    m,
    p,
    body=None,
    tok=None,
    hdrs=None,
    raw=None,
    ct="application/json",
    accept="application/json",
):
    url = BASE + p
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": accept}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    if hdrs:
        h.update(hdrs)
    r = urllib.request.Request(url, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            return x.status, x.read(), dict(x.headers)
    except urllib.error.HTTPError as e:
        return e.code, e.read(), dict(e.headers)


def login(e, pw):
    s, b, h = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return json.loads(b.decode()).get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
jobA = fix["jobId"]
out = (
    json.load(open("docs/evidence/qa-2026-11-30/remediation/batch1/acceptance.json"))
    if os.path.exists("docs/evidence/qa-2026-11-30/remediation/batch1/acceptance.json")
    else {}
)
s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}", tok=admT)
print(
    "jobA:",
    s,
    json.loads(b.decode()).get("status"),
    json.loads(b.decode()).get("publicationStatus"),
    flush=True,
)
s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}/public-link", tok=admT)
print(
    "link now:",
    s,
    json.loads(b.decode()).get("status"),
    json.loads(b.decode()).get("publicUrl"),
    flush=True,
)
open(EV + "/qa_e1_link.json", "w").write(
    json.dumps(
        {"status": s, "response": json.loads(b.decode())}, indent=1, default=str
    )[:800]
)
# pdf: poll until ready
for i in range(12):
    s, b, h = call("GET", f"/api/v1/workshop/jobs/{jobA}/report", tok=admT)
    rep = json.loads(b.decode())
    if rep.get("pdfReady"):
        break
    time.sleep(10)
print("pdfReady:", rep.get("pdfReady"), "attempts:", rep.get("attempts"), flush=True)
s, b, h = call(
    "GET",
    f"/api/v1/workshop/jobs/{jobA}/report/pdf",
    tok=admT,
    accept="application/pdf",
)
open(EV + "/jobA_batch1.pdf", "wb").write(b)
from pypdf import PdfReader

r = PdfReader(io.BytesIO(b))
imgs = sum(len(p.images) for p in r.pages)
print("QA-E2 pages/images:", len(r.pages), imgs, flush=True)
out["QA-E2"] = {"status": s, "pages": len(r.pages), "images": imgs}
open(EV + "/acceptance.json", "w").write(json.dumps(out, indent=1))
print("saved", flush=True)
