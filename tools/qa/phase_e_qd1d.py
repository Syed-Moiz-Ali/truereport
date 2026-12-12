"""Phase E QD-1d: browser execution test on stored HTML served as image/jpeg."""

from playwright.sync_api import sync_playwright
import json, time

EV = "docs/evidence/qa-2026-11-30/phase-e"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
import urllib.request

req = urllib.request.Request(
    "http://127.0.0.1:8090/api/v1/auth/login",
    data=json.dumps(
        {"email": fix["techA1"]["email"], "password": "QaTest#2026!"}
    ).encode(),
    headers={"Content-Type": "application/json"},
    method="POST",
)
t = json.loads(urllib.request.urlopen(req, timeout=20).read().decode()).get(
    "accessToken"
)
urlpath = open(EV + "/security/qd1_content_url.txt").read().strip()
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(extra_http_headers={"Authorization": "Bearer " + t})
    pg = ctx.new_page()
    dialogs = []
    pg.on(
        "dialog", lambda d: (dialogs.append(d.type + ":" + d.message[:80]), d.dismiss())
    )
    pg.goto(
        "http://127.0.0.1:8090" + urlpath, wait_until="domcontentloaded", timeout=60000
    )
    time.sleep(5)
    t0 = pg.title()
    ct = pg.evaluate("document.contentType")
    print("title:", t0, flush=True)
    print("content-type seen:", ct, flush=True)
    print("dialogs:", dialogs, flush=True)
    pg.screenshot(path=EV + "/screenshots/public-report/qd1_render__1440.png")
    open(EV + "/security/qd1_execution.json", "w").write(
        json.dumps(
            {"titleAtCheck": t0, "contentType": ct, "dialogs": dialogs}, indent=2
        )
    )
    b.close()
print("done qd1d", flush=True)
