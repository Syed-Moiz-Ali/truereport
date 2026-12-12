import sys, os, json, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

evdir("Q3")
wa = tok("workshopA")
plat = tok("platform")
rows = []


def C(label, method, path, token, body=None, headers=None):
    s, r, ms = call(method, path, token=token, body=body, headers=headers)
    rows.append(
        {
            "case": label,
            "method": method,
            "path": path,
            "status": s,
            "resp": redact(r) if not isinstance(r, str) else r[:400],
        }
    )
    print(f"{label}: {method} {path} -> {s} {brief(r, 300)}")
    return s, r


# disposable AUDIT job from TPL-30 published version
TPLV = "01a2310d-dd9a-7293-bb0d-aabbab89eb52"
TECH_A = "01a23108-ba57-7e3e-afb9-b60bb84094cb"
s, job, _ = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=wa,
    body={
        "templateVersionId": TPLV,
        "customerName": "AUDIT-Job",
        "customerPhone": "+971500000001",
        "vehicleVin": "1HGCM82633A004352",
        "vehicleMake": "Toyota",
        "vehicleModel": "Camry",
        "vehicleYear": 2022,
        "vehicleYear2": None,
        "vehiclePlate": "AUDIT-001",
        "odometerValue": 1000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "assignedTechnicianId": TECH_A,
        "consentGranted": True,
    },
    headers={"Idempotency-Key": str(uuid.uuid4())},
)
# remove accidental null vehicleYear2 if server rejected? record
print("create AUDIT job:", s, brief(job, 300))
rows.append(
    {
        "case": "create-audit-job",
        "status": s,
        "resp": redact(job) if not isinstance(job, str) else job[:300],
    }
)
jobid = job.get("id") if isinstance(job, dict) else None
if jobid:
    # reschedule (try reason + scheduledAt shapes)
    s, r, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{jobid}/reschedule",
        token=wa,
        body={"reason": "AUDIT reschedule test", "scheduledAt": "2026-12-20T09:00:00Z"},
    )
    print("reschedule attempt1", s, brief(r, 300))
    rows.append(
        {
            "case": "job-reschedule-1",
            "status": s,
            "resp": redact(r) if not isinstance(r, str) else r[:300],
        }
    )
    if s >= 400:
        s, r, _ = call("GET", f"/api/v1/workshop/jobs/{jobid}", token=wa)
        print(
            "job after reschedule attempt:",
            r.get("status"),
            r.get("scheduledAt") if isinstance(r, dict) else "",
        )
    # reject on non-submitted job (expect 409)
    s, r, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{jobid}/reject",
        token=wa,
        body={"reason": "AUDIT reject test"},
    )
    print("reject non-submitted", s, brief(r, 300))
    rows.append(
        {
            "case": "job-reject-nonsubmitted",
            "status": s,
            "resp": redact(r) if not isinstance(r, str) else r[:300],
        }
    )
    # cancel (terminal for this disposable job)
    s, r, _ = call(
        "POST",
        f"/api/v1/workshop/jobs/{jobid}/cancel",
        token=wa,
        body={"reason": "AUDIT cancel test"},
    )
    print("cancel", s, brief(r, 300))
    rows.append(
        {
            "case": "job-cancel",
            "status": s,
            "resp": redact(r) if not isinstance(r, str) else r[:300],
        }
    )
    s, r, _ = call("GET", f"/api/v1/workshop/jobs/{jobid}", token=wa)
    print("job after cancel:", r.get("status") if isinstance(r, dict) else r)
    rows.append(
        {
            "case": "job-after-cancel",
            "status": r.get("status") if isinstance(r, dict) else s,
        }
    )

# staff transfer: e2e.tech (currently DISABLED from FULLFLOW cleanup) reactivate -> transfer to E2E workshop -> back -> disable
E2ETECH = "01a26b9f-de94-7036-a334-e6e1bc9b4cc6"
E2EWS = "01a26b99-dc00-7845-85c8-0cbd35eea231"
WA_ID = "01a23108-b945-7ed8-a7c1-af8c38a8011d"
s, r, _ = call(
    "POST",
    f"/api/v1/platform/users/{E2ETECH}/reactivate",
    token=plat,
    body={"reason": "AUDIT transfer test"},
)
print("reactivate e2etech", s, brief(r, 200))
s, r, _ = call(
    "POST",
    f"/api/v1/platform/users/{E2ETECH}/transfer",
    token=plat,
    body={"workshopId": E2EWS, "reason": "AUDIT transfer to E2E"},
)
print("transfer to E2E-WS", s, brief(r, 300))
rows.append(
    {
        "case": "staff-transfer-to-e2e",
        "status": s,
        "resp": redact(r) if not isinstance(r, str) else r[:300],
    }
)
s, r, _ = call("GET", f"/api/v1/platform/workshops/{E2EWS}/hierarchy", token=plat)
techs = (
    [t.get("email") for t in (r.get("technicians") or [])]
    if isinstance(r, dict)
    else []
)
print("E2E-WS technicians after transfer:", techs)
s, r, _ = call(
    "POST",
    f"/api/v1/platform/users/{E2ETECH}/transfer",
    token=plat,
    body={"workshopId": WA_ID, "reason": "AUDIT transfer back"},
)
print("transfer back to A", s, brief(r, 300))
rows.append(
    {
        "case": "staff-transfer-back",
        "status": s,
        "resp": redact(r) if not isinstance(r, str) else r[:300],
    }
)
s, r, _ = call(
    "POST",
    f"/api/v1/workshop/technicians/{E2ETECH}/disable",
    token=wa,
    body={"reason": "AUDIT cleanup"},
)
print("cleanup disable e2etech", s)

# template clone (workshop clone of platform TPL-30)
TPL30 = "01a2310d-dd9a-7b7f-93f9-c9017919b0b8"
s, r, _ = call("POST", f"/api/v1/workshop/templates/{TPL30}/clone", token=wa, body={})
print("clone TPL30", s, brief(r, 400))
rows.append(
    {
        "case": "template-clone",
        "status": s,
        "resp": redact(r) if not isinstance(r, str) else r[:400],
    }
)
clone_id = r.get("id") if isinstance(r, dict) else None
if clone_id:
    s2, r2, _ = call(
        "POST", f"/api/v1/workshop/templates/{clone_id}/retire", token=wa, body={}
    )
    print("retire clone cleanup", s2)

# real bulk approve fr ITEM (small, dry-run earlier said 4)
s, r, _ = call(
    "POST",
    "/api/v1/platform/i18n/content/review/bulk-approve",
    token=plat,
    body={"lang": "fr", "entityTypes": ["ITEM"], "dryRun": False},
)
print("bulk approve fr ITEM real:", s, brief(r, 300))
rows.append({"case": "bulk-approve-fr-ITEM-real", "status": s, "resp": r})
s, summ, _ = call(
    "GET",
    "/api/v1/platform/i18n/content/review/summary?lang=fr&entityType=ITEM",
    token=plat,
)
print("fr ITEM summary after:", brief(summ, 300))

save("Q3/branches.json", rows)
print("done rows", len(rows))
