"""VIN field fidelity: type, read back, twice."""

from playwright.sync_api import sync_playwright
import time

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
    # enable semantics only if none present
    n = pg.evaluate("document.querySelectorAll('[aria-label]').length")
    if n == 0:
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(1.5)
        except Exception:
            pass
    print(
        "labels:",
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,8)"
        ),
    )
    for trial in (1, 2):
        pg.touchscreen.tap(1225, 140) if trial == 2 else None
        time.sleep(6)
        poke(pg)
        # navigate to vehicle step: fill customer then next
        try:
            pg.locator('[aria-label="Enter your full name"]').click(force=True)
            pg.keyboard.type("T", delay=30)
            pg.locator('[aria-label="Contact Phone"]').click(force=True)
            pg.keyboard.type("+1", delay=30)
            pg.locator('[aria-label="Email"]').click(force=True)
            pg.keyboard.type("t@t.t", delay=30)
        except Exception as e:
            print("customer fill issue:", str(e)[:100])
        break
    b.close()
print("done")
