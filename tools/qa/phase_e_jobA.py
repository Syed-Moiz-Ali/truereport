"""Phase E: jobA published detail UI via reference search."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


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
    pg.mouse.click(285, 158)
    time.sleep(2)
    pg.keyboard.type("JOB-752364E6", delay=15)
    time.sleep(5)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobs_searchA__1440.png")
    pg.mouse.click(700, 340)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/jobA_published_detail__1440.png")
    print("A detail taken", flush=True)
    pg.mouse.wheel(0, 900)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobA_published_scroll__1440.png")
    pg.mouse.wheel(0, 900)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobA_published_scroll2__1440.png")
    print("done", flush=True)
    b.close()
