"""Tech app signin probe (release 8145)."""

from playwright.sync_api import sync_playwright
import time, json

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    pg = b.new_page(viewport={"width": 390, "height": 844})
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(
        "http://127.0.0.1:8145/signin", wait_until="domcontentloaded", timeout=90000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        print("no placeholder")
    time.sleep(3)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(2)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception as e:
        print("click fail", str(e)[:100])
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,12)"
        ),
        flush=True,
    )
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-d/screenshots/technician/signin_out__390.png"
    )
    print("errs:", errs[:5])
    b.close()
print("done")
