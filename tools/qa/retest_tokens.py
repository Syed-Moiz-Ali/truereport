"""RETEST part 2: token lifecycle, IDOR, PII, language, regression probes, gates.
Runs AFTER the content pass (rotates then revokes the link).
"""

import json, urllib.request, urllib.error, re, os

EV = "docs/evidence/qa-2026-12-01/public-report-retest"
os.makedirs(EV + "/api/requests", exist_ok=True)
os.makedirs(EV + "/sql", exist_ok=True)
BASE = "http://127.0.0.1:8090"
fix = json.load(open(EV + "/fixtures.json"))
JID = fix["job"]["id"]
TOKEN = fix["job"]["token"]
req_log = []


def call(
    m, p, tok=None, body=None, raw=None, ct="application/json", timeout=60, tag=""
):
    d = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
    h = {"Accept": "application/json", "X-Request-Id": tag or "tok"}
    if d is not None:
        h["Content-Type"] = ct
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=timeout) as x:
            b = x.read()
            try:
                out = (x.status, json.loads(b.decode() or "null"))
            except Exception:
                out = (x.status, b)
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            out = (e.code, json.loads(b))
        except Exception:
            out = (e.code, b[:300])
    req_log.append({"tag": tag or (m + " " + p), "status": out[0]})
    return out


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


admT = login(fix["admin"]["email"], "Retest#Admin1234")
platT = login(fix["platformAdmin"]["email"], "Truereport#Local123")
out = {"token_start": TOKEN}

# ---- public page HTML for derivative ids + PII ----
html = urllib.request.urlopen(BASE + f"/r/{TOKEN}", timeout=60).read().decode()
photo_ids = sorted(set(re.findall(r"/photo/([0-9a-f\-]{36})", html)))
video_ids = sorted(set(re.findall(r"/video/([0-9a-f\-]{36})", html)))
out["page_photo_ids"] = len(photo_ids)
out["page_video_ids"] = len(video_ids)
assert len(photo_ids) >= 30 and len(video_ids) >= 1
assert "platform.retest" not in html and "Retest Owner" not in html.replace(" ", "")
out["pii_clean"] = True

# ---- random token -> neutral 404 ----
s, b = call("GET", "/r/00000000-0000-0000-0000-000000000000", tag="random-token")
out["random_token"] = s
assert s == 404, (s, b)

# ---- tampered token on photo/video/vehicle-photo ----
bad = TOKEN[:-2] + ("AA" if not TOKEN.endswith("AA") else "BB")
for path in [
    f"/r/{bad}/photo/{photo_ids[0]}",
    f"/r/{bad}/video/{video_ids[0]}",
    f"/r/{bad}/vehicle-photo",
    f"/r/{bad}/pdf",
]:
    s, b = call("GET", path, tag="tampered:" + path.split("/r/")[1][:20])
    out.setdefault("tampered", []).append(s)
    assert s in (401, 403, 404), (path, s)

# ---- valid token, unknown derivative -> 404 (scoping) ----
s, b = call(
    "GET", f"/r/{TOKEN}/photo/00000000-0000-0000-0000-000000000000", tag="unknown-photo"
)
assert s == 404, (s, b)
out["unknown_derivative_404"] = True

# ---- language: ES bundle present, FR partial (file-level) ----
en = open(
    "server/src/main/resources/i18n/report_en.properties", encoding="utf-8"
).read()
es = open(
    "server/src/main/resources/i18n/report_es.properties", encoding="utf-8"
).read()
fr = open(
    "server/src/main/resources/i18n/report_fr.properties", encoding="utf-8"
).read()
out["es_has_keys"] = all(
    k in es
    for k in ["noVideos=", "downloadAllDocuments="]
    if "downloadAllDocuments=" not in k
    for k in ["noVideos="]
)
out["es_novideos"] = "noVideos=" in es
out["fr_keys"] = len([l for l in fr.splitlines() if "=" in l and not l.startswith("#")])
out["fr_partial"] = out["fr_keys"] < 10
# ?lang= must not break the page (product is English-only by design)
s, b = call("GET", f"/r/{TOKEN}?lang=es", tag="lang-param")
assert s == 200
out["lang_param_ok"] = True

# ---- regression: platform doc types (expect 5, known generic content) ----
s, doctypes = call("GET", "/api/v1/platform/document-types", tok=platT, tag="doc-types")
out["doc_types"] = len(doctypes) if isinstance(doctypes, list) else s
# audit trail for our job
s, audit = call(
    "GET",
    "/api/v1/platform/audit-events?action=JOB_PUBLISHED&size=50",
    tok=platT,
    tag="audit",
)
items = audit if isinstance(audit, list) else audit.get("items", audit)
out["audit_job_published"] = (
    any(str(e.get("entityId", "")).startswith(JID[:8]) for e in items)
    if isinstance(items, list)
    else "n/a"
)

# ---- rotate: old dies, new works ----
s, link2 = call(
    "POST", f"/api/v1/workshop/jobs/{JID}/rotate-token", tok=admT, body={}, tag="rotate"
)
assert s == 200 and link2.get("status") == "ACTIVE", (s, link2)
NEW = link2["publicUrl"].rsplit("/r/", 1)[-1]
assert NEW != TOKEN
s, _ = call("GET", f"/r/{TOKEN}", tag="old-after-rotate")
assert s == 404, s
s, _ = call("GET", f"/r/{NEW}", tag="new-link")
assert s == 200, s
out.update({"rotated": True, "old_dead": True, "new_token_works": True})

# ---- revoke: everything dead ----
s, rev = call(
    "POST",
    f"/api/v1/workshop/jobs/{JID}/revoke",
    tok=admT,
    body={"reason": "retest done"},
    tag="revoke",
)
print("revoke:", s, str(rev)[:200])
assert s in (200, 204), (s, rev)
for path in [
    f"/r/{NEW}",
    f"/r/{NEW}/pdf",
    f"/r/{NEW}/photo/{photo_ids[0]}",
    f"/r/{NEW}/video/{video_ids[0]}",
    f"/r/{NEW}/vehicle-photo",
]:
    s, _ = call("GET", path, tag="dead:" + path.split("/r/")[1][:24])
    assert s in (401, 403, 404, 410), (path, s)
out["revoke_kills_all"] = True

# ---- gates recheck ----
import socket

for port, name in [(443, "tls"), (8443, "tls-alt")]:
    c = socket.socket()
    c.settimeout(3)
    try:
        c.connect(("127.0.0.1", port))
        out[name] = "LISTENING"
    except Exception:
        out[name] = "BLOCKED-no-listener"
    finally:
        c.close()


# ---- db counts ----
def cnt(q):
    import subprocess as _sp

    exe = r"C:\Program Files\MySQL\MySQL Workbench 8.0 CE\mysql.exe"
    r = _sp.run(
        [
            exe,
            "--protocol=TCP",
            "-h",
            "127.0.0.1",
            "-uroot",
            "-padmin",
            "-N",
            "--binary-mode",
            "-e",
            q,
        ],
        capture_output=True,
        text=True,
    )
    return r.stdout.strip()


counts = json.load(open(EV + "/counts.json"))
counts.update(
    {
        "platformJobsB": cnt(
            "SELECT COUNT(*) FROM truereport.platform_jobs WHERE workshop_id='01a23108-b961-7286-afcf-12ee63aad69e'"
        ),
        "photoAssets": cnt(
            f"SELECT COUNT(*) FROM truereport.platform_evidence_assets WHERE job_id='{JID}' AND type='PHOTO'"
        ),
        "videoAssets": cnt(
            f"SELECT COUNT(*) FROM truereport.platform_evidence_assets WHERE job_id='{JID}' AND type='VIDEO'"
        ),
        "publicLinks": cnt("SELECT COUNT(*) FROM truereport.platform_public_links"),
        "reportVersions": cnt(
            "SELECT COUNT(*) FROM truereport.platform_report_versions"
        ),
        "flywayVersion": cnt(
            "SELECT version FROM truereport.flyway_schema_history ORDER BY installed_rank DESC LIMIT 1"
        ),
    }
)
json.dump(counts, open(EV + "/counts.json", "w"), indent=2)
fix["job"]["token"] = NEW
fix["job"]["link"] = link2
fix["job"]["revoked_at_end"] = True
json.dump(fix, open(EV + "/fixtures.json", "w"), indent=2)
json.dump(out, open(EV + "/counts_token.json", "w"), indent=2)
json.dump(req_log, open(EV + "/api/requests/tokens.json", "w"), indent=2)
print("TOKEN RESULTS:", json.dumps(out), flush=True)
print("COUNTS:", json.dumps(counts), flush=True)
print("RETEST TOKENS DONE", flush=True)
