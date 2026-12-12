"""DOM inventory on /workshop: buttons, inputs, links, clickables."""

from playwright.sync_api import sync_playwright
import json, time

with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state="docs/evidence/qa-2026-11-30/phase-c/ws_storage.json",
    )
    pg = ctx.new_page()
    pg.goto(
        "http://127.0.0.1:8146/workshop", wait_until="domcontentloaded", timeout=90000
    )
    for i in range(12):
        try:
            pg.evaluate("document.title")
        except Exception:
            pass
        time.sleep(3)
    info = pg.evaluate("""({
      buttons: Array.from(document.querySelectorAll('button')).map(e=>e.textContent.trim().slice(0,40)),
      inputs: Array.from(document.querySelectorAll('input')).map(e=>e.getAttribute('aria-label')||e.getAttribute('placeholder')||e.type),
      links: Array.from(document.querySelectorAll('a')).map(e=>(e.textContent||'').trim().slice(0,40)),
      labelled: Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.tagName+':'+e.getAttribute('aria-label')),
      canvas: document.querySelectorAll('canvas').length,
      flt: document.querySelectorAll('flt-glass-pane').length
    })""")
    print(json.dumps(info, indent=1)[:2500])
    b.close()
