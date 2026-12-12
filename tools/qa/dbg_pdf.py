"""Fetch admin + public PDFs for the B6 smoke job and diff (normalized)."""

import json, re, urllib.request

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-12-01/release-gate"


def login(e, pw):
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admT = login(fix["adminA"]["email"], "QaTest#2026!")
flow = json.load(open(f"{EV}/smoke/flow.json")) if False else None
# job id from latest smoke run output
import glob, os

JID = "01a23096-2a12-7ae4-9074-a0d186d918b9"
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/public-link",
    headers={"Authorization": "Bearer " + admT},
)
link = json.loads(urllib.request.urlopen(r, timeout=20).read())
pub = link["publicUrl"]
print("link:", pub[-40:], link["status"])

r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/report/pdf",
    headers={"Authorization": "Bearer " + admT},
)
admin_blob = urllib.request.urlopen(r, timeout=120).read()
r = urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"})
pubblob = urllib.request.urlopen(r, timeout=120).read()
print("sizes:", len(admin_blob), len(pubblob))

open(f"{EV}/smoke/admin.pdf", "wb").write(admin_blob)
open(f"{EV}/smoke/public.pdf", "wb").write(pubblob)


def norm(b):
    s = b
    s = re.sub(rb"/CreationDate \(D:[^)]*\)", b"/CreationDate (D:NORM)", s)
    s = re.sub(rb"/ModDate \(D:[^)]*\)", b"/ModDate (D:NORM)", s)
    s = re.sub(rb"[0-9a-fA-F\-_]{20,}", b"TOKEN", s)
    return s


na, nb = norm(admin_blob), norm(pubblob)
print("equal after normalization:", na == nb)
# find first differing window
for i in range(0, min(len(na), len(nb))):
    if na[i] != nb[i]:
        print("first diff at", i)
        print(" admin:", na[max(0, i - 80) : i + 120])
        print(" publi:", nb[max(0, i - 80) : i + 120])
        break
else:
    print("no diff within common length; len:", len(na), len(nb))
