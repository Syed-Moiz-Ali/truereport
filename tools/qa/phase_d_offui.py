"""Offline UI test part 1: open OFF1 job + first item, capture for targets."""

from playwright.sync_api import sync_playwright
import time, json, os

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job.json"))["id"]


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
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{off}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(8)
    pg.screenshot(path=EV + "/screenshots/technician/off_job_detail__390.png")
    print(
        "detail shot",
        os.path.getsize(EV + "/screenshots/technician/off_job_detail__390.png"),
        flush=True,
    )
    b.close()
print("done")
