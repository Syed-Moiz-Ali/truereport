"""Phase E: signature draw via drag + name + save on spoof job; vehicle-photo chooser attempt."""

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
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=SS + "/sig2_before__390.png")
    # name field
    pg.touchscreen.tap(195, 245)
    time.sleep(2)
    pg.keyboard.type("QA Spoof Signer", delay=15)
    time.sleep(2)
    pg.screenshot(path=SS + "/sig2_named__390.png")
    # draw: mouse drag across pad (pad approx y 400-560)
    pg.mouse.move(120, 470)
    pg.mouse.down()
    for x in range(120, 280, 10):
        pg.mouse.move(x, 470 + ((x % 30) - 15))
        time.sleep(0.02)
    pg.mouse.up()
    time.sleep(3)
    pg.screenshot(path=SS + "/sig2_drawn__390.png")
    # clear then redraw
    pg.touchscreen.tap(285, 375)
    time.sleep(3)
    pg.screenshot(path=SS + "/sig2_cleared__390.png")
    pg.mouse.move(120, 470)
    pg.mouse.down()
    for x in range(120, 280, 10):
        pg.mouse.move(x, 475)
        time.sleep(0.02)
    pg.mouse.up()
    time.sleep(3)
    # save
    pg.touchscreen.tap(140, 800)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=SS + "/sig2_saved__390.png")
    print("sig2 done", flush=True)
    # vehicle photo chooser attempt on hub
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    try:
        with pg.expect_file_chooser(timeout=8000) as fc:
            pg.touchscreen.tap(195, 300)
        print("chooser opened!", flush=True)
    except Exception as e:
        print("no chooser on tap:", str(e)[:120], flush=True)
    print("errs:", errs[:8], flush=True)
    b.close()
print("done sig2", flush=True)
