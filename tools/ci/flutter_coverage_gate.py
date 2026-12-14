#!/usr/bin/env python3
"""FULLTEST F1.2/F1.3: per-app Flutter lib/ line-coverage gate.

Parses each app's coverage/lcov.info (SF entries under lib/ only, which is
how the AUDIT.2 baselines were computed) and fails when an app drops below
its ratchet floor. Floors start just below the measured baselines and are
raised per wave toward the S4 target of 85% (see docs/qa/fulltest/PLAN.md).

Usage: python tools/ci/flutter_coverage_gate.py [--root DIR]
Exit 1 when any app is below its floor. When GITHUB_STEP_SUMMARY is set,
a markdown table is appended to it (CI dashboard, F1.3).
"""

import argparse
import os
import pathlib
import sys

# Ratchet floors (percent of lib/ lines). Raise only, per COVERAGE.md.
FLOORS = {
    "technician_app": 85.0,
    "workshop_admin_app": 86.0,
    "platform_admin_app": 85.0,
}
TARGET = 85.0


def app_coverage(lcov_path: pathlib.Path) -> float:
    total = 0
    hit = 0
    current_is_lib = False
    for line in lcov_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.startswith("SF:"):
            path = line[3:].strip().replace("\\", "/")
            current_is_lib = "/lib/" in path or path.startswith("lib/")
        elif line.startswith("DA:") and current_is_lib:
            total += 1
            try:
                if int(line.split(",")[1].strip()) > 0:
                    hit += 1
            except (IndexError, ValueError):
                pass
    return (100.0 * hit / total) if total else 0.0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default="client/apps")
    args = parser.parse_args()
    root = pathlib.Path(args.root)
    rows = []
    failed = False
    for app, floor in FLOORS.items():
        lcov = root / app / "coverage" / "lcov.info"
        if not lcov.exists():
            print(f"MISSING {app}: {lcov} (run flutter test --coverage first)")
            failed = True
            continue
        pct = app_coverage(lcov)
        ok = pct >= floor
        failed = failed or not ok
        rows.append((app, pct, floor, ok))
        print(
            f"{app}: {pct:.1f}% lib coverage (floor {floor:.1f}%, target {TARGET:.0f}%) "
            f"{'OK' if ok else 'BELOW FLOOR'}"
        )
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary and rows:
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write("\n### Flutter lib coverage (FULLTEST gate)\n\n")
            fh.write(
                "| App | Coverage | Floor | Target | Gate |\n|---|---|---|---|---|\n"
            )
            for app, pct, floor, ok in rows:
                fh.write(
                    f"| {app} | {pct:.1f}% | {floor:.1f}% | {TARGET:.0f}% | "
                    f"{'PASS' if ok else 'FAIL'} |\n"
                )
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
