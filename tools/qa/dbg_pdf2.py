"""Find ALL differing windows between admin and public PDFs."""

import json, re, urllib.request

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
print("sizes:", len(admin_blob), len(pubblob))


def norm(b):
    s = re.sub(rb"/CreationDate \(D:[^)]*\)", b"/C(D:N)", b)
    s = re.sub(rb"/ModDate \(D:[^)]*\)", b"/M(D:N)", s)
    s = re.sub(rb"/ID \(node\d+\)", b"/ID(N)", s)
    s = re.sub(rb"[0-9a-fA-F\-_]{24,}", b"TOK", s)
    return s


na, nb = norm(admin_blob), norm(pubblob)
print("lengths:", len(na), len(nb))
count, i = 0, 0
n = min(len(na), len(nb))
while i < n and count < 5:
    if na[i] != nb[i]:
        print(f"--- diff {count} at {i} ---")
        print(" admin:", na[max(0, i - 60) : i + 120])
        print(" publi:", nb[max(0, i - 60) : i + 120])
        count += 1
        while i < n and na[i] != nb[i]:
            i += 1
    i += 1
print("total diff regions (first 5 shown):", count)
