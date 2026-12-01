"""VIN read-back, toggle-aware semantics."""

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
    for i in range(3):
        if nlabels(pg) > 1:
            break
        try:
            pg.evaluate(
                "document.querySelector('flt-semantics-placeholder') && document.querySelector('flt-semantics-placeholder').click()"
            )
        except Exception:
            pass
        time.sleep(3)
    print("labels:", nlabels(pg), flush=True)
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,6)"
        ),
        flush=True,
    )
    # fill customer step minimally then next
    try:
        pg.locator('[aria-label="Enter your full name"]').click(force=True)
        pg.keyboard.type("QW", delay=30)
        pg.locator('[aria-label="Contact Phone"]').click(force=True)
        pg.keyboard.type("+1", delay=30)
        pg.locator('[aria-label="Email"]').click(force=True)
        pg.keyboard.type("q@q.qq", delay=30)
        pg.touchscreen.tap(1090, 845)
        time.sleep(8)
        poke(pg)
        time.sleep(4)
        for i in range(3):
            if nlabels(pg) > 3:
                break
            try:
                pg.evaluate(
                    "document.querySelector('flt-semantics-placeholder') && document.querySelector('flt-semantics-placeholder').click()"
                )
            except Exception:
                pass
            time.sleep(3)
        print("step2 labels:", nlabels(pg), flush=True)
        pg.locator('[aria-label="VIN"]').click(force=True)
        time.sleep(2)
        pg.keyboard.type("1HGBH41JXMN109186", delay=60)
        time.sleep(2)
        v = pg.evaluate("document.querySelector('[aria-label=\"VIN\"]').value||''")
        print("VIN readback:", repr(v), flush=True)
        print(
            "MATCH" if v == "1HGBH41JXMN109186" else "MISMATCH-len-" + str(len(v)),
            flush=True,
        )
    except Exception as e:
        print("fail:", str(e)[:200], flush=True)
    b.close()
print("done")
