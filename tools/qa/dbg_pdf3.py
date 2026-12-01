"""Full diff census between admin and public PDFs."""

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


def norm(b):
    s = re.sub(rb"/CreationDate \(D:[^)]*\)", b"/C(D:N)", b)
    s = re.sub(rb"/ModDate \(D:[^)]*\)", b"/M(D:N)", s)
    s = re.sub(rb"node\d+", b"nodeN", s)
    s = re.sub(rb"[0-9a-fA-F\-_]{24,}", b"TOK", s)
    return s


na, nb = norm(admin_blob), norm(pubblob)
print("lengths:", len(na), len(nb))
pats, i, n = Counter(), 0, min(len(na), len(nb))
while i < n:
    if na[i] != nb[i]:
        j = i
        while j < n and na[j] != nb[j]:
            j += 1
        a, b = na[max(0, i - 30) : i + 30], nb[max(0, i - 30) : i + 30]
        key = (re.sub(rb"[0-9]+", b"#", a[:60]), re.sub(rb"[0-9]+", b"#", b[:60]))
        pats[key] += j - i
        i = j
    i += 1
print("distinct diff shapes:", len(pats))
for (a, b), ln in pats.most_common(10):
    print("len", ln, "\n A:", a, "\n B:", b)
