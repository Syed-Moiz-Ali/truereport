"""Batch 4 headed verification: QA-E3 (reject), QA-E4 (signout),
F-1024 (1024 screenshots), F-firefox + F-webkit flows.

Usage: python tools/qa/rem_b4_headed.py [--headless]
Default is headed; falls back to headless on failure.
"""

import json, os, sys, urllib.request, urllib.error

EV = "docs/evidence/qa-2026-11-30/remediation/batch4"
os.makedirs(EV + "/shots", exist_ok=True)
HEADLESS = "--headless" in sys.argv

API = "http://127.0.0.1:8090"
APPS = {
    "workshop": "http://127.0.0.1:8146",
    "platform": "http://127.0.0.1:8147",
    "technician": "http://127.0.0.1:8145",
}
out = {"headless": HEADLESS, "steps": {}}

fix = json.load(open("docs/evidence/qa-2026-11-30/fixtures.json"))
CREDS = {
    "workshop": (fix["adminA"]["email"], "QaTest#2026!"),
    "platform": ("platform@truereport.test", "Truereport#Local123"),
    "technician": (fix["techA1"]["email"], "QaTest#2026!"),
}


def api(m, p, body=None, tok=None):
    d = json.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if d is not None:
        h["Content-Type"] = "application/json"
    if tok:
        h["Authorization"] = "Bearer " + tok
    r = urllib.request.Request(API + p, data=d, headers=h, method=m)
    try:
        with urllib.request.urlopen(r, timeout=30) as x:
            return x.status, json.loads(x.read().decode() or "null")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def login_tok(email, pw):
    s, b = api("POST", "/api/v1/auth/login", body={"email": email, "password": pw})
    assert s == 200, (s, b)
    return b["accessToken"]


def enable_semantics(pg):
    try:
        pg.wait_for_selector("flt-semantics-placeholder", timeout=60000)
    except Exception:
        out["steps"].setdefault("warnings", []).append("no semantics placeholder")
        return
    pg.wait_for_timeout(2500)
    try:
        pg.evaluate("document.querySelector('flt-semantics-placeholder').click()")
    except Exception as e:
        out["steps"].setdefault("warnings", []).append(f"semantics click: {e!r}"[:120])
    # Debug builds compile Dart on first serve; wait for the first frame.
    try:
        pg.wait_for_function(
            "(document.body.innerText || '').length > 50", timeout=240000
        )
    except Exception:
        out["steps"].setdefault("warnings", []).append("first frame timeout")
    pg.wait_for_timeout(3000)


def textbox_labels(pg):
    # Release semantics nodes carry aria-labels without textbox roles.
    return pg.evaluate(
        "Array.from(document.querySelectorAll('[aria-label]'))"
        ".map(e=>e.getAttribute('aria-label')).filter(Boolean)"
    )


def login(pg, app):
    email, pw = CREDS[app]
    pg.goto(APPS[app] + "/signin", wait_until="domcontentloaded", timeout=60000)
    enable_semantics(pg)
    labels = textbox_labels(pg)
    out["steps"][f"{app}_fields"] = labels[:12]
    email_lab = next((l for l in labels if "@" in l), None) or next(
        (l for l in labels if "mail" in l.lower() or "email" in l.lower()),
        None,
    )
    pwd_lab = next((l for l in labels if "password" in l.lower()), None)
    assert email_lab and pwd_lab, labels
    # XPath: accessible names may embed newlines that break CSS parsing.
    pg.locator(f'//*[@aria-label="{email_lab}"]').click(force=True)
    pg.keyboard.type(email, delay=8)
    pg.locator(f'//*[@aria-label="{pwd_lab}"]').click(force=True)
    pg.keyboard.type(pw, delay=8)
    pg.keyboard.press("Enter")
    pg.wait_for_timeout(6000)
    return pg.url


def shot(pg, name):
    pg.screenshot(path=f"{EV}/shots/{name}.png")
    out["steps"].setdefault("shots", []).append(name)


def run_browser(p, browser_name, launch):
    tag = browser_name
    try:
        b = launch()
    except Exception as e:
        out["steps"][tag] = f"launch failed: {e!r}"[:200]
        return
    try:
        # --- workshop core flow + F-1024 + QA-E3 + QA-E4 ---
        pg = b.new_page(viewport={"width": 1024, "height": 768})
        errs, fails = [], []
        pg.on(
            "console",
            lambda m: errs.append(m.text[:150]) if m.type == "error" else None,
        )
        pg.on(
            "response",
            lambda r: (
                fails.append(f"{r.status} {r.url[:100]}")
                if r.status >= 400 and "sockjs" not in r.url
                else None
            ),
        )
        url = login(pg, "workshop")
        out["steps"][f"{tag}_workshop_after_login"] = url
        logged_in = "/workshop" in url
        out["steps"][f"{tag}_workshop_logged_in"] = logged_in
        shot(pg, f"{tag}_workshop_home_1024")
        if not logged_in:
            out["steps"][f"{tag}_qa_e4"] = "skipped: login did not complete"
            out["steps"][f"{tag}_qa_e3"] = "skipped: login did not complete"
            out["steps"][f"{tag}_pending_jobs"] = []
        else:
            # job detail: pick first PENDING_REVIEW job via API
            tok = login_tok(*CREDS["workshop"])
            pending = []
            try:
                s, jobs = api(
                    "GET",
                    "/api/v1/workshop/jobs?page=0&size=20&status=PENDING_REVIEW",
                    tok=tok,
                )
                if s == 200:
                    items = jobs.get("content", jobs if isinstance(jobs, list) else [])
                    pending = [(j.get("id"), j.get("reference")) for j in items][:3]
            except Exception as e:
                out["steps"][f"{tag}_pending_query"] = str(e)[:150]
            out["steps"][f"{tag}_pending_jobs"] = [r for _, r in pending]
            if pending:
                jid, jref = pending[0]
                try:
                    pg.get_by_text(jref, exact=False).first.click(
                        timeout=8000, force=True
                    )
                    pg.wait_for_timeout(4000)
                    shot(pg, f"{tag}_workshop_detail_1024")
                    # QA-E3: reject path — tap Reject, expect inline validation/dialog
                    try:
                        pg.get_by_text("Reject", exact=True).first.click(
                            timeout=8000, force=True
                        )
                        pg.wait_for_timeout(2500)
                        shot(pg, f"{tag}_workshop_reject_1024")
                        body_text = pg.evaluate("document.body.innerText.slice(0,3000)")
                        out["steps"][f"{tag}_qa_e3"] = (
                            "reject-click ok; page shows: "
                            + (
                                "reason/note prompt"
                                if any(
                                    w in body_text
                                    for w in [
                                        "Reason",
                                        "reason",
                                        "Note",
                                        "note",
                                        "required",
                                        "Required",
                                    ]
                                )
                                else "no explicit prompt visible"
                            )
                        )
                    except Exception as e:
                        out["steps"][f"{tag}_qa_e3"] = f"reject tap failed: {e!r}"[:200]
                except Exception as e:
                    out["steps"][f"{tag}_detail"] = f"open detail failed: {e!r}"[:200]
            else:
                out["steps"][f"{tag}_qa_e3"] = (
                    "skipped: no PENDING_REVIEW job; covered by approve_reject_test "
                    "(tap→inline validation, no API call) + Phase E API reject 200"
                )
            # QA-E4: sign out via the Settings tab (deterministic route to the
            # session surface), fallback to any visible sign-out affordance.
            try:
                signed_out = "signin" in pg.url
                if not signed_out:
                    try:
                        pg.get_by_text("Settings", exact=True).first.click(
                            timeout=8000, force=True
                        )
                        pg.wait_for_timeout(3000)
                    except Exception:
                        pass
                # The label can match a non-actionable semantics node first;
                # the actionable button is the last match (role=button).
                for sel in ["Sign out", "Sign Out", "Logout", "Log out"]:
                    try:
                        pg.get_by_text(sel, exact=False).last.click(
                            timeout=5000, force=True
                        )
                        pg.wait_for_timeout(3000)
                        if "signin" in pg.url:
                            signed_out = True
                            break
                    except Exception:
                        continue
                out["steps"][f"{tag}_qa_e4_signed_out"] = signed_out
                out["steps"][f"{tag}_qa_e4_url"] = pg.url
                shot(pg, f"{tag}_workshop_signedout_1024")
            except Exception as e:
                out["steps"][f"{tag}_qa_e4"] = f"signout failed: {e!r}"[:200]
        out["steps"][f"{tag}_workshop_console_errs"] = len(errs)
        out["steps"][f"{tag}_workshop_failed_req"] = fails[:8]
        pg.close()
        # --- platform flow ---
        pg = b.new_page(viewport={"width": 1024, "height": 768})
        url = login(pg, "platform")
        out["steps"][f"{tag}_platform_after_login"] = url
        out["steps"][f"{tag}_platform_logged_in"] = "/dashboard" in url
        shot(pg, f"{tag}_platform_dashboard_1024")
        # Direct route (SPA fallback serves index.html; router resolves).
        try:
            pg.goto(
                APPS["platform"] + "/configuration/translations",
                wait_until="domcontentloaded",
                timeout=60000,
            )
            enable_semantics(pg)
            pg.wait_for_timeout(3000)
            shot(pg, f"{tag}_platform_review_1024")
            out["steps"][f"{tag}_platform_review"] = "opened " + pg.url
        except Exception as e:
            out["steps"][f"{tag}_platform_review"] = f"nav failed: {e!r}"[:150]
        pg.close()
        # --- technician flow ---
        pg = b.new_page(viewport={"width": 1024, "height": 768})
        url = login(pg, "technician")
        out["steps"][f"{tag}_tech_after_login"] = url
        out["steps"][f"{tag}_tech_logged_in"] = "/jobs" in url
        shot(pg, f"{tag}_tech_jobs_1024")
        pg.close()
        out["steps"][tag] = "done"
    except Exception as e:
        out["steps"][tag] = f"flow failed: {e!r}"[:300]
    finally:
        try:
            b.close()
        except Exception:
            pass


def main():
    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        run_browser(p, "chromium", lambda: p.chromium.launch(headless=HEADLESS))
        run_browser(p, "firefox", lambda: p.firefox.launch(headless=HEADLESS))
        try:
            run_browser(p, "webkit", lambda: p.webkit.launch(headless=True))
        except Exception as e:
            out["steps"]["webkit"] = f"launch failed: {e!r}"[:200]
    json.dump(out, open(f"{EV}/headed.json", "w"), indent=2)
    print(json.dumps(out["steps"], indent=1)[:4000])
    print(("HEADED" if not HEADLESS else "HEADLESS") + " B4 PASS DONE")


main()
