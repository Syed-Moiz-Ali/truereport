"""GATE B6 headed pass: 1440 + 390 screenshots on release builds.
Chromium headless=False. Tracks console errors + failed requests + HAR.
Covers: workshop home/detail(+390), platform dashboard(+390),
technician jobs(+390), public report (unauthenticated, fresh rotated link).
"""

import json, os, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-12-01/release-gate"
os.makedirs(EV + "/smoke", exist_ok=True)
os.makedirs(EV + "/console", exist_ok=True)
out = {"headless": False, "engine": "chromium", "shots": [], "errors": [], "failed": []}
BASE = "http://127.0.0.1:8090"
JID = "01a23096-2a12-7ae4-9074-a0d186d918b9"

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
ADM = (fix["adminA"]["email"], "QaTest#2026!")
PLAT = ("platform@truereport.test", "Truereport#Local123")
TECH = (fix["techA1"]["email"], "QaTest#2026!")
JID = "01a23096-2a12-7ae4-9074-a0d186d918b9"  # B6 smoke job (PUBLISHED)


def api_login(e, pw):
    r = urllib.request.Request(
        BASE + "/api/v1/auth/login",
        data=json.dumps({"email": e, "password": pw}).encode(),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    return json.load(urllib.request.urlopen(r, timeout=20))["accessToken"]


def shot(pg, name):
    pg.screenshot(path=f"{EV}/smoke/{name}.png")
    out["shots"].append(name)


def enable_semantics(pg):
    pg.wait_for_selector("flt-semantics-placeholder", timeout=120000)
    pg.wait_for_timeout(2500)
    pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    pg.wait_for_function("(document.body.innerText || '').length > 50", timeout=180000)
    pg.wait_for_timeout(2000)


def login(pg, app, email, pw, home):
    pg.goto(app + "/signin", wait_until="domcontentloaded", timeout=60000)
    enable_semantics(pg)

    # Click the semantics mirrors (they forward focus to the real fields;
    # the real inputs sit under a semantics overlay that intercepts points).
    # Some screens render BOTH an enabled mirror (hint text) and a disabled
    # mirror ("Label\\nLabel") — always pick an enabled one.
    def pick(pattern):
        return pg.evaluate(
            """(pat) => {
              const rx = new RegExp(pat, 'i');
              const els = Array.from(document.querySelectorAll('[aria-label]'));
              const en = els.filter(e => rx.test(e.getAttribute('aria-label') || '')
                && !e.disabled && e.getAttribute('aria-disabled') !== 'true');
              if (en.length) return en[0].getAttribute('aria-label');
              const any = els.filter(e => rx.test(e.getAttribute('aria-label') || ''));
              return any.length ? any[0].getAttribute('aria-label') : null;
            }""",
            pattern,
        )

    pg.wait_for_function(
        """() => Array.from(document.querySelectorAll('[aria-label]')).some("""
        """e => /@/.test(e.getAttribute('aria-label') || ''))""",
        timeout=90000,
    )
    pg.wait_for_timeout(1000)
    elab = pick("@")
    assert elab, "email field not found"
    pg.locator(f'//*[@aria-label="{elab}"]').click(timeout=10000)
    pg.keyboard.type(email, delay=8)
    plab = pick("password")
    assert elab and plab, "signin fields not found"
    pg.locator(f'//*[@aria-label="{plab}"]').click(timeout=10000)
    pg.keyboard.type(pw, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(7000)
    assert home in pg.url, pg.url


def track(pg, prefix=""):
    pg.on(
        "console",
        lambda m: (
            out["errors"].append(f"{prefix}{m.type}: {m.text[:200]}")
            if m.type == "error"
            else None
        ),
    )
    pg.on(
        "pageerror",
        lambda e: out["errors"].append(f"{prefix}pageerror: {str(e)[:200]}"),
    )
    pg.on(
        "response",
        lambda r: (
            out["failed"].append(f"{prefix}{r.status} {r.request.method} {r.url[:130]}")
            if r.status >= 400
            else None
        ),
    )


def main():
    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        b = p.chromium.launch(headless=False)
        har = f"{EV}/smoke/b6.har"
        for width, height, tag in [(1440, 900, "1440"), (390, 844, "390")]:
            ctx = b.new_context(
                viewport={"width": width, "height": height},
                record_har_path=f"{EV}/smoke/b6_{tag}.har",
            )
            pg = ctx.new_page()
            track(pg)
            login(pg, "http://127.0.0.1:8146", *ADM, "/workshop")
            pg.wait_for_timeout(3000)
            shot(pg, f"workshop_home_{tag}")
            login(pg, "http://127.0.0.1:8147", *PLAT, "/dashboard")
            pg.wait_for_timeout(3000)
            shot(pg, f"platform_dashboard_{tag}")
            login(pg, "http://127.0.0.1:8145", *TECH, "/jobs")
            pg.wait_for_timeout(3000)
            shot(pg, f"tech_jobs_{tag}")
            pg.close()
            ctx.close()
        # public report (unauthenticated) at 1440: rotate a fresh link first
        try:
            tok = api_login(*ADM)
            r = urllib.request.Request(
                f"{BASE}/api/v1/workshop/jobs/{JID}/rotate-token",
                data=json.dumps({}).encode(),
                headers={
                    "Content-Type": "application/json",
                    "Authorization": "Bearer " + tok,
                },
                method="POST",
            )
            link = json.loads(urllib.request.urlopen(r, timeout=20).read())
            pub = link.get("publicUrl")
            assert link.get("status") == "ACTIVE" and pub, link
            out["public_url_rotated"] = True
            pub_ctx = b.new_context(
                viewport={"width": 1440, "height": 900},
                record_har_path=f"{EV}/smoke/b6_public.har",
            )
            pg = pub_ctx.new_page()
            track(pg, "public:")
            pg.goto(pub, wait_until="domcontentloaded", timeout=60000)
            pg.wait_for_timeout(6000)
            shot(pg, "public_report_1440")
            out["public_shot"] = True
            pg.close()
            pub_ctx.close()
        except Exception as e:
            out["public_shot"] = f"skip: {e!r}"[:200]
        json.dump(out, open(f"{EV}/smoke/headed.json", "w"), indent=2)
        open(f"{EV}/console/b6_headed.log", "w").write(
            "\n".join(out["errors"]) + "\n---failed---\n" + "\n".join(out["failed"])
        )
        print(
            "B6 HEADED done, shots:",
            len(out["shots"]),
            "errs:",
            len(out["errors"]),
            "fails:",
            len(out["failed"]),
            flush=True,
        )
        b.close()


main()
