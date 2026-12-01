"""QB-5 clean evidence: fresh create 201, then dupe 409."""

import json, urllib.request, urllib.error, random

BASE = "http://127.0.0.1:8090"


def call(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(BASE + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read().decode())
        except Exception:
            return e.code, None


t = json.loads(
    urllib.request.urlopen(
        urllib.request.Request(
            BASE + "/api/v1/auth/login",
            data=json.dumps(
                {"email": "platform@truereport.test", "password": "Truereport#Local123"}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    )
    .read()
    .decode()
).get("accessToken")
tag = str(random.randint(1000, 9999))
s1, b1 = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=t,
    body={"name": "B5 Live A", "contactEmail": f"qb5.live{tag}@truereport.test"},
)
s2, b2 = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=t,
    body={"name": "B5 Live B", "contactEmail": f"QB5.LIVE{tag}@truereport.test"},
)
print(
    "first:",
    s1,
    "dupe:",
    s2,
    (b2.get("code") if isinstance(b2, dict) else None),
    flush=True,
)
s3, b3 = call(
    "POST",
    "/api/v1/platform/workshops",
    tok=t,
    body={"name": "B5 Live A", "contactEmail": f"qb5.other{tag}@truereport.test"},
)
print("same-name-ok:", s3, flush=True)
open("docs/evidence/qa-2026-11-30/remediation/batch2/qb5_live.json", "w").write(
    json.dumps(
        {
            "first": s1,
            "dupe": s2,
            "dupeCode": b2.get("code") if isinstance(b2, dict) else None,
            "sameName": s3,
        },
        indent=1,
    )
)
