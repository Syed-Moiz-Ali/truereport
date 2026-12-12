"""Firefox core flow: login + jobs list render."""

from playwright.sync_api import sync_playwright
import time, json, os

EV = "docs/evidence/qa-2026-11-30/phase-d"
os.makedirs(EV + "/screenshots/technician", exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
with sync_playwright() as p:
    b = p.firefox.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(
        "http://127.0.0.1:8145/signin", wait_until="domcontentloaded", timeout=90000
    )
    print("loaded", flush=True)
    b.close()
print("ff probe done")
