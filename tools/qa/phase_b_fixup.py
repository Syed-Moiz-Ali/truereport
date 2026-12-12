"""Fix-up: re-check stayed routes with fresh context + 90s budget + timeline."""

from playwright.sync_api import sync_playwright
import csv, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
STAYED = [
    "/",
    "/dashboard",
    "/workshops",
    "/workshops/new",
    "/workshops/register",
    "/checklist/items/new",
    "/checklist/items/01a22b6b-40b8-7580-ada9-0699cd1b289f/edit",
    "/checklist/option-sets",
    "/checklist/health",
    "/configuration",
    "/configuration/statuses",
    "/configuration/dropdowns",
    "/configuration/transitions",
    "/reports/document-types",
    "/profile",
    "/settings",
    "/master-library",
    "/master-library/categories",
    "/master-library/option-sets",
    "/master-library/01a22b6b-40b8-7580-ada9-0699cd1b289f/edit",
    "/document-types",
    "/languages",
    "/data-catalogues",
]
rows = list(csv.DictReader(open(EV + "/routes.csv", encoding="utf-8")))
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for route in STAYED:
        ctx = b.new_context(viewport={"width": 1440, "height": 900})
        pg = ctx.new_page()
        errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)[:150]))
        t0 = time.time()
        fin = ""
        hit = None
        pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
        while time.time() - t0 < 90:
            time.sleep(2)
            try:
                fin = pg.url.replace(BASE, "")
            except Exception:
                break
            if fin == "/signin":
                hit = round(time.time() - t0, 1)
                break
        total = round(time.time() - t0, 1)
        tag = (route.replace("/", "_").replace(":", "") or "root").strip("_") or "root"
        shot = f"{EV}/screenshots/platform-admin/{tag}_out__1440.png"
        try:
            pg.screenshot(path=shot)
        except Exception:
            pass
        print(
            f"RE {route} -> {fin} redirect_at={hit}s (budget90) total={total}s",
            flush=True,
        )
        for r in rows:
            if r["route"] == route and r["state"] == "signed-out-1440":
                r["final_url"] = fin
                r["redirect_ok"] = fin == "/signin"
                r["verdict"] = "PASS" if fin == "/signin" else "NO-REDIRECT"
                r["notes"] = f"recheck: signin_at={hit}s"
                r["screenshot"] = shot
        ctx.close()
    b.close()
with open(EV + "/routes.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(
        f,
        fieldnames=[
            "route",
            "state",
            "final_url",
            "expected",
            "redirect_ok",
            "console_errors",
            "failed_requests",
            "screenshot",
            "verdict",
            "notes",
        ],
    )
    w.writeheader()
    w.writerows(rows)
print("csv updated")
