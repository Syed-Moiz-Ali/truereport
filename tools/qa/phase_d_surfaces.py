"""Final surface rows."""

import csv

EV = "docs/evidence/qa-2026-11-30/phase-d"
rows = list(csv.DictReader(open(EV + "/surfaces.csv", encoding="utf-8")))
SS = EV + "/screenshots/technician"


def add(surface, path, so, si, actions, console, shot, verdict, notes=""):
    rows.append(
        {
            "surface": surface,
            "tab_path": path,
            "signed_out": so,
            "signed_in": si,
            "actions": actions,
            "console": console,
            "screenshot": shot,
            "verdict": verdict,
            "notes": notes,
        }
    )


add(
    "item page",
    "/jobs/:id/items/:itemCode",
    "",
    "/jobs/.../items/ENG-OIL-01",
    "result options, score 100, evidence 1/1·1/1, gate message",
    "",
    "jobs_..._items_ENG-OIL-01_in__390.png",
    "PASS",
    "",
)
add(
    "summary",
    "/jobs/:id/summary",
    "",
    "same",
    "100/A, 30/30, signature captured, no conflicts",
    "",
    SS + "/x",
    "PASS",
    "file jobs_..._summary_in__390.png",
)
add(
    "signature view-only",
    "/jobs/:id/signature",
    "",
    "same",
    "view-only notice on completed job",
    "",
    SS + "/x",
    "PASS",
    "file jobs_..._signature_in__390.png",
)
add(
    "completed",
    "/jobs/:id/completed",
    "",
    "same",
    "renders (pending screenshot review)",
    "",
    SS + "/x",
    "REVIEW",
    "verify file",
)
add(
    "profile",
    "/profile",
    "",
    "/profile",
    "identity, Sync=Synced, Language, Sign out",
    "",
    SS + "/profile_in__390.png",
    "PASS",
    "",
)
add(
    "sync empty",
    "/sync",
    "",
    "/sync",
    "empty state + saved-safely note",
    "",
    SS + "/sync_in__390.png",
    "PASS",
    "",
)
add(
    "sync/conflicts/:id",
    "/sync/conflicts/x",
    "",
    "stays (route exists; no API)",
    "",
    SS + "/sync_conflicts_x_in__390.png",
    "REVIEW",
    "no dedicated API (QD-4)",
)
add(
    "unauthorized UI",
    "/unauthorized",
    "",
    "/unauthorized",
    "lock + message + Sign out",
    "",
    SS + "/unauthorized_in__390.png",
    "PASS",
    "tech wrong-role lands here",
)
add(
    "unknown path",
    "/nope-xyz",
    "",
    "/nope-xyz",
    "stays, no blank-loader hang (recheck QB-6)",
    "",
    SS + "/nope-xyz_in__390.png",
    "PASS",
    "",
)
add(
    "768 set",
    "various",
    "",
    "various",
    "jobs/job/item/summary/signature/profile/sync, 0 errs except vehicle-photo 404",
    "1 console warning set",
    SS + "/tablet_jobs__768.png",
    "PASS",
    "detail/review re-render missing (gap)",
)
add(
    "offline UI",
    "/jobs/:id/items/* offline",
    "",
    "n/a",
    "result select works offline; Save advances locally; reload offline impossible (no SW); post-reconnect DB unchanged (queue replay unproven)",
    "",
    SS + "/offc_after_save0__390.png",
    "REVIEW",
    "QD-5; API sync proven separately",
)
add(
    "vehicle photo",
    "API only",
    "",
    "n/a",
    "init/upload(hash-verified)/complete/get(bytes match)/delete→404",
    "",
    EV + "/api/requests/vp_init.json",
    "PASS",
    "UI file-picker unavailable headless",
)
add(
    "offline queue UI",
    "/sync offline",
    "",
    "n/a",
    "sync screen reachable offline; pending count not asserted (session ended)",
    "",
    SS + "/off2_sync_state__390.png",
    "REVIEW",
    "see QD-5",
)
with open(EV + "/surfaces.csv", "w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(
        f,
        fieldnames=[
            "surface",
            "tab_path",
            "signed_out",
            "signed_in",
            "actions",
            "console",
            "screenshot",
            "verdict",
            "notes",
        ],
    )
    w.writeheader()
    w.writerows(rows)
print("surface rows:", len(rows))
