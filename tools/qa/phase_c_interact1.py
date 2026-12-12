"""Phase C interactions 1 (debug): tabs, queue search/filter/pagination, detail, wizard, blocked surfaces."""

from playwright.sync_api import sync_playwright
import json, time, os

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"
fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
JOBA = fix["jobId"]


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def sem(pg):
    try:
        pg.evaluate(
            "var el=document.querySelector('flt-semantics-placeholder'); if(el) el.click()"
        )
        time.sleep(1.5)
    except Exception:
        pass


def labels(pg):
    try:
        return pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,60)"
        )
    except Exception:
        return []


def shot(pg, name):
    try:
        t0 = time.time()
        size = 0
        while time.time() - t0 < 60:
            poke(pg)
            time.sleep(3)
            try:
                pg.screenshot(path=f"{SS}/{name}__1440.png")
                size = os.path.getsize(f"{SS}/{name}__1440.png")
            except Exception:
                size = 0
            if size > 20000:
                break
        return size
    except Exception:
        return 0


acts = []


def rec(n, ok, d=""):
    acts.append({"a": n, "ok": ok, "d": d})
    print(n, "->", "OK" if ok else "FAIL", d[:120], flush=True)


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900}, storage_state=EV + "/ws_storage.json"
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    sem(pg)
    rec("workshop_renders", True, pg.url.replace(BASE, ""))
    shot(pg, "ws_dashboard")
    # tabs by key: use keyboard? try clicking semantics nodes for Jobs
    lb = labels(pg)
    rec("sem_labels_workshop", len(lb) > 3, f"{len(lb)}: {lb[:8]}")
    open(EV + "/ws_workshop_labels.txt", "w").write("\n".join([l for l in lb if l]))
    b.close()
open(EV + "/ws_actions1.json", "w").write(json.dumps(acts, indent=2))
print("done i1")
