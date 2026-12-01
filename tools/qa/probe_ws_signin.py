"""Probe workshop signin semantics + UI login labels."""

from playwright.sync_api import sync_playwright
import json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=90000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        print("no placeholder")
    pg.wait_for_timeout(3000)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    except Exception as e:
        print("click fail", str(e)[:100])
    pg.wait_for_timeout(2000)
    labels = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,40)"
    )
    print(json.dumps(labels, indent=1))
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/signin__1440.png"
    )
    b.close()
