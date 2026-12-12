"""B6 tail v2: public PDF equality (normalized), revoke, dead checks."""

import json, re, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-12-01/release-gate"
BASE = "http://127.0.0.1:8090"
out = {}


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
link = json.loads(urllib.request.urlopen(r, timeout=20).read())
pub = link["publicUrl"]
assert link["status"] == "ACTIVE", link
r = urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"})
pubblob = urllib.request.urlopen(r, timeout=120).read()
print("admin:", len(admin_blob), "public:", len(pubblob), flush=True)


def _norm(b):
    return re.sub(
        rb"node\d+",
        b"nodeNORM",
        re.sub(rb"/(Creation|Mod)Date \(D:[^)]*\)", b"/\\1Date(D:N)", b),
    )


out["public_pdf_bytes"] = len(pubblob)
out["public_pdf_matches_admin"] = _norm(pubblob) == _norm(admin_blob)
out["public_pdf_raw_equal"] = pubblob == admin_blob
print(
    "normalized match:",
    out["public_pdf_matches_admin"],
    "| raw equal:",
    out["public_pdf_raw_equal"],
    flush=True,
)
assert out["public_pdf_matches_admin"], "content diverged"
open(f"{EV}/smoke/admin.pdf", "wb").write(admin_blob)
open(f"{EV}/smoke/public.pdf", "wb").write(pubblob)

r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/revoke",
    data=json.dumps({"reason": "B6 smoke revoke"}).encode(),
    headers={"Content-Type": "application/json", "Authorization": "Bearer " + admT},
    method="POST",
)
out["revoke"] = urllib.request.urlopen(r, timeout=20).status
print("revoke:", out["revoke"], flush=True)
assert out["revoke"] == 200
live_dead = pdf_dead = False
try:
    urllib.request.urlopen(
        urllib.request.Request(pub, headers={"Accept": "text/html"}), timeout=20
    )
except urllib.error.HTTPError as e:
    live_dead = e.code in (404, 410)
try:
    urllib.request.urlopen(
        urllib.request.Request(pub + "/pdf", headers={"Accept": "application/pdf"}),
        timeout=20,
    )
except urllib.error.HTTPError as e:
    pdf_dead = e.code in (404, 410)
out["public_dead_after_revoke"] = live_dead
out["public_pdf_dead_after_revoke"] = pdf_dead
out["revoked_fetch_dead"] = live_dead
print("public dead:", live_dead, "| pdf dead:", pdf_dead, flush=True)
assert live_dead and pdf_dead, out
json.dump(out, open(f"{EV}/smoke/tail.json", "w"), indent=2)
print("B6 TAIL DONE", flush=True)
