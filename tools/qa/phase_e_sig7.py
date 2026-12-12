"""Phase E: full signature capture - name (semantics) + draw + clear + redraw + submit."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
SS = EVE + "/screenshots/technician"
job = json.load(open(EVE + "/spoof_job.json"))["id"]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    pg.locator('[aria-label="Enter your full name"]').click(force=True)
    time.sleep(1)
    pg.keyboard.type("QA Spoof Signer", delay=15)
    time.sleep(2)
    pg.screenshot(path=SS + "/sig7_named__390.png")
    # draw
    pg.mouse.move(120, 470)
    pg.mouse.down()
    for x in range(120, 280, 10):
        pg.mouse.move(x, 475)
        time.sleep(0.02)
    pg.mouse.up()
    time.sleep(3)
    pg.screenshot(path=SS + "/sig7_drawn__390.png")
    # clear
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(2)
    lbls = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,14)"
    )
    print(lbls, flush=True)
    pg.screenshot(path=SS + "/sig7_predraw2__390.png")
    b.close()
print("done sig7", flush=True)
