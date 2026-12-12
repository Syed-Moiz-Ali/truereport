"""Phase E: workshop deep UI - tabs, review queue, job detail, report/link pages."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/workshop_storage.json",
    )
    pg = ctx.new_page()
    errs = []
    fails = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[-70:]}")
            if (r.status >= 400 and "127.0.0.1:8090" in r.url)
            else None
        ),
    )
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    # bottom nav tabs (5 icons)
    for i, (x, label) in enumerate(
        [(700, "jobs"), (765, "staff"), (830, "reports"), (895, "settings")]
    ):
        pg.mouse.click(x, 857)
        time.sleep(6)
        poke(pg)
        time.sleep(3)
        pg.screenshot(path=f"{SS}/tab_{label}__1440.png")
        print(
            label,
            pg.evaluate("document.body.innerText.slice(0,120)").replace("\n", " | "),
            flush=True,
        )
    pg.mouse.click(632, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(2)  # back to overview
    # Review button top-right
    pg.mouse.click(1173, 132)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/review_queue__1440.png")
    print(
        "review:",
        pg.evaluate("document.body.innerText.slice(0,300)").replace("\n", " | "),
        flush=True,
    )
    print("errs:", errs[:8], flush=True)
    print("fails:", fails[:8], flush=True)
    b.close()
print("done deep", flush=True)
