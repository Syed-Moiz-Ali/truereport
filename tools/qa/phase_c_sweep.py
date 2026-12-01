"""Phase C surface sweep (debug 8146): routes + tabs, poke-gated, render-gated shots."""

from playwright.sync_api import sync_playwright
import json, csv, os, time

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
CON = EV + "/console"
for d in (SS, CON):
    os.makedirs(d, exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
ADMIN = fix["adminA"]["email"]
ROUTES = ["/signin", "/workshop", "/unauthorized", "/no-such-path-qc"]
TABS = [
    ("dashboard", "workshop-tab-overview"),
    ("jobs", "workshop-tab-jobs"),
    ("staff", "workshop-tab-staff"),
    ("templates", "workshop-tab-templates"),
    ("settings", "workshop-tab-settings"),
]
CSV = EV + "/surfaces.csv"
HDR = [
    "surface",
    "tab_path",
    "signed_out",
    "signed_in",
    "actions",
    "console",
    "screenshot",
    "verdict",
    "notes",
]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def shot_render(pg, path, timeout=75):
    t0 = time.time()
    size = 0
    while time.time() - t0 < timeout:
        poke(pg)
        time.sleep(4)
        try:
            pg.screenshot(path=path)
            size = os.path.getsize(path)
        except Exception:
            size = 0
        if size > 20000:
            break
    return size, round(time.time() - t0, 1)


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    # SIGNED-OUT
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:200]}")
                if m.type in ("error",)
                else None
            ),
        )
        pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.url[:130]}")
                if (r.status >= 400 and "127.0.0.1:8080" in r.url)
                else None
            ),
        )
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            time.sleep(3)
            poke(pg)
            t1 = time.time()
            while time.time() - t1 < 60:
                poke(pg)
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    break
                if fin == "/signin":
                    break
                time.sleep(2)
            tag = route.replace("/", "_").strip("_") or "root"
            size, dt = shot_render(pg, f"{SS}/{tag}_out__1440.png")
            ok = fin == "/signin"
            print(
                f"OUT {route} -> {fin} | errs:{len(errs)} fails:{len(fails)} [{('PASS' if ok else 'REVIEW')}]",
                flush=True,
            )
            verdict = "PASS" if ok else "REVIEW"
        except Exception as e:
            fin = ""
            verdict = "BLOCKED"
            size = 0
            print(f"OUT {route} BLOCKED {str(e)[:120]}", flush=True)
        with open(CSV, "a", newline="", encoding="utf-8") as f:
            csv.DictWriter(f, fieldnames=HDR).writerow(
                {
                    "surface": route,
                    "tab_path": route,
                    "signed_out": fin,
                    "signed_in": "",
                    "actions": "",
                    "console": " | ".join(errs[:4]),
                    "screenshot": f"{SS}/{tag}_out__1440.png",
                    "verdict": verdict,
                    "notes": f"shot={size}",
                }
            )
        pg.close()
    ctx.close()
    # LOGIN
    ctx0 = b.new_context(viewport={"width": 1440, "height": 900})
    pg0 = ctx0.new_page()
    pg0.goto(BASE + "/signin", wait_until="domcontentloaded", timeout=90000)
    try:
        pg0.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    except Exception:
        pass
    time.sleep(3)
    poke(pg0)
    time.sleep(2)
    try:
        pg0.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    pg0.locator('[aria-label="name@workshop.com"]').click(force=True)
    pg0.keyboard.type(ADMIN, delay=5)
    pg0.locator('[aria-label="Enter your password"]').click(force=True)
    pg0.keyboard.type("QaTest#2026!", delay=5)
    pg0.keyboard.press("Enter")
    t0 = time.time()
    while time.time() - t0 < 90:
        poke(pg0)
        time.sleep(2)
        try:
            u = pg0.url.replace(BASE, "")
        except Exception:
            break
        if u == "/workshop":
            break
    print("login lands:", pg0.url.replace(BASE, ""), flush=True)
    pg0.screenshot(path=f"{SS}/signin_in__1440.png")
    ctx0.storage_state(path=EV + "/ws_storage.json")
    ctx0.close()
    # SIGNED-IN routes + tabs
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, storage_state=EV + "/ws_storage.json"
    )
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:200]}")
                if m.type in ("error",)
                else None
            ),
        )
        pg.on("pageerror", lambda e: errs.append(f"pageerror: {str(e)[:250]}"))
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.url[:130]}")
                if (r.status >= 400 and "127.0.0.1:8080" in r.url)
                else None
            ),
        )
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            time.sleep(3)
            poke(pg)
            time.sleep(8)
            poke(pg)
            fin = pg.url.replace(BASE, "")
            tag = route.replace("/", "_").strip("_") or "root"
            size, dt = shot_render(pg, f"{SS}/{tag}_in__1440.png")
            print(
                f"IN {route} -> {fin} | errs:{len(errs)} fails:{len(fails)}", flush=True
            )
        except Exception as e:
            fin = ""
            size = 0
            print(f"IN {route} BLOCKED {str(e)[:120]}", flush=True)
        with open(CSV, "a", newline="", encoding="utf-8") as f:
            csv.DictWriter(f, fieldnames=HDR).writerow(
                {
                    "surface": route,
                    "tab_path": route,
                    "signed_out": "",
                    "signed_in": fin,
                    "actions": "",
                    "console": " | ".join(errs[:4]),
                    "screenshot": f"{SS}/{tag}_in__1440.png",
                    "verdict": "PASS" if not errs and not fails else "REVIEW",
                    "notes": f"shot={size}",
                }
            )
        pg.close()
    # TABS via key clicks
    pg = ctx.new_page()
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    time.sleep(10)
    poke(pg)
    time.sleep(6)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    n = pg.locator("[aria-label]").count()
    print("aria labels on /workshop:", n)
    try:
        pg.screenshot(path=f"{SS}/workshop_tabs__1440.png")
    except Exception:
        pass
    ctx.close()
    b.close()
print("sweep done")
