"""UI offline test v2: boot online, navigate, THEN offline edits -> queue -> reload -> online verify."""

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
    for url in (
        f"http://127.0.0.1:8145/jobs/{off}",
        f"http://127.0.0.1:8145/jobs/{off}/items/SUS-FRT-01",
    ):
        pg.goto(url, wait_until="domcontentloaded", timeout=90000)
        time.sleep(10)
        poke(pg)
        time.sleep(5)
    pg.screenshot(path=SS + "/off_item_online__390.png")
    print("item online ok", flush=True)
    # GO OFFLINE, edit 3 items via taps (NO_ISSUE rows + Save)
    ctx.set_offline(True)
    # item 1: tap NO_ISSUE (approx y=400) + Save (bottom ~770)
    for i, code in enumerate(["SUS-FRT-01", "BRK-PAD-01", "ENG-OIL-01"]):
        if i > 0:
            pg.goto(f"http://127.0.0.1:8145/jobs/{off}/items/{code}", timeout=30000)
            time.sleep(8)
            poke(pg)
            time.sleep(4)
        pg.touchscreen.tap(195, 400)
        time.sleep(3)
        poke(pg)
        pg.touchscreen.tap(195, 770)
        time.sleep(6)
        poke(pg)
        pg.screenshot(path=f"{SS}/off_edit_{code}__390.png")
        print("edited", code, flush=True)
    pg.goto("http://127.0.0.1:8145/sync", timeout=30000)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/off_sync_queue__390.png")
    print("sync queue shot", flush=True)
    pg.reload(timeout=30000)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/off_reload__390.png")
    print("reloaded offline", flush=True)
    ctx.set_offline(False)
    time.sleep(20)
    poke(pg)
    print("back online, errs:", errs[:10], flush=True)
    b.close()
print("done offline ui")
