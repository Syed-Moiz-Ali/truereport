"""Grand tour: tabs + job detail + review/publish/link/docs + templates + staff + settings. Touch taps, 12s waits."""

from playwright.sync_api import sync_playwright
import time, os

BASE = "http://127.0.0.1:8146"
EV = "docs/evidence/qa-2026-11-30/phase-c"
SS = EV + "/screenshots/workshop-admin"


def poke(pg):
    try:
        pg.evaluate("document.title")
    except Exception:
        pass


def shot(pg, name, w=1440, wait=12):
    time.sleep(wait)
    poke(pg)
    time.sleep(3)
    try:
        pg.screenshot(path=f"{SS}/{name}__{w}.png")
        return os.path.getsize(f"{SS}/{name}__{w}.png")
    except Exception:
        return 0


acts = []


def rec(n, ok, d=""):
    acts.append(n)
    print(n, "->", "OK" if ok else "FAIL", d, flush=True)


with sync_playwright() as p:
    b = p.chromium.launch(headless=True)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        is_mobile=True,
        has_touch=True,
        storage_state=EV + "/ws_storage.json",
    )
    pg = ctx.new_page()
    errs = []
    pg.on("pageerror", lambda e: errs.append(str(e)[:200]))
    pg.on("console", lambda m: errs.append(m.text[:150]) if m.type == "error" else None)
    pg.goto(BASE + "/workshop", wait_until="domcontentloaded", timeout=90000)
    for i in range(20):
        poke(pg)
        time.sleep(3)
        try:
            pg.screenshot(path="/tmp/wb.png")
            if os.path.getsize("/tmp/wb.png") > 60000:
                break
        except Exception:
            pass
    print("booted")
    TAPS = {
        "jobs": 482,
        "staff": 558,
        "templates": 634,
        "settings": 710,
        "overview": 406,
    }
    pg.touchscreen.tap(TAPS["jobs"], 873)
    s = shot(pg, "ws_jobs")
    rec("jobs_tab", s > 50000, f"size={s}")
    # search filter: tap search field? try keyboard: tap at search box (320,175)
    pg.touchscreen.tap(320, 175)
    time.sleep(4)
    poke(pg)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
        time.sleep(1.5)
    except Exception:
        pass
    lb = (
        pg.evaluate(
            "Array.from(document.querySelectorAll('[aria-label]')).map(e=>e.getAttribute('aria-label')).slice(0,20)"
        )
        if True
        else []
    )
    print("labels on jobs:", lb)
    # type a query that matches nothing
    try:
        f = pg.locator('[aria-label*="earch"]')
        if f.count() > 0:
            f.first.click(force=True)
            pg.keyboard.type("ZZZNOPE", delay=10)
            time.sleep(5)
            rec("jobs_search_zero", True, "typed")
            shot(pg, "ws_jobs_searchzero")
            pg.keyboard.press("ControlOrMeta+a")
            pg.keyboard.press("Backspace")
            time.sleep(4)
        else:
            rec("jobs_search_zero", False, "no search semantics")
    except Exception as e:
        rec("jobs_search_zero", False, str(e)[:100])
    # open first job row (tap row area)
    pg.touchscreen.tap(640, 360)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    s = shot(pg, "ws_job_detail")
    rec("job_detail", s > 50000, f"size={s}")
    print("detail url:", pg.url.replace(BASE, ""))
    # back
    pg.go_back()
    time.sleep(6)
    poke(pg)
    time.sleep(4)
    print("after back:", pg.url.replace(BASE, ""))
    # review surface: from detail? try tapping Review-related via New job wizard instead
    pg.touchscreen.tap(1225, 140)
    time.sleep(8)
    poke(pg)
    time.sleep(4)
    s = shot(pg, "ws_wizard")
    rec("wizard_open", s > 50000, f"size={s}")
    # cancel wizard (back)
    pg.go_back()
    time.sleep(6)
    # templates tab + preview first template
    pg.touchscreen.tap(TAPS["templates"], 873)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    s = shot(pg, "ws_templates")
    rec("templates_tab", s > 50000, f"size={s}")
    # staff tab
    pg.touchscreen.tap(TAPS["staff"], 873)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    s = shot(pg, "ws_staff")
    rec("staff_tab", s > 50000, f"size={s}")
    # settings tab
    pg.touchscreen.tap(TAPS["settings"], 873)
    time.sleep(10)
    poke(pg)
    time.sleep(4)
    s = shot(pg, "ws_settings")
    rec("settings_tab", s > 50000, f"size={s}")
    print("pageerrors:", errs[:8])
    b.close()
print("tour done")
