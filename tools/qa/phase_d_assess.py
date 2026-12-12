"""Phase D: assess all 30 items NO_ISSUE, then check summary blockers (empirical)."""

import json, os, urllib.request, urllib.error

BASE = "http://127.0.0.1:8090"
EV = "docs/evidence/qa-2026-11-30/phase-d"
REQ = EV + "/api/requests"
os.makedirs(REQ, exist_ok=True)


def call(
    method,
    path,
    token=None,
    body=None,
    headers=None,
    query="",
    raw=None,
    ct="application/json",
):
    url = BASE + path + query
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
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read()
            try:
                return resp.status, json.loads(b.decode() or "null")
            except:
                return resp.status, f"<{resp.headers.get_content_type()} {len(b)}b>"
    except urllib.error.HTTPError as e:
        b = e.read().decode("utf-8", "replace")
        try:
            return e.code, json.loads(b)
        except:
            return e.code, b[:500]


def save(name, method, path, status, reqb, resb):
    open(f"{REQ}/{name}.json", "w").write(
        json.dumps(
            {
                "method": method,
                "path": path,
                "status": status,
                "request": reqb,
                "response": resb,
            },
            indent=2,
            default=str,
        )
    )


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken"), b


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
techT, bl = login(fix["techA1"]["email"], "QaTest#2026!")
print("2FA:", bl.get("requiresTwoFactor"))
job = fix["jobId"]
s, b = call("GET", f"/api/v1/technician/jobs/{job}/checklist", token=techT)
items = b["items"]
print("items:", len(items))
ok = 0
fails = []
for i, it in enumerate(items):
    s, b = call(
        "PUT",
        f"/api/v1/technician/jobs/{job}/items/{it['itemCode']}",
        token=techT,
        body={
            "resultCode": "NO_ISSUE_OBSERVED",
            "baseVersion": 0,
            "clientRevision": i + 1,
        },
    )
    if s == 200:
        ok += 1
    else:
        fails.append((it["itemCode"], s, b))
    if i == 0:
        save("assess_first", "PUT", "item", s, {"resultCode": "NO_ISSUE_OBSERVED"}, b)
print(f"assessed {ok}/{len(items)} fails:", fails[:3])
s, b = call("GET", f"/api/v1/technician/jobs/{job}/summary", token=techT)
save("summary_after_all_noissue", "GET", "summary", s, None, b)
print("summary:", s, json.dumps(b, default=str)[:600])
