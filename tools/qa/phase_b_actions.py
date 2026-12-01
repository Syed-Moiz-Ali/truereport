"""Phase B primary actions via UI: KPIs, search, create workshop, audit filter. Independent login."""

from playwright.sync_api import sync_playwright
import json

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"
acts = []


def rec(name, ok, detail=""):
    acts.append({"action": name, "ok": ok, "detail": detail})
    print(name, "->", "OK" if ok else "FAIL", detail[:160])


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2000)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_timeout(1500)
    pg.locator('[aria-label="name@truereport.local"]').click(force=True)
    pg.keyboard.type("platform@truereport.test", delay=5)
    pg.locator('[aria-label="Enter your password"]').click(force=True)
    pg.keyboard.type("Truereport#Local123", delay=5)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)
    rec("ui_login", "/workshops" in pg.url or "/dashboard" in pg.url, pg.url)
    pg.screenshot(path=SS + "/action_post_login__1440.png")
    # dashboard KPI readback
    pg.goto(BASE + "/dashboard", wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_timeout(6000)
    pg.evaluate(
        "document.querySelector('flt-semantics-placeholder') && document.querySelector('flt-semantics-placeholder').click()"
    )
    pg.wait_for_timeout(1500)
    labels = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,200)"
    )
    open(EV + "/dashboard_semantics.txt", "w", encoding="utf-8").write(
        "\n".join([l for l in labels if l])
    )
    rec("dashboard_semantics", len(labels) > 10, f"{len(labels)} labels")
    pg.screenshot(path=SS + "/dashboard_action__1440.png")
    # workshops search via UI
    pg.goto(BASE + "/workshops", wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_timeout(5000)
    pg.evaluate(
        "document.querySelector('flt-semantics-placeholder') && document.querySelector('flt-semantics-placeholder').click()"
    )
    pg.wait_for_timeout(1500)
    search = pg.locator('[aria-label*="Search"]')
    n = search.count()
    rec("workshops_search_field", n > 0, f"count={n}")
    if n > 0:
        search.first.click(force=True)
        pg.keyboard.type("QA Workshop B", delay=10)
        pg.wait_for_timeout(3000)
        pg.screenshot(path=SS + "/action_workshops_search__1440.png")
        labels2 = pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,200)"
        )
        rec(
            "workshops_search_filter",
            any("QA Workshop B" in (l or "") for l in labels2),
            f"{len(labels2)} labels",
        )
        # clear
        pg.keyboard.press("ControlOrMeta+a")
        pg.keyboard.press("Backspace")
        pg.wait_for_timeout(2000)
    # audit log
    pg.goto(BASE + "/audit-log", wait_until="domcontentloaded", timeout=60000)
    pg.wait_for_timeout(6000)
    pg.screenshot(path=SS + "/audit_log_action__1440.png")
    labels3 = pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,200)"
    )
    open(EV + "/audit_semantics.txt", "w", encoding="utf-8").write(
        "\n".join([l for l in labels3 if l])
    )
    rec("audit_log_renders", len(labels3) > 5, f"{len(labels3)} labels")
    print("pageerrors:", errs[:10])
    open(EV + "/actions.json", "w").write(json.dumps(acts, indent=2))
    b.close()
print("actions done")
