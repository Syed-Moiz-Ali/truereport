"""Phase E: technician UI signature draw/clear/redraw/submit + vehicle-photo chooser (spoof job)."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
SS = EVE + "/screenshots/technician"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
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
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=SS + "/sig_before__390.png")
    print(
        "sig page:",
        pg.evaluate("document.body.innerText.slice(0,250)").replace("\n", " | "),
        flush=True,
    )
    # draw stroke across canvas center
    pg.touchscreen.tap(195, 350)
    time.sleep(2)
    pg.screenshot(path=SS + "/sig_drawn__390.png")
    # clear button approx + redraw + submit handled by taps; screenshot each
    pg.touchscreen.tap(120, 700)
    time.sleep(3)
    poke(pg)
    pg.screenshot(path=SS + "/sig_cleared__390.png")
    pg.touchscreen.tap(195, 350)
    time.sleep(2)
    pg.touchscreen.tap(270, 700)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=SS + "/sig_submitted__390.png")
    print("sig done", flush=True)
    # vehicle photo: job hub
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=SS + "/hub_vehicle__390.png")
    print(
        "hub:",
        pg.evaluate("document.body.innerText.slice(0,250)").replace("\n", " | "),
        flush=True,
    )
    print("errs:", errs[:8], flush=True)
    b.close()
print("done techui", flush=True)
