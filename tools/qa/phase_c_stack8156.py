"""Smoke new stack 8156->8090: login + dashboard render."""

from playwright.sync_api import sync_playwright
import time, os, json

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.goto(
        "http://127.0.0.1:8156/signin", wait_until="domcontentloaded", timeout=90000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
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
    pg.keyboard.type(fix["adminA"]["email"], delay=5)
    pg.locator('[aria-label="Enter your password"]').click(force=True)
    pg.keyboard.type("QaTest#2026!", delay=5)
    pg.keyboard.press("Enter")
    t0 = time.time()
    while time.time() - t0 < 90:
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(2)
        try:
            if pg.url.replace("http://127.0.0.1:8156", "") == "/workshop":
                break
        except Exception:
            break
    print("8156 login lands:", pg.url.replace("http://127.0.0.1:8156", ""), flush=True)
    time.sleep(8)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    pg.screenshot(
        path="docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/stack8156_dashboard__1440.png"
    )
    print(
        "shot:",
        os.path.getsize(
            "docs/evidence/qa-2026-11-30/phase-c/screenshots/workshop-admin/stack8156_dashboard__1440.png"
        ),
        "errs:",
        errs[:5],
        flush=True,
    )
    b.close()
print("done")
