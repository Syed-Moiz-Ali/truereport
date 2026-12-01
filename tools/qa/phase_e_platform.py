"""Phase E: platform admin full sweep - login, dashboard, audit-log, health, doc-types."""

from playwright.sync_api import sync_playwright
import time, json

EV = "docs/evidence/qa-2026-11-30/phase-e"
SS = EV + "/screenshots/platform-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    errs = []
    fails = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.on(
        "response",
        lambda r: (
            fails.append(f"{r.status} {r.url[-70:]}")
            if (r.status >= 400 and "127.0.0.1:8090" in r.url)
            else None
        ),
    )
    pg.goto(
        "http://127.0.0.1:8147/signin", wait_until="domcontentloaded", timeout=90000
    )
    time.sleep(20)
    poke(pg)
    time.sleep(10)
    pg.screenshot(path=SS + "/signin__1440.png")
    print("signin taken", flush=True)
    pg.mouse.click(1142, 368)
    time.sleep(4)
    pg.keyboard.type("platform@truereport.test", delay=25)
    time.sleep(2)
    pg.screenshot(path=SS + "/signin_email__1440.png")
    pg.keyboard.press("Tab")
    time.sleep(4)
    pg.keyboard.type("Truereport#Local123", delay=25)
    time.sleep(2)
    pg.screenshot(path=SS + "/signin_filled__1440.png")
    pg.mouse.click(1142, 530)
    time.sleep(14)
    poke(pg)
    time.sleep(6)
    print("after login:", pg.url.replace("http://127.0.0.1:8147", ""), flush=True)
    pg.screenshot(path=SS + "/dashboard__1440.png")
    print(
        "dash:",
        pg.evaluate("document.body.innerText.slice(0,250)").replace("\n", " | "),
        flush=True,
    )
    for route in [
        "/audit-log",
        "/checklist/health",
        "/reports/document-types",
        "/dashboard",
    ]:
        pg.goto(
            "http://127.0.0.1:8147" + route,
            wait_until="domcontentloaded",
            timeout=90000,
        )
        time.sleep(10)
        poke(pg)
        time.sleep(5)
        tag = route.strip("/").replace("/", "_")
        pg.screenshot(path=f"{SS}/{tag}__1440.png")
        print(
            route,
            pg.evaluate("document.body.innerText.slice(0,200)").replace("\n", " | "),
            flush=True,
        )
    print("errs:", errs[:8], flush=True)
    print("fails:", fails[:8], flush=True)
    ctx.storage_state(path=EV + "/platform_storage.json")
    b.close()
print("done platform", flush=True)
