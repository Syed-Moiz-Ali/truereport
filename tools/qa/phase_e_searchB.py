"""Phase E: jobA via semantic search; signature save via semantics."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
EVD = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/workshop-admin"
TSS = EV + "/screenshots/technician"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/workshop_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    try:
        pg.locator('[aria-label="Search"]').first.click(force=True)
        time.sleep(1)
        pg.keyboard.type("JOB-752364E6", delay=15)
        time.sleep(2)
        pg.keyboard.press("Enter")
        time.sleep(6)
        poke(pg)
        time.sleep(3)
    except Exception as e:
        print("search fail", str(e)[:100], flush=True)
    pg.screenshot(path=f"{SS}/jobs_searchB__1440.png")
    print("searchB taken", flush=True)
    lbls = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,30)"
    )
    print(lbls, flush=True)
    b.close()
print("done", flush=True)
