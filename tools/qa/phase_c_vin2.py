"""VIN fidelity single-field test with read-back."""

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
    n = pg.evaluate("document.querySelectorAll('[aria-label]').length")
    if n == 0:
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(1.5)
        except Exception:
            pass
    # fill customer quickly then next
    for lb, tx in [
        ("Enter your full name", "Q"),
        ("Contact Phone", "+1"),
        ("Email", "t@t.t"),
    ]:
        try:
            pg.locator(f'[aria-label="{lb}"]').click(force=True)
            time.sleep(1)
            pg.keyboard.type(tx, delay=40)
        except Exception as e:
            print("fill issue", lb, str(e)[:80])
    pg.touchscreen.tap(1090, 845)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    n2 = pg.evaluate("document.querySelectorAll('[aria-label]').length")
    if n2 == 0:
        try:
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(1.5)
        except Exception:
            pass
    try:
        pg.locator('[aria-label="VIN"]').click(force=True)
        time.sleep(2)
        pg.keyboard.type("1HGBH41JXMN109186", delay=60)
        time.sleep(2)
        v = pg.evaluate("document.querySelector('[aria-label=\"VIN\"]').value")
        print("VIN readback:", repr(v), "expected: 1HGBH41JXMN109186", flush=True)
        print("MATCH" if v == "1HGBH41JXMN109186" else "MISMATCH", flush=True)
    except Exception as e:
        print("vin fail:", str(e)[:150], flush=True)
    b.close()
print("done")
