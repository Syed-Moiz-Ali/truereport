"""Phase C interactions 2: tab clicks by coordinates + queue + detail + back."""

from playwright.sync_api import sync_playwright
import time, os

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def shot(pg, name, timeout=60):
    t0 = time.time()
    size = 0
    while time.time() - t0 < timeout:
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path=f"{SS}/{name}__1440.png")
            size = os.path.getsize(f"{SS}/{name}__1440.png")
        except Exception:
            size = 0
        if size > 80000:
            break
    return size, round(time.time() - t0, 1)


acts = []


def rec(n, ok, d=""):
    acts.append((n, ok, d))
    print(n, "->", "OK" if ok else "FAIL", d[:120], flush=True)


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, storage_state=EV + "/ws_storage.json"
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    time.sleep(12)
    for i in range(8):
        poke(pg)
        time.sleep(2)
    s, _ = shot(pg, "ws_tab_overview")
    rec("tab_overview", s > 80000, f"size={s}")
    # bottom nav tab coords (y=873): overview 418 | jobs 488 | staff 558 | templates 628 | settings 698
    for tab, x in [
        ("jobs", 488),
        ("staff", 558),
        ("templates", 628),
        ("settings", 698),
        ("overview", 418),
    ]:
        pg.mouse.click(x, 873)
        time.sleep(7)
        poke(pg)
        time.sleep(5)
        s, _ = shot(pg, f"ws_tab_{tab}")
        rec(f"tab_{tab}", s > 80000, f"size={s}")
    print("pageerrors:", errs[:5])
    b.close()
print("done i2")
