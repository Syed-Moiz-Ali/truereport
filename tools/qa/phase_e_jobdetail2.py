"""Phase E: workshop detail for jobB (row2) + jobA published via reference search."""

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
    # tap 2nd row (QA Reject pending review)
    pg.mouse.click(700, 397)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/jobB_pending_detail__1440.png")
    print(
        "B:",
        pg.evaluate("document.body.innerText.slice(0,300)").replace("\n", " | "),
        flush=True,
    )
    pg.mouse.wheel(0, 900)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobB_pending_scroll__1440.png")
    # back to queue, filter Pending review pill
    pg.mouse.click(140, 30)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.mouse.click(700, 857)
    time.sleep(5)
    poke(pg)
    time.sleep(3)
    # tap Pending Review filter pill (approx x=798,y=249)
    pg.mouse.click(798, 249)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobs_pending_filter__1440.png")
    print("errs:", errs[:8], flush=True)
    b.close()
print("done detail2", flush=True)
