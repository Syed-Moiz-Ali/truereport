import sys, os, json, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *

wa = tok("workshopA")
plat = tok("platform")


def C(label, method, path, token, body=None):
    s, r, ms = call(method, path, token=token, body=body)
    print(f"{label}: {s} {brief(r, 320)}")
    return s, r


TPLV = "01a2310d-dd9a-7293-bb0d-aabbab89eb52"
TECH_A = "01a23108-ba57-7e3e-afb9-b60bb84094cb"
s, job, _ = call(
    "POST",
    "/api/v1/workshop/jobs",
    token=wa,
    body={
        "templateVersionId": TPLV,
        "customerName": "AUDIT-Job2",
        "customerPhone": "+971500000001",
        "vehicleVin": "1HGCM82633A004352",
        "vehicleMake": "Toyota",
        "vehicleModel": "Camry",
        "vehicleYear": 2022,
        "vehiclePlate": "AUDIT-002",
        "odometerValue": 2000,
        "odometerUnit": "KM",
        "transmission": "AUTOMATIC",
        "fuelType": "PETROL",
        "assignedTechnicianId": TECH_A,
        "consentGranted": True,
    },
    headers={"Idempotency-Key": str(uuid.uuid4())},
)
jobid = job.get("id") if isinstance(job, dict) else None
print("job2 create", s, jobid, job.get("reference") if isinstance(job, dict) else job)
ver = job.get("version") if isinstance(job, dict) else 0
if jobid:
    s, r = C(
        "reschedule correct shape",
        "POST",
        f"/api/v1/workshop/jobs/{jobid}/reschedule",
        wa,
        {
            "scheduledAt": "2026-12-20T09:00:00Z",
            "reason": "AUDIT reschedule",
            "version": ver,
            "durationMinutes": 60,
        },
    )
    s, r, _ = call("GET", f"/api/v1/workshop/jobs/{jobid}", token=wa)
    print(
        "after reschedule scheduledAt/version:",
        r.get("scheduledAt"),
        r.get("version"),
        r.get("status"),
    )
    s, r = C(
        "cancel job2 cleanup",
        "POST",
        f"/api/v1/workshop/jobs/{jobid}/cancel",
        wa,
        {"reason": "AUDIT cleanup cancel"},
    )
# transfer redo: reactivate via workshop endpoint, transfer A->B, B->A, disable
E2ETECH = "01a26b9f-de94-7036-a334-e6e1bc9b4cc6"
WB = "01a23108-b961-7286-afcf-12ee63aad69e"
WA_ID = "01a23108-b945-7ed8-a7c1-af8c38a8011d"
s, r = C(
    "workshop reactivate e2etech",
    "POST",
    f"/api/v1/workshop/technicians/{E2ETECH}/reactivate",
    wa,
    {"reason": "AUDIT transfer prep"},
)
s, r = C(
    "transfer A->B (platform)",
    "POST",
    f"/api/v1/platform/users/{E2ETECH}/transfer",
    plat,
    {"workshopId": WB, "reason": "AUDIT transfer A-B"},
)
s, r, _ = call("GET", f"/api/v1/platform/workshops/{WB}/hierarchy", token=plat)
print(
    "B technicians contains e2e.tech?",
    [
        t.get("email")
        for t in (r.get("technicians") or [])
        if "e2e" in (t.get("email") or "")
    ],
)
s, r = C(
    "transfer B->A (platform)",
    "POST",
    f"/api/v1/platform/users/{E2ETECH}/transfer",
    plat,
    {"workshopId": WA_ID, "reason": "AUDIT transfer back"},
)
s, r = C(
    "cleanup disable e2etech (workshopA)",
    "POST",
    f"/api/v1/workshop/technicians/{E2ETECH}/disable",
    wa,
    {"reason": "AUDIT cleanup"},
)
save("Q3/branches2.json", {"rescheduleJob": jobid})
