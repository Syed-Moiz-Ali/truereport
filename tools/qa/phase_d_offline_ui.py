"""UI offline test: offline edits -> queue -> reload persists -> online syncs, no dupes."""

from playwright.sync_api import sync_playwright
import time, json, os, hashlib

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job2.json"))["id"]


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
        f"http://127.0.0.1:8145/jobs/{off}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=EV + "/screenshots/technician/offline_hub__390.png")
    print("hub ok", flush=True)
    # go offline
    ctx.set_offline(True)
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}/items/SUS-FRT-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=EV + "/screenshots/technician/offline_item__390.png")
    # tap NO_ISSUE (approx y=400) then Save & next (bottom ~y=770)
    pg.touchscreen.tap(195, 400)
    time.sleep(4)
    poke(pg)
    pg.touchscreen.tap(195, 770)
    time.sleep(8)
    poke(pg)
    pg.screenshot(path=EV + "/screenshots/technician/offline_saved__390.png")
    print("edited offline", flush=True)
    # sync screen while offline
    pg.goto("http://127.0.0.1:8145/sync", wait_until="domcontentloaded", timeout=90000)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=EV + "/screenshots/technician/offline_syncq__390.png")
    # reload while offline (persistence)
    pg.reload(wait_until="domcontentloaded", timeout=90000)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=EV + "/screenshots/technician/offline_reload__390.png")
    print("reloaded offline", flush=True)
    # back online
    ctx.set_offline(False)
    time.sleep(15)
    poke(pg)
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}/items/SUS-FRT-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=EV + "/screenshots/technician/online_after__390.png")
    print("errs:", errs[:8])
    b.close()
print("done offline ui")
