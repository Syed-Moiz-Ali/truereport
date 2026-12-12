"""Service worker + offline reload behavior probe."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8145/jobs/" + fix["jobId"],
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(12)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(5)
    print(
        "SW controller:",
        pg.evaluate(
            "navigator.serviceWorker ? (navigator.serviceWorker.controller ? 'controlled' : 'no-controller') : 'no-sw'"
        ),
        flush=True,
    )
    print(
        "SW regs:",
        pg.evaluate(
            "navigator.serviceWorker ? navigator.serviceWorker.getRegistrations().then(rs=>rs.length) : -1"
        ),
        flush=True,
    )
    b.close()
print("done")
