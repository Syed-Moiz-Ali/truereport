"""Full API traffic on job detail UI."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-d"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 390, "height": 844},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/tech_storage.json",
    )
    pg = ctx.new_page()
    reqs = []
    pg.on(
        "response",
        lambda r: reqs.append((r.status, r.url)) if "127.0.0.1:8090" in r.url else None,
    )
    pg.on(
        "console",
        lambda m: (
            reqs.append(("console-" + m.type, m.text[:150]))
            if m.type in ("error", "warning")
            else None
        ),
    )
    pg.goto(
        f"http://127.0.0.1:8145/jobs/{fix['jobId']}",
        wait_until="domcontentloaded",
        timeout=90000,
    )
    time.sleep(15)
    try:
        pg.evaluate("document.title")
    except Exception:
        pass
    time.sleep(10)
    for s, u in reqs:
        print(s, u, flush=True)
    b.close()
