"""Phase E: sign out + back-button."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/workshop_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.mouse.click(1401, 23)
    time.sleep(5)
    poke(pg)
    time.sleep(2)
    pg.mouse.click(1300, 222)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    print("after signout:", pg.url.replace("http://127.0.0.1:8146", ""), flush=True)
    pg.screenshot(path=f"{SS}/signed_out__1440.png")
    pg.go_back(timeout=30000)
    time.sleep(8)
    poke(pg)
    time.sleep(3)
    print("after back:", pg.url.replace("http://127.0.0.1:8146", ""), flush=True)
    pg.screenshot(path=f"{SS}/back_after_signout__1440.png")
    b.close()
print("done", flush=True)
