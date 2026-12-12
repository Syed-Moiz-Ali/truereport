"""Phase E: UI reject on jobB with reason."""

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
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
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
    pg.mouse.click(399, 285)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobB_reject_dialog__1440.png")
    print("dialog taken", flush=True)
    # find textbox in dialog and type reason
    boxes = pg.get_by_role("textbox").all()
    print("dialog boxes:", len(boxes), flush=True)
    pg.keyboard.press("Tab")
    time.sleep(1)
    pg.keyboard.type("QA reject E: brake photo blurry", delay=10)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobB_reject_filled__1440.png")
    pg.keyboard.press("Enter")
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/jobB_rejected__1440.png")
    print(
        "after:",
        pg.evaluate("document.body.innerText.slice(0,250)").replace("\n", " | "),
        flush=True,
    )
    print("errs:", errs[:6], flush=True)
    b.close()
print("done uireject", flush=True)
