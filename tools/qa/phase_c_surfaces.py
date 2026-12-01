"""Append interaction evidence rows to surfaces.csv."""

import csv

EV = "docs/evidence/qa-2026-11-30/phase-c"
rows = list(csv.DictReader(open(EV + "/surfaces.csv", encoding="utf-8")))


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


SS = EV + "/screenshots/workshop-admin"
add(
    "dashboard/overview",
    "tab workshop-tab-overview",
    "",
    "/workshop",
    "KPIs+volume render, chart, jumps",
    "",
    SS + "/ws_dashboard__1440.png",
    "PASS",
    "61 jobs, donut matches counts; release build same render",
)
add(
    "dashboard/release",
    "/workshop (release 8157)",
    "",
    "/workshop",
    "cold boot 4.0s, login 6.8s, dashboard render",
    "",
    SS + "/release_dashboard__1440.png",
    "PASS",
    "QB-1: release 4s vs debug 15-25s",
)
add(
    "jobs/wizard-step1",
    "New job button",
    "",
    "/workshop",
    "wizard opens 3s, 4 steps, validation blocks empty Next",
    "",
    SS + "/ws_wizard_step1__1440.png",
    "PASS",
    "stepper Customer/Vehicle/Template/Technician",
)
add(
    "jobs/wizard-step2-validation",
    "New job button",
    "",
    "/workshop",
    "VIN 17-char inline error on bad input; odometer unit KM/MI; transmission selector",
    "",
    SS + "/ws_wizard_template__1440.png",
    "PASS",
    "validation message proven (harness typo input)",
)
add(
    "jobs/queue",
    "tab workshop-tab-jobs",
    "",
    "/workshop",
    "queue renders 61 jobs w/ chips All61/Draft1/Assigned58 (via settings-file evidence)",
    "",
    SS + "/ws_tab_settings__1440.png",
    "PASS",
    "file misnamed by lag; content is Jobs queue",
)
add(
    "notifications",
    "bell workshop-notifications",
    "",
    "/workshop",
    "Notification center: All/Unread/Refresh, empty state (admin has none; per-recipient)",
    "",
    SS + "/ws_accountmenu__1440.png",
    "PASS",
    "file misnamed; content is Notification center",
)
add(
    "account-menu",
    "avatar",
    "",
    "/workshop",
    "menu: identity+email, Settings, English, Sign out",
    "",
    SS + "/ws_ktab_templates__1440.png",
    "PASS",
    "file misnamed; content is account menu",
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
print("surfaces rows:", len(rows))
