"""1024 corrected (y=724) + VIN readback with verified semantics."""

from playwright.sync_api import sync_playwright
import time, os

EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def sem_on(pg):
    for i in range(3):
        try:
            n = pg.evaluate("document.querySelectorAll('[aria-label]').length")
            if n > 1:
                return True
            pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
            time.sleep(2)
        except Exception:
            pass
    return pg.evaluate("document.querySelectorAll('[aria-label]').length") > 1


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1024, "height": 768},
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
            if os.path.getsize("/tmp/wb.png") > 45000:
                break
        except Exception:
            pass
    print("booted", flush=True)

    def shot(name):
        time.sleep(10)
        poke(pg)
        time.sleep(3)
        pg.screenshot(path=f"{SS}/{name}__1024.png")
        print(name, os.path.getsize(f"{SS}/{name}__1024.png"), flush=True)

    shot("ws_dashboard")
    for name, x in [("ws_jobs", 706), ("ws_staff", 730), ("ws_templates", 802)]:
        pg.touchscreen.tap(x, 724)
        time.sleep(14)
        poke(pg)
        time.sleep(4)
        shot(name)
    # VIN read-back
    pg.touchscreen.tap(1225, 140)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    if sem_on(pg):
        for lb, tx in [
            ("Enter your full name", "QW"),
            ("Contact Phone", "+1"),
            ("Email", "q@q.qq"),
        ]:
            try:
                pg.locator(f'[aria-label="{lb}"]').click(force=True)
                pg.keyboard.type(tx, delay=30)
            except Exception as e:
                print("fill issue", lb, str(e)[:80])
        pg.touchscreen.tap(1090, 845)
        time.sleep(8)
        poke(pg)
        time.sleep(4)
        if sem_on(pg):
            try:
                pg.locator('[aria-label="VIN"]').click(force=True)
                time.sleep(2)
                pg.keyboard.type("1HGBH41JXMN109186", delay=60)
                time.sleep(2)
                v = pg.evaluate(
                    "document.querySelector('[aria-label=\"VIN\"]').value||''"
                )
                print("VIN readback:", repr(v), flush=True)
                print(
                    "MATCH"
                    if v == "1HGBH41JXMN109186"
                    else "MISMATCH len=" + str(len(v)),
                    flush=True,
                )
            except Exception as e:
                print("vin fail:", str(e)[:150], flush=True)
    b.close()
print("done")
