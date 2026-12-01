"""Phase D route sweep (technician release 8145): signed-out + signed-in."""

from playwright.sync_api import sync_playwright
import json, csv, time, os

BASE = "http://127.0.0.1:8145"
EV = "docs/evidence/qa-2026-11-30/phase-d"
SS = EV + "/screenshots/technician"
CON = EV + "/console"
for d in (SS, CON):
    os.makedirs(d, exist_ok=True)
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
JOB = fix["jobId"]
ROUTES = [
    "/signin",
    "/jobs",
    f"/jobs/{JOB}",
    f"/jobs/{JOB}/items/ENG-OIL-01",
    f"/jobs/{JOB}/summary",
    f"/jobs/{JOB}/signature",
    f"/jobs/{JOB}/completed",
    "/profile",
    "/sync",
    "/sync/conflicts/x",
    "/unauthorized",
    "/nope-xyz",
]
CSV = EV + "/surfaces.csv"
HDR = [
    "surface",
    "signed_out",
    "signed_in",
    "actions",
    "console",
    "screenshot",
    "verdict",
    "notes",
]


def slug(r):
    return (r.replace("/", "_").replace(":", "") or "root").strip("_") or "root"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    # OUT
    ctx = b.new_context(
        viewport={"width": 390, "height": 844}, is_mobile=True, has_touch=True
    )
    for route in ROUTES:
        pg = ctx.new_page()
        errs = []
        fails = []
        pg.on(
            "console",
            lambda m: (
                errs.append(f"{m.type}: {m.text[:180]}") if m.type == "error" else None
            ),
        )
        pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.url[:120]}")
                if (r.status >= 400 and "127.0.0.1:8090" in r.url)
                else None
            ),
        )
        try:
            pg.goto(BASE + route, wait_until="domcontentloaded", timeout=90000)
            t0 = time.time()
            while time.time() - t0 < 60:
                poke(pg)
                time.sleep(2)
                try:
                    fin = pg.url.replace(BASE, "")
                except Exception:
                    break
                if fin == "/signin":
                    break
            tag = f"{slug(route)}_out"
            shot = f"{SS}/{tag}__390.png"
            pg.screenshot(path=shot)
            ok = fin == "/signin"
            print(f"OUT {route} -> {fin} [{'PASS' if ok else 'REVIEW'}]", flush=True)
            v = "PASS" if ok else "REVIEW"
        except Exception as e:
            fin = ""
            shot = ""
            v = "BLOCKED"
            print(f"OUT {route} BLOCKED {str(e)[:100]}", flush=True)
        with open(CSV, "a", newline="", encoding="utf-8") as f:
            csv.DictWriter(f, fieldnames=HDR).writerow(
                {
                    "surface": route,
                    "signed_out": fin,
                    "signed_in": "",
                    "actions": "",
                    "console": " | ".join(errs[:4]),
                    "screenshot": shot,
                    "verdict": v,
                    "notes": "out",
                }
            )
        pg.close()
    ctx.close()
    # LOGIN
    ctx0 = b.new_context(
        viewport={"width": 390, "height": 844}, is_mobile=True, has_touch=True
    )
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
    lbs = pg0.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,10)"
    )
    print("signin labels:", lbs, flush=True)
    pg0.screenshot(path=f"{SS}/signin_out__390.png")
    ctx0.storage_state(path=EV + "/tech_storage.json")
    ctx0.close()
    b.close()
print("done routes-out")
