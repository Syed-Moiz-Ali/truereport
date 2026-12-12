"""Full offline cycle in ONE session: offline edits -> queue check -> online -> applied?"""

from playwright.sync_api import sync_playwright
import time, json, hashlib, os

EV = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/technician"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job2.json"))["id"]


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
        f"http://127.0.0.1:8145/jobs/{off}/items/ENG-OIL-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    ctx.set_offline(True)
    print("OFFLINE", flush=True)
    # tap NO_ISSUE then Save&next twice (two items); third item just select
    for i in range(2):
        pg.touchscreen.tap(195, 400)
        time.sleep(3)
        poke(pg)
        pg.touchscreen.tap(195, 775)
        time.sleep(9)
        poke(pg)
        time.sleep(3)
        pg.screenshot(path=f"{SS}/offc_after_save{i}__390.png")
        print(f"saved {i}", flush=True)
    # sync screen via in-app back navigation? try direct SPA nav through history: use goBack
    try:
        pg.go_back(timeout=10000)
    except Exception as e:
        print("goback fail:", str(e)[:80], flush=True)
    time.sleep(6)
    poke(pg)
    pg.screenshot(path=f"{SS}/offc_after_back__390.png")
    print("after back:", pg.url.replace("http://127.0.0.1:8145", "")[:80], flush=True)
    ctx.set_offline(False)
    print("ONLINE", flush=True)
    time.sleep(25)
    poke(pg)
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}/items/ENG-OIL-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/offc_reverify__390.png")
    print("errs:", errs[:8])
    b.close()
print("done offline full")
