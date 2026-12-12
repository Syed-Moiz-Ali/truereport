"""QB-7 visual: platform dashboard after relabel (strings served by API)."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/remediation"
SS = EV + "/batch1"
import os

os.makedirs(SS, exist_ok=True)


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state="docs/evidence/qa-2026-11-30/phase-e/platform_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8147/dashboard", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(12)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=SS + "/platform_dashboard_qb7__1440.png")
    print("dash taken", flush=True)
    b.close()
print("done", flush=True)
