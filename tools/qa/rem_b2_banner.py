"""Batch 2: duplicate-VIN banner screenshot (rebuilt workshop app)."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/remediation/batch2"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state="docs/evidence/qa-2026-11-30/phase-e/workshop_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(12)
    poke(pg)
    time.sleep(8)
    print("url:", pg.url.replace("http://127.0.0.1:8146", ""), flush=True)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    try:
        pg.locator('[aria-label="Search"]').first.click(force=True)
        time.sleep(1)
        pg.keyboard.type("QA VIN3", delay=15)
        time.sleep(2)
        pg.keyboard.press("Enter")
        time.sleep(6)
        poke(pg)
        time.sleep(3)
    except Exception as e:
        print("search fail", str(e)[:100], flush=True)
    pg.screenshot(path=EV + "/jobs_vin_search__1440.png")
    pg.mouse.click(700, 340)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=EV + "/job_vin_banner__1440.png")
    print("taken", flush=True)
    b.close()
print("done", flush=True)
