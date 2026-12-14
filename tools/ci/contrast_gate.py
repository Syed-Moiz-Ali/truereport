#!/usr/bin/env python3
"""FULLTEST S8: WCAG contrast gate for the colours the product actually uses.

Two jobs:
1. Every foreground/background pair the three app themes and shared widgets
   use must meet AA (>= 4.5 for body text, >= 3.0 for UI/icon/focus).
2. Tokens that are BELOW AA but currently unused by product UI must stay
   unused: if an app's lib/ starts referencing one (e.g. wiring the large
   button variant), this gate fails until the pair is fixed.

Colours are parsed from the Dart sources (design_system tokens, the platform
and workshop palettes) so the gate follows the real code, not a copy.

Usage: python tools/ci/contrast_gate.py [--root .]
Exit 1 on any used pair below its minimum or any newly-used below-AA token.
"""

import argparse
import pathlib
import re
import sys

BODY = 4.5
UI = 3.0


# ---------------------------------------------------------------- colour math


def _channels(hex8):
    value = hex8[-6:]
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16))


def _luminance(hex8):
    def channel(c8):
        c = c8 / 255.0
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = _channels(hex8)
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def contrast(foreground, background):
    l1, l2 = _luminance(foreground), _luminance(background)
    hi, lo = max(l1, l2), min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)


# ---------------------------------------------------------------- dart parsing


def _class_block(text, header):
    """Braced body of `header { ... }` (header matched as a literal prefix)."""
    start = text.index(header)
    brace = text.index("{", start)
    depth = 0
    for index in range(brace, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[brace + 1 : index]
    raise ValueError(f"unbalanced braces after {header}")


def parse_named_colors(text):
    block_re = re.compile(r"static const Color (\w+) = Color\(0x([0-9A-Fa-f]{8})\);")
    return {m.group(1): "0x" + m.group(2) for m in block_re.finditer(text)}


def parse_brand_colors(text):
    brands = {}
    for match in re.finditer(
        r"static const TrBrandColors (\w+) = TrBrandColors\(", text
    ):
        name = match.group(1)
        start = match.end()
        end = text.index(");", start)
        fields = dict(
            re.findall(r"(\w+): Color\(0x([0-9A-Fa-f]{8})\)", text[start:end])
        )
        brands[name] = fields
    return brands


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=".")
    args = parser.parse_args()
    root = pathlib.Path(args.root)

    ds_tokens_path = (
        root / "client/packages/design_system/lib/src/generated/tokens.g.dart"
    )
    ds_text = ds_tokens_path.read_text(encoding="utf-8")
    colors = parse_named_colors(
        _class_block(ds_text, "abstract final class TrColorLight")
    )
    brand = parse_brand_colors(
        _class_block(ds_text, "abstract final class TrBrandLight")
    )

    pt_path = root / "client/apps/platform_admin_app/lib/src/ui/pt_palette.dart"
    pt = parse_named_colors(pt_path.read_text(encoding="utf-8"))

    ws_path = root / "client/packages/design_system/lib/src/workshop_tokens.dart"
    ws_text = ws_path.read_text(encoding="utf-8")
    ws = {}
    for m in re.finditer(r"(\w+): const Color\(0x([0-9A-Fa-f]{8})\)", ws_text):
        ws.setdefault(m.group(1), "0x" + m.group(2))

    def ds(name):
        if name in colors:
            return colors[name]
        raise KeyError(f"design_system colour {name} not found")

    used_pairs = [
        # design_system semantic pairs (Material ColorScheme + brand)
        (ds("onSurface"), ds("surface"), "body text on surfaces", BODY),
        (ds("onSurfaceVariant"), ds("surface"), "secondary text", BODY),
        (
            ds("onSurfaceVariant"),
            ds("surfaceLow"),
            "secondary text on low surface",
            BODY,
        ),
        (ds("outline"), ds("surface"), "outline icons/borders", UI),
        (ds("onError"), ds("error"), "error button label", BODY),
        (ds("onErrorContainer"), ds("errorContainer"), "error banner text", BODY),
        (ds("onSecondary"), ds("secondary"), "secondary button label", BODY),
        (ds("onSecondaryContainer"), ds("secondaryContainer"), "chip text", BODY),
        (ds("focus"), ds("surface"), "focus ring", UI),
        (ds("onInverseSurface"), ds("inverseSurface"), "tooltip text", BODY),
        (ds("onSurface"), ds("surfaceHighest"), "text on highest surface", BODY),
        # brand fills used by AppButton / colorScheme.primary
        (
            "0xFF" + brand["deepGreenFill"]["onFill"][-6:],
            brand["deepGreenFill"]["fill"],
            "white label on deep-green (colorScheme.primary)",
            BODY,
        ),
        (
            brand["emeraldFill"]["onFill"],
            brand["emeraldFill"]["fill"],
            "ink label on emerald (default primary button)",
            BODY,
        ),
        (
            brand["emeraldFill"]["ink"],
            ds("surface"),
            "text-button label on surface",
            BODY,
        ),
        (
            brand["deepGreenFill"]["onContainer"],
            brand["deepGreenFill"]["container"],
            "text on brand container",
            BODY,
        ),
        (
            brand["emeraldFill"]["onContainer"],
            brand["emeraldFill"]["container"],
            "text on emerald container",
            BODY,
        ),
        # platform admin palette
        (pt["onAccent"], pt["accent"], "platform accent button label", BODY),
        (pt["onAccent"], pt["accentHover"], "platform accent hover label", BODY),
        (pt["ink"], pt["card"], "platform body text", BODY),
        (pt["muted"], pt["card"], "platform muted text", BODY),
        (pt["success"], pt["card"], "platform success text", BODY),
        (pt["warning"], pt["card"], "platform warning text", BODY),
        (pt["danger"], pt["card"], "platform danger text", BODY),
        (pt["info"], pt["card"], "platform info text", BODY),
        # workshop admin palette
        (ws["onAccent"], ws["accent"], "workshop accent button label", BODY),
        (ws["onAccent"], ws["accentHover"], "workshop accent hover label", BODY),
        (ws["ink"], ws["surface"], "workshop body text", BODY),
        (ws["muted"], ws["surface"], "workshop muted text", BODY),
    ]

    failures = []
    print("used pairs:")
    for fg, bg, where, minimum in used_pairs:
        ratio = contrast(fg, bg)
        ok = ratio >= minimum
        if not ok:
            failures.append(f"{where}: {fg} on {bg} = {ratio:.2f}:1 < {minimum}")
        print(f"  {'PASS' if ok else 'FAIL'} {ratio:6.2f}:1 (min {minimum}) {where}")

    # Below-AA tokens that must stay out of product UI. Guarded by searching
    # the three app lib/ trees for the token/component names.
    unused_tokens = [
        (
            "primaryLarge / largeFill",
            "0xFF059669",
            "0xFFFFFFFF",
            "AppButton(large: true) fill + white label",
            ["primaryLarge", "largeFill"],
        ),
        (
            "FigmaColors.emerald + white label",
            "0xFF10B981",
            "0xFFFFFFFF",
            "FigmaPrimaryButtonSpec.figmaExact",
            ["FigmaPrimaryButton"],
        ),
    ]
    app_libs = [
        root / "client/apps/platform_admin_app/lib",
        root / "client/apps/workshop_admin_app/lib",
        root / "client/apps/technician_app/lib",
    ]
    print("unused below-AA tokens (must stay unused in product UI):")
    for name, fg, bg, where, guards in unused_tokens:
        ratio = contrast(fg, bg)
        hits = []
        for lib in app_libs:
            for dart in lib.rglob("*.dart"):
                text = dart.read_text(encoding="utf-8", errors="replace")
                for guard in guards:
                    if guard in text:
                        hits.append(f"{dart.relative_to(root)} references {guard}")
        print(
            f"  {ratio:6.2f}:1 {name} ({where}) -> "
            f"{'UNUSED ok' if not hits else 'NOW USED'}"
        )
        failures.extend(hits)

    if failures:
        print("\ncontrast gate FAILED:", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        return 1
    print("\ncontrast gate PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
