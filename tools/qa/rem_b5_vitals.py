"""F-perf browser smoke: LCP/CLS on release signin pages (Chromium)."""

import json, os
from playwright.sync_api import sync_playwright

EV = "docs/evidence/qa-2026-11-30/remediation/batch5"
out = {}
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    for app, port in [("workshop", 8146), ("platform", 8147), ("technician", 8145)]:
        pg = b.new_page(viewport={"width": 1440, "height": 900})
        pg.goto(
            f"http://127.0.0.1:{port}/signin",
            wait_until="domcontentloaded",
            timeout=60000,
        )
        try:
            pg.wait_for_function(
                "(document.body.innerText || '').length > 50", timeout=120000
            )
        except Exception:
            pass
        pg.wait_for_timeout(3000)
        vitals = pg.evaluate(
            """new Promise((resolve) => {
              let lcp = null, cls = 0;
              try {
                new PerformanceObserver((l) => {
                  const e = l.getEntries().pop();
                  if (e) lcp = e.startTime;
                }).observe({type: 'largest-contentful-paint', buffered: true});
                new PerformanceObserver((l) => {
                  for (const e of l.getEntries()) { if (!e.hadRecentInput) cls += e.value; }
                }).observe({type: 'layout-shift', buffered: true});
              } catch (err) {}
              setTimeout(() => resolve({lcp_ms: lcp, cls: cls}), 4000);
            })"""
        )
        out[app] = vitals
        print(app, vitals, flush=True)
        pg.close()
    b.close()
json.dump(out, open(f"{EV}/web_vitals.json", "w"), indent=2)
print("WEB VITALS DONE")
