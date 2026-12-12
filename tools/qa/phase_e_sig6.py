"""Phase E: enable semantics on signature page, then fill name."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
SS = EVE + "/screenshots/technician"
job = json.load(open(EVE + "/spoof_job.json"))["id"]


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
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{job}/signature",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    time.sleep(4)
    print(
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,12)"
        ),
        flush=True,
    )
    print(pg.evaluate("document.querySelectorAll('input').length"), flush=True)
    pg.screenshot(path=SS + "/sig6_sem__390.png")
    b.close()
print("done", flush=True)
