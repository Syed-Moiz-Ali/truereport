"""Phase E: workshop admin UI - login, queue, job A detail/review."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
jobA = fix["jobId"]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    fails = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[-60:]}")
            if (r.status >= 400 and "127.0.0.1:8090" in r.url)
            else None
        ),
    )
    pg.goto(
        "http://127.0.0.1:8146/signin", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(8)
    pg.screenshot(path=SS + "/signin__1440.png")
    print("signin shot", flush=True)
    boxes = pg.get_by_role("textbox").all()
    print("textboxes:", len(boxes), flush=True)
    if len(boxes) >= 2:
        pg.mouse.click(1120, 380)
        time.sleep(2)
        pg.keyboard.type(fix["adminA"]["email"], delay=8)
        time.sleep(1)
        pg.screenshot(path=SS + "/signin_email__1440.png")
        pg.keyboard.press("Tab")
        time.sleep(2)
        pg.keyboard.type("QaTest#2026!", delay=8)
        time.sleep(1)
        pg.screenshot(path=SS + "/signin_filled__1440.png")
        pg.mouse.click(1155, 569)
        time.sleep(12)
        pg.mouse.click(1027, 543)
        time.sleep(12)
        poke(pg)
        time.sleep(6)
        print(
            "after login url:",
            pg.url.replace("http://127.0.0.1:8146", ""),
            flush=True,
        )
        pg.screenshot(path=SS + "/workshop_home__1440.png")
        print(
            "home body:",
            pg.evaluate("document.body.innerText.slice(0,400)").replace("\n", " | "),
            flush=True,
        )
        ctx.storage_state(path=EV + "/workshop_storage.json")
    print("errs:", errs[:6])
    print("fails:", fails[:6])
    ctx.storage_state(path=EV + "/workshop_storage.json")
    b.close()
print("done workshop ui")
