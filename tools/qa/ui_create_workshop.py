"""UI create workshop E via form + verify via API."""

from playwright.sync_api import sync_playwright
import json, time, urllib.request, urllib.error

BASE = "http://127.0.0.1:8147"
EV = "docs/evidence/qa-2026-11-30/phase-b"
SS = EV + "/screenshots/platform-admin"


def api(m, p, token=None, body=None):
    url = "http://127.0.0.1:8080" + p
    data = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    if token:
        h["Authorization"] = f"Bearer {token}"
    r = urllib.request.Request(url, data=data, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            b = resp.read().decode()
            return resp.status, (json.loads(b) if b.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def login(e, pw):
    s, b = api("POST", "/api/v1/auth/login", body={"email": e, "password": pw})
    return b.get("accessToken")


plat = login("platform@truereport.test", "Truereport#Local123")
with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        storage_state=EV + "/storage_state.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(BASE + "/workshops/new", wait_until="domcontentloaded", timeout=90000)
    time.sleep(10)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    except Exception:
        pass
    time.sleep(2)
    pg.locator('[aria-label="Workshop name"]').click(force=True)
    pg.keyboard.type("QA Workshop E", delay=5)
    pg.locator('[aria-label="Contact email"]').click(force=True)
    pg.keyboard.type("qa.workshopE@truereport.test", delay=5)
    pg.locator('[aria-label="Temporary password"]').click(force=True)
    pg.keyboard.type("QaTest#2026!", delay=5)
    pg.locator('[aria-label="Confirm password"]').click(force=True)
    pg.keyboard.type("QaTest#2026!", delay=5)
    pg.keyboard.press("Enter")
    time.sleep(8)
    # if still on form, try Tab+Enter to reach submit
    print("after enter:", pg.url.replace(BASE, ""))
    pg.keyboard.press("Tab")
    pg.keyboard.press("Enter")
    time.sleep(8)
    print("after tab-enter:", pg.url.replace(BASE, ""))
    pg.screenshot(path=SS + "/action_workshop_created__1440.png")
    print("pageerrors:", errs[:5])
    b.close()
s, b = api("GET", "/api/v1/platform/workshops", token=plat)
names = [w.get("name") for w in b] if isinstance(b, list) else b
print("workshops now:", names)
open(EV + "/api/requests/ui_create_workshop_E.json", "w").write(
    json.dumps({"names": names}, indent=2, default=str)
)
