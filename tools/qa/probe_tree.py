"""Full semantics tree on booted /workshop."""

from playwright.sync_api import sync_playwright
import time, json, os

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state="docs/evidence/qa-2026-11-30/phase-c/ws_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    booted = False
    while time.time() - t0 < 90:
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wsboot.png")
            if os.path.getsize("/tmp/wsboot.png") > 60000:
                booted = True
                break
        except Exception:
            pass
    print("booted:", booted, f"t={round(time.time() - t0, 1)}s")
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(3)
    labels = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.tagName+':'+e.getAttribute('aria-label')+(e.getAttribute('role')||'')).slice(0,80)"
    )
    print(f"labels: {len(labels)}")
    print(json.dumps(labels, indent=1)[:3000])
    b.close()
