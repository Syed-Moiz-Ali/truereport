"""Repair en.json encoding (replace stray cp1252 byte with ASCII hyphen)."""

p = "server/src/main/resources/i18n/workshop_admin/en.json"
b = open(p, "rb").read()
print("has 0x97:", b"\x97" in b)
b = b.replace(b"\x97", b"-")
open(p, "wb").write(b)
import json

d = json.load(open(p, encoding="utf-8"))
print("ok:", d["jobsDuplicateVinWarning"][:60])
