"""Capture failing request on job detail UI."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))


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
    fails = []
    pg.on("response", lambda r: fails.append(f"{r.status} {r.url}"))
    pg.on(
        "console",
        lambda m: (
            fails.append(f"console-{m.type}: {m.text[:200]}")
            if m.type == "error"
            else None
        ),
    )
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{fix['jobId']}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(12)
    poke(pg)
    time.sleep(12)
    print("fails:")
    for f in fails[:15]:
        print(" ", f)
    b.close()
