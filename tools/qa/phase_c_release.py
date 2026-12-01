"""Release-build (8157) critical flows + QB-1 cold-boot measure."""

from playwright.sync_api import sync_playwright
import json, time

BASE = "http://127.0.0.1:8157"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    # QB-1: cold boot signed-out deep link
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    t0 = time.time()
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    fin = ""
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(2)
        try:
            fin = pg.url.replace(BASE, "")
        except Exception:
            break
        if fin == "/signin":
            break
    print(
        f"QB-1 release cold-boot redirect: {round(time.time() - t0, 1)}s -> {fin}",
        flush=True,
    )
    pg.screenshot(path=SS + "/release_coldboot__1440.png")
    ctx.close()
    # LOGIN on release
    ctx0 = b.new_context(viewport={"width": 1440, "height": 900})
    pg0 = ctx0.new_page()
    pg0.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=90000)
    try:
        pg0.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
    poke(pg0)
    time.sleep(2)
    try:
        pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    t0 = time.time()
    pg0.locator('[aria-label="name@workshop.com"]').click(force=True)
    pg0.keyboard.type(fix["adminA"]["email"], delay=5)
    pg0.locator('[aria-label="Enter your password"]').click(force=True)
    pg0.keyboard.type("QaTest#2026!", delay=5)
    pg0.keyboard.press("Enter")
    while time.time() - t0 < 90:
        poke(pg0)
        time.sleep(2)
        try:
            u = pg0.url.replace(BASE, "")
        except Exception:
            break
        if u == "/workshop":
            break
    print(
        "release login lands:",
        pg0.url.replace(BASE, ""),
        f"t={round(time.time() - t0, 1)}s",
        flush=True,
    )
    pg0.screenshot(path=SS + "/release_dashboard__1440.png")
    errs = []
    pg0.on("pageerror", lambda e: errs.append(str(e)[:150]))
    print("release pageerrors:", errs[:5])
    ctx0.storage_state(path=EV + "/ws_release_storage.json")
    ctx0.close()
    b.close()
print("release critical done")
