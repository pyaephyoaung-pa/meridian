#!/usr/bin/env python3
"""Checks the resources that the compiler can't check against the code.

  python3 tools/check_resources.py

1. The three register settings (GaugeLeft, GaugeRight, GaugeBottom) offer
   the same list, with one entry per metric: values 0 .. METRIC_COUNT-1,
   METRIC_COUNT read from source/MeridianView.mc.
2. Every translation only has string ids that the English strings have.
3. The Forerunner 255 family draws labels (the registers', and the date
   line's "NEXT" and second time zone name) with bundled bitmap fonts
   (resources-labels-*), which have only some characters: every label that
   Roboto would draw, in every language, and every character of a default
   time zone name ("UTC+5:30"), must be in those fonts. A missing glyph
   draws as nothing.

Runs in CI before the build; exits 1 with a list of problems.
"""
import glob
import os
import re
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GAUGES = ["GaugeLeft", "GaugeRight", "GaugeBottom"]
# Label* strings that are not drawn in the label fonts (none at present)
NOT_REGISTER_LABELS = set()
# Drawn in the label font besides the labels: a second time zone's offset
# when it has no name (Meridian.utcText), a time in the line under the date
# window when space is short, and "…" where a label is cut to fit
ZONE_NAME_CHARS = "UTC+-:0123456789…"


def path(*parts):
    return os.path.join(ROOT, *parts)


def metric_count():
    src = open(path("source", "MeridianView.mc"), encoding="utf-8").read()
    m = re.search(r"const\s+METRIC_COUNT\s*=\s*(\d+)\s*;", src)
    if not m:
        sys.exit("METRIC_COUNT not found in source/MeridianView.mc")
    return int(m.group(1))


def strings(file):
    return {s.get("id"): (s.text or "") for s in ET.parse(file).getroot().iter("string")}


def roboto_text(s):
    # Same test as Meridian.isRobotoText: text the face draws in Roboto (or,
    # on the Forerunner 255 family, in the bundled label fonts)
    return all(ord(c) < 0x500 or 0x1E00 <= ord(c) <= 0x1EFF or 0x2000 <= ord(c) <= 0x206F
               for c in s)


def main():
    problems = []

    # 1. Register settings
    n = metric_count()
    lists = {}
    for setting in ET.parse(path("resources", "settings", "settings.xml")).getroot().iter("setting"):
        key = setting.get("propertyKey", "").replace("@Properties.", "")
        if key in GAUGES:
            lists[key] = [(e.get("value"), (e.text or "").strip()) for e in setting.iter("listEntry")]
    for key in GAUGES:
        entries = lists.get(key)
        if entries is None:
            problems.append(f"settings.xml: no {key} setting")
            continue
        values = [v for v, _ in entries]
        if values != [str(i) for i in range(n)]:
            problems.append(f"settings.xml: {key} values are {values}, expected 0..{n - 1} (METRIC_COUNT {n})")
        if entries != lists.get(GAUGES[0]):
            problems.append(f"settings.xml: {key} list differs from {GAUGES[0]}")

    # 2. Translations
    base = strings(path("resources", "strings", "strings.xml"))
    translations = sorted(glob.glob(path("resources-*", "strings", "strings.xml")))
    for file in translations:
        extra = sorted(set(strings(file)) - set(base))
        if extra:
            problems.append(f"{os.path.relpath(file, ROOT)}: ids not in English strings: {extra}")

    # 3. Bitmap label font coverage
    fonts = sorted(glob.glob(path("resources-labels-*", "fonts", "*.fnt")))
    glyphs = {f: {int(i) for i in re.findall(r"^char id=(\d+)", open(f, encoding="utf-8").read(), re.M)}
              for f in fonts}
    if not fonts:
        problems.append("no bitmap label fonts in resources-labels-*/fonts")
    for font, have in glyphs.items():
        missing = sorted({c for c in ZONE_NAME_CHARS if ord(c) not in have})
        if missing:
            problems.append(f"{os.path.relpath(font, ROOT)}: no glyphs for {missing}, "
                            f"used by time zone names such as \"UTC+5:30\", times and cut labels")
    for file in [path("resources", "strings", "strings.xml")] + translations:
        for sid, text in strings(file).items():
            if not sid.startswith("Label") or sid in NOT_REGISTER_LABELS or not roboto_text(text):
                continue
            for font, have in glyphs.items():
                missing = sorted({c for c in text if ord(c) not in have})
                if missing:
                    problems.append(f"{os.path.relpath(file, ROOT)}: {sid} \"{text}\" uses "
                                    f"{missing}, not in {os.path.relpath(font, ROOT)}")

    for p in problems:
        print(f"::error::{p}" if os.environ.get("GITHUB_ACTIONS") else p)
    if problems:
        return 1
    print(f"Resources OK: {len(GAUGES)} register lists of {n} metrics, "
          f"{len(translations)} translations, {len(fonts)} label fonts")
    return 0


if __name__ == "__main__":
    sys.exit(main())
