"""Phase E: workshop signout + back-button flow."""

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
    # profile/avatar top-right then sign out (last tab icon = settings/profile?)
    pg.mouse.click(1401, 23)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/signout_menu__1440.png")
    print(
        "menu:",
        pg.evaluate("document.body.innerText.slice(0,200)").replace("\n", " | "),
        flush=True,
    )
    b.close()
print("done", flush=True)
