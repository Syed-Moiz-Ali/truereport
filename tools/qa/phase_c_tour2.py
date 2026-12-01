"""Tour v2: hash-change gated screenshots after each tap."""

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


def tapshot(pg, name, x, y, w=1440, timeout=45):
    before = snap(pg)
    pg.touchscreen.tap(x, y)
    t0 = time.time()
    cur = before
    while time.time() - t0 < timeout:
        time.sleep(3)
        poke(pg)
        cur = snap(pg)
        if cur != before:
            break
    pg.screenshot(path=f"{SS}/{name}__{w}.png")
    return before, cur, round(time.time() - t0, 1)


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
    TAPS = {
        "jobs": 482,
        "staff": 558,
        "templates": 634,
        "settings": 710,
        "overview": 406,
    }
    for name, x in [
        ("jobs", 482),
        ("staff", 558),
        ("templates", 634),
        ("settings", 710),
    ]:
        a, c, dt = tapshot(pg, f"ws_tab_{name}", x, 873)
        print(f"tab {name}: {a}->{c} t={dt}s changed={a != c}", flush=True)
    # job detail: from jobs tab, tap first row
    pg.touchscreen.tap(TAPS["jobs"], 873)
    time.sleep(10)
    poke(pg)
    a, c, dt = tapshot(pg, "ws_job_detail", 640, 360)
    print(f"detail: {a}->{c} t={dt}s url={pg.url.replace(BASE, '')}", flush=True)
    # review tab/section inside detail: tap around (630,300)? screenshot first
    print("errors:", errs[:8])
    b.close()
print("tour2 done")
