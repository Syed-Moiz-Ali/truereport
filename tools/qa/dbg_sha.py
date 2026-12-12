"""Check whether this run's video shas already exist globally."""

import hashlib, glob, json, os, urllib.request

files = sorted(
    glob.glob(os.path.join("C:/Users/sanja/AppData/Local/Temp", "gate_vid_*.mp4"))
)
mine = {hashlib.sha256(open(f, "rb").read()).hexdigest(): f for f in files}
print("local videos:", len(mine))


# ask the API: try init on a scratch item? No - query DB via... use evidence list per item
def login(e, pw):
    r = urllib.request.Request(
        "http://127.0.0.1:8090/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
t = login(fix["techA1"]["email"], "QaTest#2026!")
# fresh probe job flow not needed: check one failed sha directly via a re-init
# on the SAME job/item (expect 409 either way) vs a DIFFERENT fresh job.
# Simplest: create throwaway job and try one video init with a known-old sha.
body = {
    "templateVersionId": fix["templateVersionId"],
    "customerName": "B5 Probe",
    "customerPhone": "+971500000095",
    "customerEmail": "qa.probe@truereport.test",
    "vehicleVin": "1HGBH41JXB5PRB17X"[:17],
    "vehicleMake": "Toyota",
    "vehicleModel": "Yaris",
    "vehicleYear": 2022,
    "vehiclePlate": "B5-PRB",
    "odometerValue": 10,
    "odometerUnit": "KM",
    "transmission": "AUTOMATIC",
    "fuelType": "PETROL",
    "preferredLanguage": "en",
    "scheduledAt": None,
    "assignedTechnicianId": fix["techA1"]["id"],
    "consentGranted": True,
}
import urllib.error

ta = login(fix["adminA"]["email"], "QaTest#2026!")
r = urllib.request.Request(
    "http://127.0.0.1:8090/api/v1/workshop/jobs",
    data=json.dumps(body).encode(),
    headers={"Content-Type": "application/json", "Authorization": "Bearer " + ta},
    method="POST",
)
try:
    pj = json.load(urllib.request.urlopen(r, timeout=20))
    print("probe job:", pj["id"])
except urllib.error.HTTPError as e:
    print("create failed:", e.code, e.read()[:200])
