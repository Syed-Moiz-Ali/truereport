"""Validate bundles + schema entry check."""

import json

for f in ["en", "es", "fr"]:
    p = f"server/src/main/resources/i18n/workshop_admin/{f}.json"
    d = json.load(open(p, encoding="utf-8"))
    print(
        f,
        "valid, keys:",
        len(d),
        "| vin:",
        d["jobsDuplicateVinWarning"][:40],
        flush=True,
    )
