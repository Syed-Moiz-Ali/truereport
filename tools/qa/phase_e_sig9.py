"""Phase E: signature full submit via semantics labels."""

from playwright.sync_api import sync_playwright
import time, json

EVD = "docs/evidence/qa-2026-11-30/phase-d"
EVE = "docs/evidence/qa-2026-11-30/phase-e"
TSS = EVE + "/screenshots/technician"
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
        storage_state=EVD + "/tech_storage.json",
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
    lbls = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label'))"
    )
    print(len(lbls), flush=True)
    for l in lbls[:30]:
        print("-", l[:80].replace(chr(10), " | "), flush=True)
    b.close()
print("done", flush=True)
