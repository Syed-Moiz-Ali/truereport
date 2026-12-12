"""Tech unauthorized with poke loop."""

from playwright.sync_api import sync_playwright
import time, os, json

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, is_mobile=True, has_touch=True
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8156/signin", wait_until="domcontentloaded", timeout=90000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    for i in range(8):
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(2)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    pg.locator('[aria-label="name@workshop.com"]').click(force=True)
    pg.keyboard.type(fix["techA1"]["email"], delay=5)
    pg.locator('[aria-label="Enter your password"]').click(force=True)
    pg.keyboard.type("QaTest#2026!", delay=5)
    pg.keyboard.press("Enter")
    t0 = time.time()
    fin = ""
    while time.time() - t0 < 90:
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(2)
        try:
            fin = pg.url.replace("http://127.0.0.1:8156", "")
        except Exception:
            break
        if fin == "/unauthorized":
            break
    print("lands:", fin, flush=True)
    last = 0
    for i in range(10):
        time.sleep(5)
        try:
            pg.evaluate("document.title")
            pg.evaluate("document.hasFocus()")
        except Exception:
            pass
        pg.screenshot(
            path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/tech_wrongrole2__1440.png"
        )
        import os as _o

        s = _o.path.getsize(
            "docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/tech_wrongrole2__1440.png"
        )
        print(f"shot {i}: {s}", flush=True)
        if s > 30000:
            break
    b.close()
print("done")
