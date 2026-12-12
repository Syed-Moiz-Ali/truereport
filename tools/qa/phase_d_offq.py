"""Offline queue proof: edit -> sync screen pending -> online -> applied?"""

from playwright.sync_api import sync_playwright
import time, json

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
        f"http://127.0.0.1:8145/jobs/{off}/items/SUS-FRT-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    ctx.set_offline(True)
    print("OFFLINE", flush=True)
    pg.touchscreen.tap(195, 400)
    time.sleep(3)
    poke(pg)
    pg.screenshot(path=f"{SS}/offq_selected__390.png")
    pg.touchscreen.tap(195, 775)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/offq_after_save__390.png")
    print("saved tap done", flush=True)
    pg.goto("http://127.0.0.1:8145/sync", timeout=15000)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/offq_syncpage__390.png")
    print("sync page while offline shot", flush=True)
    b.close()
print("errs:", errs[:10])
print("done offq")
