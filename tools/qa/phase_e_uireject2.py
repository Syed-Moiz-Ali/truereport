"""Phase E: UI reject retry with verified coords + stepwise shots."""

from playwright.sync_api import sync_playwright
import time, json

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
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.mouse.click(700, 397)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.mouse.click(403, 362)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobB_reject_dialog2__1440.png")
    print("dialog2 taken", flush=True)
    boxes = pg.get_by_role("textbox").all()
    print("boxes:", len(boxes), flush=True)
    b.close()
print("done", flush=True)
