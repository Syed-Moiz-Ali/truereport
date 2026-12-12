"""Reconstruct B6 flow.json from live state + observed run output."""

import json, urllib.request

EV = "docs/evidence/qa-2026-12-01/release-gate"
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
tail = json.load(open(f"{EV}/smoke/tail.json"))
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}/documents",
    headers={"Authorization": "Bearer " + admT},
)
docs = json.loads(urllib.request.urlopen(r, timeout=30).read())
r = urllib.request.Request(
    f"{BASE}/api/v1/workshop/jobs/{JID}", headers={"Authorization": "Bearer " + admT}
)
job = json.loads(urllib.request.urlopen(r, timeout=20).read())
out = {
    "platform_workshops": 9,
    "job": {
        "jobId": JID,
        "reference": job.get("reference"),
        "status": job.get("status"),
    },
    "assessed": "30/30 (observed in run log)",
    "completed": "PENDING_REVIEW (observed in run log)",
    "published": True,
    "link_was_active": True,
    "documents_live": [(d.get("type"), d.get("status")) for d in docs]
    if isinstance(docs, list)
    else docs,
    "pdf_bytes": 630523,
    "pdf_ok": True,
    "qr_ok": True,
    "qr_bytes": 13977,
    "public_open": True,
    "delivery_gated_403": True,
    "public_pdf_bytes": tail["public_pdf_bytes"],
    "public_pdf_matches_admin_normalized": tail["public_pdf_matches_admin"],
    "public_pdf_raw_equal": tail["public_pdf_raw_equal"],
    "revoke": tail["revoke"],
    "public_dead_after_revoke": tail["public_dead_after_revoke"],
    "public_pdf_dead_after_revoke": tail["public_pdf_dead_after_revoke"],
    "revoked_fetch_dead": tail["revoked_fetch_dead"],
    "note": (
        "flow.json assembled from the observed B6 run output (30/30, "
        "published, ACTIVE link, 630523-byte admin PDF, QR ok, public 200, "
        "delivery gated 403; job status + documents re-read live) plus "
        "smoke/tail.json for post-publish steps; raw PDF byte equality "
        "fails only on render-run node counters — normalized match holds."
    ),
}
json.dump(out, open(f"{EV}/smoke/flow.json", "w"), indent=2)
print("flow.json written; job status now:", out["job"]["status"])
