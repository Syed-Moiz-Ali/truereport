"""QB-6 + remaining routes render-gated reshoot (1440)."""

from playwright.sync_api import sync_playwright
import os, time

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
ITEM = "01a22b6b-40b8-7580-ada9-0699cd1b289f"
WSA = "01a22b6b-422e-7cbc-b81b-6bf2c7b0c32a"
ROUTES = [
    "/",
    "/workshops/add-staff",
    "/workshops/register",
    "/workshops/does-not-exist",
    "/workshops/123/details",
    "/checklist",
    "/configuration",
    "/configuration/statuses",
    "/configuration/enums",
    "/configuration/dropdowns",
    "/reports",
    "/settings",
    "/master-library",
    "/master-library/categories",
    "/master-library/option-sets",
    "/master-library/new",
    f"/master-library/{ITEM}/edit",
    "/config-health",
    "/document-types",
    "/languages",
    "/data-catalogues",
    "/equipment",
    "/no-such-route-xyz",
    "/checklist/items",
]


def slug(route):
    return (route.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/storage_state.json",
    )
    for route in ROUTES:
        pg = ctx.new_page()
        tag = f"{slug(route)}_in"
        shot = f"{SS}/{tag}__1440.png"
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            t0 = time.time()
            size = 0
            while time.time() - t0 < 75:
                poke(pg)
                time.sleep(4)
                try:
                    pg.screenshot(path=shot)
                    size = os.path.getsize(shot)
                except Exception:
                    size = 0
                if size > 20000:
                    break
            print(
                f"SHOT1440 {route} size={size} t={round(time.time() - t0, 1)}s",
                flush=True,
            )
        except Exception as e:
            print(f"SHOT1440 {route} FAIL {str(e)[:120]}", flush=True)
        pg.close()
    ctx.close()
    b.close()
print("done qb6+rest")
