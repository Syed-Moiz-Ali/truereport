"""Repair: rebuild CSV from saved JSONs; retire QA-V-001 by id; deactivate duplicate workshop."""

import json, os, glob, csv, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/phase-b"
REQ = EV + "/api/requests"
BASE = "http://127.0.0.1:8080"


def call(m, p, token=None, body=None):
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    r = urllib.request.Request(BASE + p, data=data, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, json.loads(b)
        except:
            return e.code, b[:400]


def login(e, p):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": p})
    return b.get("accessToken")


plat = login("platform@truereport.test", "Truereport#Local123")
# 1. rebuild CSV from request JSONs
rows = []
for fp in sorted(glob.glob(REQ + "/*.json")):
    try:
        d = json.load(open(fp))
    except Exception as e:
        print("skip malformed:", os.path.basename(fp), str(e)[:80])
        continue
    if not isinstance(d, dict) or "method" not in d:
        print("skip non-record:", os.path.basename(fp))
        continue
    name = os.path.basename(fp)[:-5]
    parts = name.split("_", 1)
    group = parts[0] if len(parts) > 1 else "misc"
    rows.append(
        {
            "group": group,
            "method": d.get("method"),
            "path": d.get("path"),
            "scenario": name,
            "status": str(d.get("status")),
            "result": "",
            "notes": json.dumps(d.get("response"), default=str)[:180],
        }
    )
with open(EV + "/api_platform_checks.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)
print("rebuilt csv rows:", len(rows))
# 2. retire QA-V-001 by value id
s, b = call("GET", "/api/v1/platform/master/option-sets", token=plat)
iss = [x for x in b if x.get("code") == "ISSUE_TYPE"][0]
s, v = call(
    "GET", "/api/v1/platform/master/option-sets/" + iss["id"] + "/values", token=plat
)
qa = [x for x in v if x.get("code") == "QA-V-001"]
print("QA-V-001:", [(x.get("id"), x.get("status")) for x in qa])
if qa and qa[0].get("status") == "ACTIVE":
    vid = qa[0]["id"]
    s, r = call(
        "POST",
        "/api/v1/platform/master/option-sets/"
        + iss["id"]
        + "/values/"
        + vid
        + "/retire",
        token=plat,
        body={"reason": "QA cleanup"},
    )
    print("retire by id:", s, json.dumps(r, default=str)[:200])
    open(REQ + "/master_retire_value_QA.json", "w").write(
        json.dumps(
            {
                "method": "POST",
                "path": "option-sets/values/retire",
                "status": s,
                "request": {"reason": "QA cleanup"},
                "response": r,
            },
            indent=2,
            default=str,
        )
    )
# 3. find duplicate workshops named QA Workshop C / C Renamed and deactivate extras
s, ws = call("GET", "/api/v1/platform/workshops", token=plat)
print("workshops:", [(w.get("name"), w.get("status"), w.get("id")) for w in ws])
dups = [w for w in ws if w.get("name") in ("QA Workshop C", "QA Workshop C Renamed")]
print("dupes:", len(dups))
