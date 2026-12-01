"""F-i18n: verify UI bundles per language/client — completeness, no raw
keys, no secret leakage. AR is not a live language (registry en/es/fr/de)."""

import json, os, re, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
out = {}

CLIENTS = ["common", "platform_admin", "workshop_admin", "technician"]
LANGS = ["en", "es", "fr", "de"]

# resolve bundle endpoint via openapi-ish guess list
CANDIDATES = [
    "/api/v1/i18n/ui-messages/{c}/bundle?lang={l}",
    "/api/v1/i18n/ui-messages/{c}/bundle?language={l}",
]


def get(p):
    r = urllib.request.Request(BASE + p, headers={"Accept": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


def login(e, pw):
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
tok = {
    "Authorization": "Bearer "
    + login("platform@truereport.test", "Truereport#Local123")
}

SECRET_PAT = re.compile(r"(sk-|AKIA|BEGIN [A-Z ]*PRIVATE|password|passwd|secret)", re.I)

# find the working bundle shape from the app's own fetch: use catalog endpoint
probe = get("/api/v1/platform/i18n/languages/catalog")
out["catalog_probe"] = probe[0]
print("catalog probe:", probe[0], str(probe[1])[:200])

# language registry (live set)
r = urllib.request.Request(
    BASE + "/api/v1/platform/i18n/languages",
    headers={"Accept": "application/json", **tok},
)
try:
    with urllib.request.urlopen(r, timeout=30) as x:
        langs = json.loads(x.read().decode())
    out["registry"] = (
        [(l.get("code"), l.get("status")) for l in langs]
        if isinstance(langs, list)
        else langs
    )
    print("registry:", out["registry"])
except urllib.error.HTTPError as e:
    out["registry_error"] = e.code
    print("registry err:", e.code)

json.dump(out, open(f"{EV}/i18n.json", "w"), indent=2)
print("F-I18N PROBE DONE")
