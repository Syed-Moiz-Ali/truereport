"""Dump all semantics nodes with roles on item page."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
off = json.load(open(EV + "/offline_job2.json"))["id"]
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
        f"http://127.0.0.1:8145/jobs/{off}/items/ENG-OIL-01",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(10)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(2)
    except Exception:
        pass
    nodes = pg.evaluate(
        """Array.from(document.querySelectorAll('[aria-label]')).map(e=>({r:e.getAttribute('role'),l:(e.getAttribute('aria-label')||'').slice(0,60)})).slice(0,60)"""
    )
    print(json.dumps(nodes, indent=1), flush=True)
    b.close()
