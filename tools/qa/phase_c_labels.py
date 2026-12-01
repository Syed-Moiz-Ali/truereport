"""Dump exact step-2 labels + VIN node lookup."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-c"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage_8156.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8156/workshop", wait_until="domcontentloaded", timeout=90000
    )
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            import os

            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    pg.touchscreen.tap(1225, 140)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    for i in range(3):
        if pg.evaluate("document.querySelectorAll('[aria-label]').length") > 1:
            break
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        except Exception:
            pass
        time.sleep(2)
    for lb, tx in [
        ("Enter your full name", "QW"),
        ("Contact Phone", "+1"),
        ("Email", "q@q.qq"),
    ]:
        try:
            pg.locator(f'[aria-label="{lb}"]').click(force=True)
            pg.keyboard.type(tx, delay=30)
        except Exception as e:
            print("fill issue", lb, str(e)[:100])
    pg.touchscreen.tap(1090, 845)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    for i in range(3):
        if pg.evaluate("document.querySelectorAll('[aria-label]').length") > 3:
            break
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        except Exception:
            pass
        time.sleep(2)
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.tagName+':'+e.getAttribute('aria-label'))"
        ),
        flush=True,
    )
    b.close()
print("done")
