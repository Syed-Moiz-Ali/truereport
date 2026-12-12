"""F-i18n full: fetch UI bundles per language/client with auth, check key
parity vs EN, raw-key/placeholder sanity, and secret-leakage scan."""

import json, os, re, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
os.makedirs(EV, exist_ok=True)
BASE = "http://127.0.0.1:8090"
out = {"clients": {}}
CLIENTS = ["platform_admin", "workshop_admin", "technician"]
LANGS = ["en", "es", "fr", "de"]

SECRET_PAT = re.compile(
    r"(sk-live|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY|\"password\"\s*:|truereport123)",
    re.I,
)


def login(e, pw):
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
TOK = login("platform@truereport.test", "Truereport#Local123")


def get(p, lang):
    url = f"{BASE}/api/v1/i18n/ui-messages/{p}/bundle?lang={lang}"
    r = urllib.request.Request(
        url, headers={"Accept": "application/json", "Authorization": "Bearer " + TOK}
    )
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200]


def flatten(o, prefix=""):
    items = {}
    if isinstance(o, dict):
        for k, v in o.items():
            if k in ("language", "client", "version") and prefix == "":
                continue
            items.update(flatten(v, f"{prefix}{k}." if prefix else f"{k}."))
    else:
        items[prefix.rstrip(".")] = o
    return items


for c in CLIENTS:
    cres = {}
    base_keys = None
    for lang in LANGS:
        s, b = get(c, lang)
        if s != 200 or not isinstance(b, dict):
            cres[lang] = {"status": s, "keys": 0, "note": str(b)[:120]}
            print(c, lang, "->", s, flush=True)
            continue
        flat = flatten(b)
        keys = set(flat.keys())
        if base_keys is None and lang == "en":
            base_keys = keys
        missing = sorted(base_keys - keys) if base_keys else []
        empty = sorted(k for k, v in flat.items() if not str(v).strip())
        leaked = sorted(
            k for k, v in flat.items() if isinstance(v, str) and SECRET_PAT.search(v)
        )[:5]
        rawish = sorted(
            k
            for k, v in flat.items()
            if isinstance(v, str) and ("{{" in v or "}}" in v)
        )[:5]
        cres[lang] = {
            "status": s,
            "keys": len(keys),
            "missing_vs_en": len(missing),
            "empty": len(empty),
            "leaked": leaked,
            "rawish": rawish,
        }
        print(
            c,
            lang,
            "-> 200 keys:",
            len(keys),
            "missing:",
            len(missing),
            "empty:",
            len(empty),
            flush=True,
        )
    out["clients"][c] = cres

json.dump(out, open(f"{EV}/i18n_bundles.json", "w"), indent=2)
print("F-I18N FULL DONE")
