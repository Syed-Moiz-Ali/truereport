"""Login on 8156, save storage state."""

from playwright.sync_api import sync_playwright
import time, json

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
EV = "docs/evidence/qa-2026-11-30/phase-c"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8156/signin", wait_until="domcontentloaded", timeout=90000
    )
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
    poke(pg)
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
        poke(pg)
        time.sleep(2)
        try:
            if pg.url.replace("http://127.0.0.1:8156", "") == "/workshop":
                break
        except Exception:
            break
    print("login:", pg.url.replace("http://127.0.0.1:8156", ""), flush=True)
    ctx.storage_state(path=EV + "/ws_storage_8156.json")
    ctx.close()
    b.close()
print("state saved")
