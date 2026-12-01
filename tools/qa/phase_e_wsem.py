"""Phase E: workshop semantics probe + semantic search/pill/row nav to jobA."""

from playwright.sync_api import sync_playwright
import time

EV = "docs/evidence/qa-2026-11-30/phase-e"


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
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    pg.mouse.click(700, 857)
    time.sleep(6)
    poke(pg)
    time.sleep(3)
    print(
        "labels0:",
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,10)"
        ),
        flush=True,
    )
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(4)
        print(
            "labels1:",
            pg.evaluate(
                "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,25)"
            ),
            flush=True,
        )
    except Exception as e:
        print("sem fail", str(e)[:100], flush=True)
    b.close()
print("done", flush=True)
