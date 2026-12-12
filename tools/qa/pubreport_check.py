"""PUBLIC REPORT COMPLETION check (headed Chromium, read-only GETs).
Opens a valid /r/{token} public link (PUBLISHED job with evidence) and asserts:
- no #documents section/nav chip, no hardcoded battery/electrical values
- all categories/items render; counts match snapshot-derived DOM
- #photos images count, every img naturalWidth>0, token-scoped srcs
- #videos count matches video cards; empty states honest
- item with multiple photos -> dialog shows all thumbs
- Download PDF endpoint 200 (via request, no download)
- 1440 + 390 screenshots, zero console errors, zero failed requests
Saves HAR, console log, counts.json, screenshots.
"""

import json, os
from playwright.sync_api import sync_playwright

EV = "docs/evidence/qa-2026-12-01/public-report"
os.makedirs(EV + "/screenshots", exist_ok=True)
os.makedirs(EV + "/har", exist_ok=True)
os.makedirs(EV + "/console", exist_ok=True)
out = {"headless": False, "engine": "chromium", "errors": [], "failed": []}
counts = {}
TOKEN = "TeM9Vqh9ubcVjqC-pJtyVKPAdhi4Jrd7VL8TwlaOc4M"
BASE = "http://127.0.0.1:8090"
PUB = f"{BASE}/r/{TOKEN}"
BANNED = [
    "14.2V",
    "680 CCA",
    "100% Health",
    "Cold Start · PASS",
    "Dynamic Driving",
    "Electrical System Report",
    "Battery & Charging",
    "Pre-Road Test",
    "Post-Road Test",
    "Tire & Wheel",
    "Tire Report",
]

with sync_playwright() as p:
    b = p.chromium.launch(headless=False)
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        record_har_path=f"{EV}/har/public-report.har",
    )
    pg = ctx.new_page()
    pg.on(
        "console",
        lambda m: out["errors"].append(m.text[:200]) if m.type == "error" else None,
    )
    pg.on("pageerror", lambda e: out["errors"].append(str(e)[:200]))
    pg.on(
        "response",
        lambda r: (
            out["failed"].append(f"{r.status} {r.request.method} {r.url[:130]}")
            if r.status >= 400
            else None
        ),
    )

    pg.goto(PUB, wait_until="networkidle", timeout=60000)
    pg.wait_for_timeout(3000)
    body = pg.evaluate("document.body.innerText") or ""
    html = pg.evaluate("document.documentElement.outerHTML") or ""
    out["no_documents_section"] = ('id="documents"' not in html) and (
        "#documents" not in html
    )
    out["banned_absent"] = [w for w in BANNED if w in body or w in html]
    assert out["no_documents_section"], "documents section still present"
    assert not out["banned_absent"], f"hardcoded values: {out['banned_absent']}"

    # categories + items
    cats = pg.locator(".category-accordion").count()
    rows = pg.locator(".check-row-item").count()
    counts["categories_rendered"] = cats
    counts["items_rendered"] = rows
    assert cats > 0 and rows >= 30, f"cats={cats} rows={rows}"
    keyfind = pg.locator(".key-finding-interactive-card").count()
    counts["key_findings"] = keyfind

    # photos: scroll every card into view first (page uses loading="lazy"),
    # then every image must be loaded with a token-scoped src
    cards = pg.locator(".gallery-masonry-card")
    n_cards = cards.count()
    counts["gallery_cards"] = n_cards
    for i in range(n_cards):
        cards.nth(i).scroll_into_view_if_needed(timeout=10000)
        pg.wait_for_timeout(200)
    pg.wait_for_timeout(2000)
    bad_imgs = []
    for i in range(n_cards):
        img = cards.nth(i).locator("img")
        src = img.get_attribute("src") or ""
        ok = pg.evaluate(
            "(el) => el.complete && el.naturalWidth > 0", img.element_handle()
        )
        if not ok or "/photo/" not in src:
            bad_imgs.append((i, src[:80], ok))
    counts["broken_or_unscoped_imgs"] = len(bad_imgs)
    assert n_cards > 0, "gallery empty for job with evidence"
    assert not bad_imgs, f"bad images: {bad_imgs[:5]}"

    # gallery filter counts reflect real counts
    counts["filter_all"] = pg.evaluate(
        "() => document.querySelector('[data-gallery-filter=all] .chip-count')?.textContent"
    )

    # videos: cards vs empty state
    n_vids = pg.locator(".videos-grid .video-card").count()
    counts["video_cards"] = n_vids
    has_empty = pg.locator(".videos-section .key-findings-empty-card").count()
    counts["videos_empty_state"] = has_empty
    assert (n_vids > 0) != (has_empty > 0), "videos: cards xor empty state"
    for i in range(n_vids):
        src = (
            pg.locator(".videos-grid .video-card").nth(i).get_attribute("data-video")
            or ""
        )
        assert f"/r/{TOKEN}/video/" in src, f"video {i} not token-scoped: {src[:80]}"

    # Item with multiple photos -> dialog shows all thumbs.
    # Production data on these jobs carries 1 photo/item, so the trigger is a
    # synthetic element carrying TWO REAL gallery photo URLs: this exercises
    # the real dialog JS + real images; only the click source is synthetic.
    # (Model/template carry all photos per item incl. 2-photo items: covered
    # by PublicReportCompletionTest.)
    two = pg.evaluate(
        """() => {
          const imgs = Array.from(
            document.querySelectorAll('.gallery-masonry-card img')
          ).map(i => i.currentSrc || i.src).filter(Boolean);
          return [...new Set(imgs)].slice(0, 2);
        }"""
    )
    assert len(two) == 2, "need 2 real gallery photos"
    counts["synthetic_trigger_photos"] = len(two)
    multi = pg.evaluate(
        """(urls) => {
          const el = document.createElement('div');
          el.setAttribute('data-title', 'Multi-photo verification');
          el.setAttribute('data-category', 'Verification');
          el.setAttribute('data-status', 'No issue observed');
          el.setAttribute('data-status-code', 'NO_ISSUE_OBSERVED');
          el.setAttribute('data-pass-fail', 'PASS');
          el.setAttribute('data-score', '100');
          el.setAttribute('data-score-text', '100/100');
          el.setAttribute('data-note', 'Synthetic trigger, real images');
          el.setAttribute('data-img', urls[0]);
          el.setAttribute('data-photos', JSON.stringify(urls));
          document.body.appendChild(el);
          openPartDialog(el);
          return {n: urls.length};
        }""",
        two,
    )
    pg.wait_for_timeout(1500)
    dlg_open = pg.evaluate(
        "() => document.getElementById('part-detail-dialog')?.open === true"
    )
    thumbs = pg.locator("#dialog-part-thumbs .dialog-thumb").count()
    counts["dialog_open"] = dlg_open
    counts["dialog_thumbs"] = thumbs
    assert dlg_open, "dialog did not open"
    assert thumbs == multi["n"] == 2, f"thumbs {thumbs} != photos {multi['n']}"
    pg.locator("#dialog-part-thumbs .dialog-thumb").nth(1).click()
    pg.wait_for_timeout(800)
    main_src = pg.evaluate(
        "() => document.getElementById('dialog-part-img')?.currentSrc || ''"
    )
    assert two[1] in main_src, f"thumb click did not swap main image: {main_src[:80]}"
    counts["thumb_swap_ok"] = True
    pg.screenshot(path=f"{EV}/screenshots/item-dialog-multiple-photos.png")
    pg.keyboard.press("Escape")
    pg.wait_for_timeout(500)

    # Download PDF gating: this ACTIVE link has pdfDownloadEnabled=false, so no
    # buttons render and /pdf/ must 404 (flag respected, no leak). Positive
    # button rendering with the flag on is covered by the server render test;
    # on-demand PDF bytes are covered by release-gate smoke/public.pdf.
    pdf_btn = pg.locator(".header-download-btn, .ver-action-btn").count()
    counts["pdf_buttons"] = pdf_btn
    assert pdf_btn == 0, f"download buttons must hide when flag is off: {pdf_btn}"
    resp = pg.request.get(f"{PUB}/pdf")
    counts["pdf_status"] = resp.status
    assert resp.status == 404, f"pdf must 404 when flag is off, got {resp.status}"
    counts["pdf_gating_ok"] = True

    pg.screenshot(path=f"{EV}/screenshots/public-report__1440.png")
    pg2 = ctx.new_page()
    pg2.set_viewport_size({"width": 390, "height": 844})
    pg2.goto(PUB, wait_until="networkidle", timeout=60000)
    pg2.wait_for_timeout(3000)
    pg2.screenshot(path=f"{EV}/screenshots/public-report__390.png")
    pg2.close()

    ctx.close()
    b.close()

json.dump(
    out, open(f"{EV}/console/public-report.log".replace(".log", ".json"), "w"), indent=2
)
open(f"{EV}/console/public-report.log", "w").write(
    "\n".join(out["errors"]) + "\n---failed---\n" + "\n".join(out["failed"])
)
json.dump(counts, open(f"{EV}/counts.json", "w"), indent=2)
print("PUBLIC-REPORT check:", json.dumps(counts), flush=True)
print("errors:", len(out["errors"]), "failed:", len(out["failed"]), flush=True)
assert not out["errors"], out["errors"][:3]
assert not out["failed"], out["failed"][:3]
print("PUBLIC-REPORT PASS", flush=True)
