"""Show what the normalized-away long tokens are."""

import json, re, urllib.request
from collections import Counter

BASE = "http://127.0.0.1:8090"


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
JID = "01a23096-2a12-7ae4-9074-a0d186d918b9"
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/report/pdf",
    headers={"Authorization": "Bearer " + admT},
)
admin_blob = urllib.request.urlopen(r, timeout=120).read()
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/public-link",
    headers={"Authorization": "Bearer " + admT},
)
pub = json.loads(urllib.request.urlopen(r, timeout=20).read())["publicUrl"]
pubblob = urllib.request.urlopen(
    urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"}),
    timeout=120,
).read()

toks_a = Counter(re.findall(rb"[0-9a-fA-F\-_]{24,}", admin_blob))
toks_b = Counter(re.findall(rb"[0-9a-fA-F\-_]{24,}", pubblob))
print("admin distinct long tokens:", len(toks_a), "total:", sum(toks_a.values()))
print("public distinct long tokens:", len(toks_b), "total:", sum(toks_b.values()))
only_a = [t for t in toks_a if t not in toks_b][:10]
only_b = [t for t in toks_b if t not in toks_a][:10]
print("only in admin:", [t[:60] for t in only_a])
print("only in public:", [t[:60] for t in only_b])
# context of first admin-only token
if only_a:
    i = admin_blob.find(only_a[0])
    print("admin ctx:", admin_blob[max(0, i - 100) : i + 100])
if only_b:
    j = pubblob.find(only_b[0])
    print("public ctx:", pubblob[max(0, j - 100) : j + 100])
