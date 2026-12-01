"""Tour 3: New-job wizard, jumps, templates sweep, settings."""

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


def waitchange(pg, before, timeout=40):
    t0 = time.time()
    cur = before
    while time.time() - t0 < timeout:
        time.sleep(3)
        poke(pg)
        cur = snap(pg)
        if cur != before:
            break
    return cur, round(time.time() - t0, 1)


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
    # 1. New job wizard
    before = snap(pg)
    pg.touchscreen.tap(1225, 140)
    cur, dt = waitchange(pg, before)
    pg.screenshot(path=f"{SS}/ws_wizard_step1__1440.png")
    print(f"wizard: changed={cur != before} t={dt}s", flush=True)
    # wizard next step (look for next button bottom-right ~1225,830?)
    pg.touchscreen.tap(1225, 830)
    time.sleep(8)
    poke(pg)
    pg.screenshot(path=f"{SS}/ws_wizard_step2__1440.png")
    print("wizard step2 shot", flush=True)
    # back out via app back arrow (60,95)
    pg.touchscreen.tap(60, 95)
    time.sleep(8)
    poke(pg)
    pg.screenshot(path=f"{SS}/ws_after_wizard_back__1440.png")
    print("wizard back url:", pg.url.replace(BASE, ""), flush=True)
    # 2. templates sweep
    before = snap(pg)
    for x in (620, 634, 648, 662):
        pg.touchscreen.tap(x, 873)
        time.sleep(8)
        poke(pg)
        cur = snap(pg)
        if cur != before:
            print(f"templates hit at x={x}", flush=True)
            pg.screenshot(path=f"{SS}/ws_templates__1440.png")
            break
    else:
        print("templates: no hit", flush=True)
    print("errors:", errs[:8])
    b.close()
print("tour3 done")
