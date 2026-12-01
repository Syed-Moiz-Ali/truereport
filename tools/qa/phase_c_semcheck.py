"""VIN read-back with verified semantics state."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/phase-c"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def nlabels(pg):
    try:
        return pg.evaluate("document.querySelectorAll('[aria-label]').length")
    except Exception:
        return -1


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
    print("labels before:", nlabels(pg), flush=True)
    if nlabels(pg) == 0:
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(2)
        except Exception:
            pass
    print("labels after:", nlabels(pg), flush=True)
    lb = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,6)"
    )
    print(lb, flush=True)
    b.close()
print("done")
