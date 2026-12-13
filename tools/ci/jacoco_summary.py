#!/usr/bin/env python3
"""FULLTEST F1.3: bundle line/branch coverage from server/target/site/jacoco/jacoco.xml.

Prints the ratios and appends a markdown row to $GITHUB_STEP_SUMMARY when
set (CI dashboard). Exit code is informational only — the JaCoCo `check`
execution in pom.xml is the actual gate.
"""

import os
import pathlib
import sys
import xml.etree.ElementTree as ET


def pct(missed: int, covered: int) -> float:
    total = missed + covered
    return 100.0 * covered / total if total else 100.0


def main() -> int:
    path = pathlib.Path(
        sys.argv[1] if len(sys.argv) > 1 else "server/target/site/jacoco/jacoco.xml"
    )
    if not path.exists():
        print(f"jacoco.xml not found at {path}; skipping summary")
        return 0
    root = ET.parse(path).getroot()
    counters = {
        c.get("type"): (int(c.get("missed")), int(c.get("covered")))
        for c in root.findall("counter")
    }
    line = pct(*counters.get("LINE", (0, 0)))
    branch = pct(*counters.get("BRANCH", (0, 0)))
    print(f"server bundle coverage: line {line:.1f}% branch {branch:.1f}%")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as fh:
            fh.write(
                f"\n### Server coverage (JaCoCo)\n\n"
                f"| Line | Branch | Gate (pom check) |\n|---|---|---|\n"
                f"| {line:.1f}% | {branch:.1f}% | line ≥45% / branch ≥30% (ratchet, F1) |\n"
            )
    return 0


if __name__ == "__main__":
    sys.exit(main())
