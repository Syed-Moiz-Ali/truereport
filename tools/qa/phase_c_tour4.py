"""Full tab tour with computed dock centers (538/598/658/718)."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def snap(pg):
    pg.screenshot(path="/tmp/wt.png")
    return hashlib.md5(open("/tmp/wt.png", "rb").read()).hexdigest()[:8]


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    print("booted", flush=True)
    base = snap(pg)
    for name, x in [
        ("jobs", 538),
        ("staff", 598),
        ("templates", 658),
        ("settings", 718),
    ]:
        pg.touchscreen.tap(x, 873)
        time.sleep(9)
        poke(pg)
        time.sleep(3)
        cur = snap(pg)
        print(f"{name}: changed={cur != base} {cur}", flush=True)
        pg.screenshot(path=f"{SS}/ws_tab2_{name}__1440.png")
        base = cur
    print("errs:", errs[:8])
    b.close()
print("done")
