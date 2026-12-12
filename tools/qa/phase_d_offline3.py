"""UI offline test v2: in-app navigation only (Next item button)."""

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
    for i in range(3):
        # tap NO_ISSUE (y~400) then Save & next (bottom left ~195,775)
        pg.touchscreen.tap(195, 400)
        time.sleep(3)
        poke(pg)
        pg.touchscreen.tap(195, 775)
        time.sleep(8)
        poke(pg)
        time.sleep(4)
        pg.screenshot(path=f"{SS}/off2_edit{i}__390.png")
        print(f"edit {i} done", flush=True)
    pg.screenshot(path=f"{SS}/off2_sync_state__390.png")
    # reload while offline (SPA shell may fail -> record outcome)
    try:
        pg.reload(wait_until="domcontentloaded", timeout=30000)
        time.sleep(8)
        poke(pg)
        pg.screenshot(path=f"{SS}/off2_reload__390.png")
        print("reload ok", flush=True)
    except Exception as e:
        pg.screenshot(path=f"{SS}/off2_reload_fail__390.png")
        print("reload failed (expected w/o SW):", str(e)[:100], flush=True)
    ctx.set_offline(False)
    time.sleep(20)
    poke(pg)
    pg.screenshot(path=f"{SS}/off2_backonline__390.png")
    print("errs:", errs[:8])
    b.close()
print("done offline v2")
