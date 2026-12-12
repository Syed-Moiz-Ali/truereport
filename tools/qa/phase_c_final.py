"""Final capture on clean 8156: templates, detail scrolls, staff dossier, template preview, 1024s."""

from playwright.sync_api import sync_playwright
import time, os

EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def boot(pg, base):
    pg.goto(base + "/workshop", wait_until="domcontentloaded", timeout=90000)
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


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage_8156.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    boot(pg, "http://127.0.0.1:8156")
    print("booted", flush=True)
    # templates
    pg.touchscreen.tap(802, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(6)
    pg.screenshot(path=f"{SS}/ws_c_templates__1440.png")
    print("templates", os.path.getsize(f"{SS}/ws_c_templates__1440.png"), flush=True)
    # template preview: tap first row
    pg.touchscreen.tap(640, 330)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_template_preview__1440.png")
    print(
        "tmpl preview",
        os.path.getsize(f"{SS}/ws_c_template_preview__1440.png"),
        flush=True,
    )
    print("url:", pg.url.replace("http://127.0.0.1:8156", ""))
    # jobs -> detail -> scrolls
    pg.touchscreen.tap(706, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(5)
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_jobdetail__1440.png")
    print("detail", os.path.getsize(f"{SS}/ws_c_jobdetail__1440.png"), flush=True)
    cdp = ctx.new_cdp_session(pg)
    for i in (1, 2, 3):
        cdp.send(
            "Input.dispatchTouchEvent",
            {"type": "touchStart", "touchPoints": [{"x": 720, "y": 600, "id": 1}]},
        )
        for y in range(600, 180, 40):
            cdp.send(
                "Input.dispatchTouchEvent",
                {"type": "touchMove", "touchPoints": [{"x": 720, "y": y, "id": 1}]},
            )
            time.sleep(0.04)
        cdp.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
        time.sleep(8)
        poke(pg)
        pg.screenshot(path=f"{SS}/ws_c_detail_s{i}__1440.png")
        print(
            f"scroll{i}",
            os.path.getsize(f"{SS}/ws_c_detail_s{i}__1440.png"),
            flush=True,
        )
    # staff -> dossier
    pg.touchscreen.tap(730, 873)
    time.sleep(15)
    poke(pg)
    time.sleep(5)
    pg.touchscreen.tap(640, 360)
    time.sleep(12)
    poke(pg)
    time.sleep(5)
    pg.screenshot(path=f"{SS}/ws_c_dossier__1440.png")
    print("dossier", os.path.getsize(f"{SS}/ws_c_dossier__1440.png"), flush=True)
    print("errs:", errs[:10])
    b.close()
print("done final")
