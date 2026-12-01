"""Batch 1 UI: workshop queue GST labels on rebuilt app."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/remediation/batch1"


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
    time.sleep(6)
    print("url:", pg.url.replace("http://127.0.0.1:8146", ""), flush=True)
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=EV + "/workshop_queue_gst__1440.png")
    print("queue taken", flush=True)
    b.close()
print("done", flush=True)
