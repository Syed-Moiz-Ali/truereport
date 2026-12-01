"""Phase E: workshop job detail UI for pending (jobB) + published (jobA) via search."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/phase-e/second_job.json"))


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
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)  # jobs tab
    # search QA Reject
    pg.mouse.click(285, 158)
    time.sleep(2)
    pg.keyboard.type("QA Reject", delay=15)
    time.sleep(5)
    poke(pg)
    time.sleep(3)
    pg.screenshot(path=f"{SS}/jobs_search__1440.png")
    print(
        "search:",
        pg.evaluate("document.body.innerText.slice(0,200)").replace("\n", " | "),
        flush=True,
    )
    # tap first result row
    pg.mouse.click(700, 340)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    pg.screenshot(path=f"{SS}/jobB_detail__1440.png")
    print(
        "detail:",
        pg.evaluate("document.body.innerText.slice(0,400)").replace("\n", " | "),
        flush=True,
    )
    # scroll for review section
    pg.mouse.wheel(0, 800)
    time.sleep(4)
    poke(pg)
    time.sleep(2)
    pg.screenshot(path=f"{SS}/jobB_detail_scroll__1440.png")
    print("errs:", errs[:8], flush=True)
    print("fails:", fails[:8], flush=True)
    b.close()
print("done detail", flush=True)
