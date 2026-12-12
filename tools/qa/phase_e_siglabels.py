"""Probe signature page aria-labels."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
job = json.load(open("docs/evidence/qa-2026-11-30/phase-e/spoof_job.json"))["id"]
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
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(12)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(3)
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,10)"
        ),
        flush=True,
    )
    b.close()
print("done", flush=True)
