"""Volume seed: 55 jobs + 5 techs in workshop A via API. No real emails."""

import json, urllib.request, urllib.error, time

BASE = "http://127.0.0.1:8080"


def call(method, path, token=None, body=None, headers=None, query=""):
    url = BASE + path + query
    import json as j

    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            b = resp.read().decode()
            return resp.status, (j.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        b = e.read().decode()
        try:
            return e.code, j.loads(b)
        except:
            return e.code, b[:200]


def login(e, pw):
    s, b = call("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
admA = login(fix["adminA"]["email"], "QaTest#2026!")
techs = [fix["techA1"]["id"], fix["techA2"]["id"]]
for i in range(5):
    em = f"qa.vol+{fix['timestamp']}t{i}@truereport.test"
    s, b = call(
        "POST",
        "/api/v1/workshop/technicians",
        token=admA,
        body={
            "email": em,
            "displayName": f"QA Vol Tech {i}",
            "initialPassword": "QaTest#2026!",
        },
        headers={"Idempotency-Key": f"qa-c-vol-t{i}-{fix['timestamp']}"},
    )
    tid = (b.get("userId") or b.get("id")) if isinstance(b, dict) else None
    print(f"tech {i}:", s, tid)
    if tid:
        techs.append(tid)
open("docs/evidence/qa-2026-11-30/phase-c/vol_techs.json", "w").write(json.dumps(techs))
ids = []
t0 = time.time()
for i in range(55):
    body = {
        "templateVersionId": fix["templateVersionId"],
        "customerName": f"QA Vol {i}",
        "customerPhone": "+971500000010",
        "customerEmail": f"qa.vol{i}@truereport.test",
        "vehicleVin": "1HGBH41JXMN109186",
        "vehicleMake": "Toyota",
        "vehicleModel": "Land Cruiser",
        "vehicleYear": 2024,
        "vehiclePlate": f"QA-VOL{i:03d}",
        "odometerValue": 15000 + i,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "preferredLanguage": "en",
        "scheduledAt": None,
        "assignedTechnicianId": techs[i % len(techs)],
        "consentGranted": True,
    }
    s, b = call(
        "POST",
        "/api/v1/workshop/jobs",
        token=admA,
        body=body,
        headers={"Idempotency-Key": f"qa-c-vol-j{i}-{fix['timestamp']}"},
    )
    jid = b.get("id") if isinstance(b, dict) else None
    ids.append(jid)
    if i % 10 == 9:
        print(f"jobs {i + 1}/55 elapsed={round(time.time() - t0, 1)}s")
print("created:", len([x for x in ids if x]), f"total={round(time.time() - t0, 1)}s")
open("docs/evidence/qa-2026-11-30/phase-c/vol_jobs.json", "w").write(json.dumps(ids))
s, b = call("GET", "/api/v1/workshop/jobs/counts", token=admA)
print("counts:", b)
