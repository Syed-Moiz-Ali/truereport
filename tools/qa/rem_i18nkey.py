"""Insert jobsDuplicateVinWarning into workshop_admin bundles (utf-8 safe)."""

import json, collections

jobs = [
    (
        "server/src/main/resources/i18n/workshop_admin/en.json",
        "This VIN is already on another job in this workshop. Repeats are allowed - please verify it is the same vehicle.",
    ),
    (
        "server/src/main/resources/i18n/workshop_admin/es.json",
        "Este VIN ya está en otro trabajo de este taller. Se permiten repeticiones; verifique que sea el mismo vehículo.",
    ),
    (
        "server/src/main/resources/i18n/workshop_admin/fr.json",
        "Ce VIN figure déjà sur un autre dossier de cet atelier. Les répétitions sont autorisées - veuillez vérifier qu'il s'agit du même véhicule.",
    ),
]
for path, text in jobs:
    raw = open(path, encoding="utf-8").read()
    anchor = '"jobsEmpty"'
    idx = raw.find(anchor)
    assert idx > 0, path
    line_start = raw.rfind("\n", 0, idx) + 1
    indent = raw[line_start:idx]
    insert = (
        indent
        + '"jobsDuplicateVinWarning": '
        + json.dumps(text, ensure_ascii=False)
        + ",\n"
    )
    raw = raw[:line_start] + insert + raw[line_start:]
    open(path, "w", encoding="utf-8", newline="").write(raw)
    d = json.load(open(path, encoding="utf-8"))
    print(path.split("/")[-1], "ok:", d["jobsDuplicateVinWarning"][:50])
