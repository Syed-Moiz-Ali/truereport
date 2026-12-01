"""768 tablet signed-in sweep."""

from playwright.sync_api import sync_playwright
import time, json, os

EV = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/technician"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
ROUTES = [
    "/jobs",
    f"/jobs/{fix['jobId']}",
    f"/jobs/{fix['jobId']}/items/ENG-OIL-01",
    f"/jobs/{fix['jobId']}/summary",
    f"/jobs/{fix['jobId']}/signature",
    f"/jobs/{fix['jobId']}/completed",
    "/profile",
    "/sync",
    f"/jobs/{fix['offline2'] if 'offline2' in fix else fix['jobId']}",
]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 768, "height": 1024},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: errs.append(m.text[:150]) if m.type == "error" else None,
        )
        pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
        pg.on(
            "response",
            lambda r: (
                fails.append(str(r.status))
                if (r.status >= 400 and "127.0.0.1:8090" in r.url)
                else None
            ),
        )
        try:
            pg.goto(
                "http://127.0.0.1:8145" + route,
                wait_until="domcontentloaded",
                timeout=90000,
            )
            time.sleep(10)
            poke(pg)
            time.sleep(8)
            poke(pg)
            tag = (
                "tablet_" + route.replace("/", "_").replace(":", "") or "root"
            ).strip("_")
            pg.screenshot(path=f"{SS}/{tag}__768.png")
            print("IN768", route, "errs:", len(errs), "fails:", fails[:3], flush=True)
        except Exception as e:
            print("IN768", route, "BLOCKED", str(e)[:100], flush=True)
        pg.close()
    ctx.close()
    b.close()
print("done 768")
