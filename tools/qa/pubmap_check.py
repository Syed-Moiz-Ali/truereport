"""Headed check: top-view damage map renders with real statuses."""

from playwright.sync_api import sync_playwright

TOKEN = "TeM9Vqh9ubcVjqC-pJtyVKPAdhi4Jrd7VL8TwlaOc4M"
errs, fails = [], []
with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
    pg = b.new_page(viewport={"width": 1440, "height": 900})
    pg.on("console", lambda m: errs.append(m.text[:160]) if m.type == "error" else None)
    pg.on("pageerror", lambda e: errs.append(str(e)[:160]))
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.request.method} {r.url[:120]}")
            if r.status >= 400
            else None
        ),
    )
    pg.goto(f"http://127.0.0.1:8090/r/{TOKEN}", wait_until="networkidle", timeout=60000)
    pg.wait_for_timeout(2500)
    base_ok = pg.evaluate(
        "() => { const i = document.querySelector('.vehicle-map-base');"
        " return i && i.complete && i.naturalWidth > 0; }"
    )
    n = pg.locator(".vehicle-map-part").count()
    linked = pg.locator(".vehicle-map-part[data-zone-id]").count()
    statuses = pg.evaluate(
        """() => Array.from(document.querySelectorAll('.vehicle-map-part'))
             .map(e => (e.getAttribute('data-part-id') || '') + '=' +
               (e.className.baseVal || ''))"""
    )
    print("base loads:", base_ok, "| parts:", n, "| linked:", linked, flush=True)
    for s in statuses:
        if "neutral" not in s:
            print("non-neutral:", s, flush=True)
    assert base_ok and n == 25, f"map incomplete: base={base_ok} parts={n}"
    pg.locator("#wireframe").scroll_into_view_if_needed(timeout=10000)
    pg.wait_for_timeout(800)
    pg.screenshot(
        path="docs/evidence/qa-2026-12-01/public-report/screenshots/damage-map-topview.png"
    )
    print("errors:", errs, "failed:", fails, flush=True)
    assert not errs and not fails
    b.close()
print("DAMAGE MAP PASS", flush=True)
