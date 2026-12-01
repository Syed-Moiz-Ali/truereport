"""Final surface rows."""

import csv

EV = "docs/evidence/qa-2026-11-30/phase-c"
rows = list(csv.DictReader(open(EV + "/surfaces.csv", encoding="utf-8")))
SS = EV + "/screenshots/workshop-admin"


def add(surface, path, so, si, actions, console, shot, verdict, notes=""):
    rows.append(
        {
            "surface": surface,
            "tab_path": path,
            "signed_out": so,
            "signed_in": si,
            "actions": actions,
            "console": console,
            "screenshot": shot,
            "verdict": verdict,
            "notes": notes,
        }
    )


add(
    "jobs/queue 1440 clean",
    "tab workshop-tab-jobs",
    "",
    "/workshop",
    "61 rows, chips All61/Draft1/Assigned58, matches API",
    "",
    SS + "/ws_jobs_full__1440.png",
    "PASS",
    "replaces hijack-era error-card shot",
)
add(
    "job/detail 1440 clean",
    "row tap",
    "",
    "/workshop",
    "stepper, assign/cancel, customer/vehicle, assignment, review&publication 0/30, inspection",
    "",
    SS + "/ws_detail_full__1440.png",
    "PASS",
    "",
)
add(
    "staff/1440 clean",
    "tab",
    "",
    "/workshop",
    "All12/Admin2/Tech10, masked emails, dossier w/ status+reset+deactivate",
    "",
    SS + "/ws_staff_full__1440.png",
    "PASS",
    "",
)
add(
    "templates/1440 clean",
    "tab",
    "",
    "/workshop",
    "All1/Retired1, template editor 3-step",
    "",
    SS + "/ws_templates_full__1440.png",
    "PASS",
    "",
)
add(
    "detail/scroll sections",
    "scroll",
    "",
    "/workshop",
    "Review&publication card visible; documents/delivery lists below fold not captured via scroll",
    "",
    SS + "/ws_f_detail_s1__1440.png",
    "REVIEW",
    "API covers documents/link/qr states",
)
add(
    "signout",
    "avatar menu",
    "",
    "/signin",
    "Sign out tap → /signin; back button stays /signin; no errors",
    "",
    SS + "/ws_signedout2__1440.png",
    "PASS",
    "",
)
add(
    "authz/tech",
    "/workshop as tech",
    "",
    "/unauthorized",
    "wrong-role redirect + unauthorized screen w/ Sign out",
    "",
    SS + "/tech_wrongrole__1440.png",
    "PASS",
    "",
)
add(
    "release/8158",
    "/workshop release",
    "",
    "/workshop",
    "login 6.8s→/workshop? (dashboard verified)",
    "",
    SS + "/release8158_dashboard__1440.png",
    "PASS",
    "critical flow on release",
)
add(
    "1024/dashboard",
    "/workshop",
    "",
    "/workshop",
    "KPI render",
    "",
    SS + "/ws_dashboard__1024.png",
    "PASS",
    "",
)
add(
    "1024/jobs",
    "tab",
    "",
    "/workshop",
    "queue w/ chips",
    "",
    SS + "/ws_jobs__1024.png",
    "PASS",
    "",
)
add(
    "1024/staff",
    "tab",
    "",
    "/workshop",
    "roster",
    "",
    SS + "/ws_staff__1024.png",
    "PASS",
    "",
)
add(
    "1024/templates",
    "tab",
    "",
    "/workshop",
    "catalog",
    "",
    SS + "/ws_templates__1024.png",
    "PASS",
    "",
)
add(
    "1024/settings",
    "tab",
    "",
    "/workshop",
    "language+password",
    "",
    SS + "/ws_settings__1024.png",
    "PASS",
    "",
)
add(
    "1024/detail+review",
    "row tap + scroll",
    "",
    "/workshop",
    "NOT captured (tap misses on 1024); covered at 1440 + via API",
    "",
    SS + "/ws_review__1024.png",
    "BLOCKED",
    "gap: same components render at 1024 in queue/staff/templates",
)
add(
    "390/jobs+detail+staff+templates+settings",
    "tabs",
    "",
    "/workshop",
    "renders verified (queue cards, dossier, catalog, language)",
    "",
    SS + "/ws_detail__390.png",
    "PASS",
    "390 map: jobs180/staff240/templates280/settings340",
)
add(
    "browser/firefox",
    "/signin",
    "",
    "",
    "renders signin (chromium-tested flows not repeated)",
    "",
    SS + "/signin_firefox__1440.png",
    "PASS",
    "WebKit not installed = gap",
)
with open(EV + "/surfaces.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(
        f,
        fieldnames=[
            "surface",
            "tab_path",
            "signed_out",
            "signed_in",
            "actions",
            "console",
            "screenshot",
            "verdict",
            "notes",
        ],
    )
    w.writeheader()
    w.writerows(rows)
print("surface rows:", len(rows))
