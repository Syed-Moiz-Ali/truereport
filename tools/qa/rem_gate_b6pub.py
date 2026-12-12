"""GATE B6 public-report headed shot (read-only GET on sibling ACTIVE link)."""

import json, os
from playwright.sync_api import sync_playwright

EV = "docs/evidence/qa-2026-12-01/release-gate"
out = {"headless": False, "engine": "chromium", "errors": [], "failed": []}
PUB = "http://127.0.0.1:8090/r/TeM9Vqh9ubcVjqC-pJtyVKPAdhi4Jrd7VL8TwlaOc4M"

with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        record_har_path=f"{EV}/smoke/b6_public.har",
    )
    pg = ctx.new_page()
    pg.on(
        "console",
        lambda m: out["errors"].append(m.text[:200]) if m.type == "error" else None,
    )
    pg.on("pageerror", lambda e: out["errors"].append(str(e)[:200]))
    pg.on(
        "response",
        lambda r: (
            out["failed"].append(f"{r.status} {r.request.method} {r.url[:130]}")
            if r.status >= 400
            else None
        ),
    )
    pg.goto(PUB, wait_until="networkidle", timeout=60000)
    pg.wait_for_timeout(4000)
    body = pg.evaluate("document.body.innerText") or ""
    out["body_len"] = len(body)
    out["looks_like_report"] = (
        ("JOB-C45B8CD7" in body) or ("TrueReport" in body) or ("Inspection" in body)
    )
    pg.screenshot(path=f"{EV}/smoke/public_report_1440.png")
    out["public_shot"] = True
    json.dump(out, open(f"{EV}/smoke/public_headed.json", "w"), indent=2)
    print(
        "PUBLIC done, body:",
        len(body),
        "report-like:",
        out["looks_like_report"],
        "errs:",
        len(out["errors"]),
        "fails:",
        len(out["failed"]),
        flush=True,
    )
    b.close()
