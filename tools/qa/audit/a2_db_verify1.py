import sys, os, re, json

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from audit_lib import *
import pymysql

rb = open(os.path.join(ROOT, "run-backend.ps1"), encoding="utf-8").read()
u = re.search(r"DB_USER='([^']+)'", rb).group(1)
p = re.search(r"DB_PASSWORD='([^']+)'", rb).group(1)
conn = pymysql.connect(
    host="127.0.0.1",
    user=u,
    password=p,
    database="truereport",
    cursorclass=pymysql.cursors.DictCursor,
    autocommit=True,
)
cur = conn.cursor()
S = json.load(open(os.path.join(EV, "audit2/B-state-part1.json"), encoding="utf-8"))


def q(sql, params=None):
    cur.execute(sql, params or ())
    return cur.fetchall()


checks = {
    "workshop row": q(
        "SELECT name,status FROM workshops WHERE contact_email='a2-workshop@truereport.test'"
    ),
    "admin membership": q(
        "SELECT COUNT(*) n FROM workshop_memberships WHERE user_id=UNHEX(REPLACE(%s,'-',''))",
        (S["admin"]["userId"],),
    ),
    "tech user count (idempotency=1)": q(
        "SELECT COUNT(*) n FROM users WHERE email_normalized='a2.tech@truereport.test'"
    ),
    "tech membership workshop": q(
        "SELECT workshop_id FROM workshop_memberships WHERE user_id=UNHEX(REPLACE(%s,'-',''))",
        (S["tech"],),
    ),
    "category row": q(
        "SELECT name,sort_order,status FROM platform_categories WHERE code='A2-CAT'"
    ),
    "item row": q(
        "SELECT status,current_published_version_id FROM platform_items WHERE stable_code='A2-ITEM-01'"
    ),
    "item version status": q(
        "SELECT status FROM platform_item_versions WHERE id=%s",
        (S["itemVer"],),
    ),
    "issue fields count": q(
        "SELECT COUNT(*) n FROM platform_issue_fields WHERE item_version_id=%s",
        (S["itemVer"],),
    ),
    "bands count": q(
        "SELECT COUNT(*) n FROM platform_measurement_bands WHERE item_version_id=%s",
        (S["itemVer"],),
    ),
    "evidence rules count": q(
        "SELECT COUNT(*) n FROM platform_evidence_rules WHERE item_version_id=%s",
        (S["itemVer"],),
    ),
    "reviewed translations for itemVer": q(
        "SELECT lang,field_name,status FROM content_translation WHERE entity_id=%s ORDER BY lang,field_name",
        (S["itemVer"],),
    ),
    "A2-VAL status": q("SELECT status FROM platform_option_values WHERE code='A2-VAL'"),
    "A2-SET rows (expect 0)": q(
        "SELECT COUNT(*) n FROM platform_option_sets WHERE code='A2-SET'"
    ),
}
for k, v in checks.items():
    print(k, "=>", v)
save("audit2/B-db-verify-part1.json", checks)
print("done")
