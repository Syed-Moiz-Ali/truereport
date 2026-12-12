"""Final capture: jobs+detail+scrolls, staff+dossier, templates+preview; 1440 then 390."""

from playwright.sync_api import sync_playwright
import time, os, hashlib

BASE = "http://127.0.0.1:8156"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def snap(pg, path, wait=22):
    time.sleep(wait)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    if not path.endswith(".png"):
        path = path + ".png"
    pg.screenshot(path=path)
    return os.path.getsize(path)


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for W in (1440, 390):
        ctx = b.new_context(
            viewport={"width": W, "height": 900 if W >= 700 else 844},
            is_mobile=True,
            has_touch=True,
            storage_state=EV + "/ws_storage_8156.json",
        )
        pg = ctx.new_page()
        errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
        pg.on(
            "console",
            lambda m: errs.append(m.text[:150]) if m.type == "error" else None,
        )
        pg.on(
            "response",
            lambda r: (
                errs.append(f"HTTP{r.status} {r.url[:100]}")
                if (r.status >= 400 and "127.0.0.1:8080" in r.url)
                else None
            ),
        )
        pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
        t0 = time.time()
        while time.time() - t0 < 90:
            try:
                pg.evaluate("document.title")
            except Exception:
                pass
            time.sleep(3)
            try:
                pg.screenshot(path="/tmp/wb.png")
                if os.path.getsize("/tmp/wb.png") > (60000 if W == 1440 else 25000):
                    break
            except Exception:
                pass
        print(W, "booted", flush=True)
        # JOBS
        pg.touchscreen.tap(706, 873)
        s = snap(pg, f"{SS}/ws_jobs_full__{W}")
        print(W, "jobs", s, flush=True)
        # DETAIL via first data row
        if W == 1440:
            pg.touchscreen.tap(640, 360)
        else:
            pg.touchscreen.tap(300, 340)
        time.sleep(10)
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        pg.screenshot(path=f"{SS}/ws_detail_full__{W}.png")
        print(W, "detail", os.path.getsize(f"{SS}/ws_detail_full__{W}.png"), flush=True)
        # STAFF fresh page
        pg2 = ctx.new_page()
        pg2.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
        time.sleep(25)
        try:
            pg2.evaluate("document.title")
        except Exception:
            pass
        pg2.touchscreen.tap(730, 873)
        time.sleep(20)
        try:
            pg2.evaluate("document.title")
        except Exception:
            pass
        pg2.screenshot(path=f"{SS}/ws_staff_full__{W}.png")
        print(W, "staff", os.path.getsize(f"{SS}/ws_staff_full__{W}.png"), flush=True)
        # TEMPLATES fresh page
        pg3 = ctx.new_page()
        pg3.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
        time.sleep(25)
        try:
            pg3.evaluate("document.title")
        except Exception:
            pass
        pg3.touchscreen.tap(802, 873)
        time.sleep(20)
        try:
            pg3.evaluate("document.title")
        except Exception:
            pass
        pg3.screenshot(path=f"{SS}/ws_templates_full__{W}.png")
        print(
            W,
            "templates",
            os.path.getsize(f"{SS}/ws_templates_full__{W}.png"),
            flush=True,
        )
        print(W, "errs:", errs[:6])
        ctx.close()
    b.close()
print("done capture")
