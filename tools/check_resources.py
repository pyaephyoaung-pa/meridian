#!/usr/bin/env python3
"""Checks the resources that the compiler can't check against the code.

  python3 tools/check_resources.py

1. The three register settings (GaugeLeft, GaugeRight, GaugeBottom) offer
   the same list, with one entry per metric: values 0 .. METRIC_COUNT-1,
   METRIC_COUNT read from source/MeridianView.mc.
2. Every translation has exactly the string ids the English strings have:
   none the English lacks, and none missing (a missing one silently shows
   in English, as the watch face editor's style names did in 1.8.1).
3. The Forerunner 255 family draws labels (the registers', and the date
   line's "NEXT" and second time zone name) with bundled bitmap fonts
   (resources-labels-*), which have only some characters: every label that
   Roboto would draw, in every language, and every character of a default
   time zone name ("UTC+5:30", or a city's code such as "NYC"), must be in
   those fonts. A missing glyph draws as nothing.
4. The on-watch Customize menu (source/MeridianSettings.mc) offers the
   same choices as settings.xml: each list's labels in the same order,
   ZONE_OFFSETS equal to the ZoneOffset values, and an item for every
   setting except the ones that need typing (alphaNumeric).
5. The second time zone's city tables in source/MeridianView.mc
   (CITY_CODES, CITY_STD, CITY_DST) have one entry per city, and the
   ZoneCity setting one more (the fixed offset first): the setting's value
   i + 1 is city i. Codes are 1-5 characters, like a zone name.
6. Garmin's watch face editor (resources/configs/watchface.xml) offers the
   accent colors of the AccentColor list, with the same labels in the same
   order and the colors in MeridianEditor.COLORS, and styles 1-4, which
   MeridianEditor.mc maps to the seconds hand and status icons. Data 1-3
   (the gauges) each offer every metric with a complication of its own, in
   Meridian.COMPLICATIONS order, with that gauge's default metric marked default.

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


def const_list(name, file="MeridianView.mc"):
    """The items of a const array in a source file, as text."""
    src = open(path("source", file), encoding="utf-8").read()
    m = re.search(r"const\s+%s\s*=\s*\[(.*?)\];" % name, src, re.S)
    if not m:
        sys.exit(f"{name} not found in source/{file}")
    return [i.strip().strip('"') for i in m.group(1).split(",") if i.strip()]


def strings(file):
    return {s.get("id"): (s.text or "") for s in ET.parse(file).getroot().iter("string")}


def roboto_text(s):
    # Same test as Meridian.isRobotoText: text the face draws in Roboto (or,
    # on the Forerunner 255 family, in the bundled label fonts)
    return all(ord(c) < 0x500 or 0x1E00 <= ord(c) <= 0x1EFF or 0x2000 <= ord(c) <= 0x206F
               for c in s)


def check_watch_menu(problems):
    """Item 4: the on-watch menu against settings.xml (and resources-mip, resources-amoled)."""
    src = open(path("source", "MeridianSettings.mc"), encoding="utf-8").read()
    files = [path("resources", "settings", "settings.xml")] + \
        sorted(glob.glob(path("resources-*", "settings", "settings.xml")))
    settings = {}
    for f in files:
        for s in ET.parse(f).getroot().iter("setting"):
            key = s.get("propertyKey", "").replace("@Properties.", "")
            conf = s.find("settingConfig")
            entries = [(int(e.get("value")), (e.text or "").strip().replace("@Strings.", ""))
                       for e in s.iter("listEntry")]
            settings[key] = (conf.get("type") if conf is not None else "", entries)
    lists = {m.group(1): re.findall(r"Rez\.Strings\.(\w+)", m.group(2))
             for m in re.finditer(r"// settings\.xml: (\w+)\s*\n\s*function \w+\(\)[^{]*\{\s*return \[(.*?)\]",
                                  src, re.S)}
    for key, labels in lists.items():
        if key not in settings:
            problems.append(f"MeridianSettings.mc: list for {key}, which settings.xml doesn't have")
            continue
        want = [label for _, label in settings[key][1]]
        if labels != want:
            problems.append(f"MeridianSettings.mc: {key} labels {labels} differ from settings.xml {want}")
        values = [v for v, _ in settings[key][1]]
        if key == "ZoneOffset":
            m = re.search(r"const ZONE_OFFSETS = \[(.*?)\];", src, re.S)
            have = [int(v) for v in re.findall(r"-?\d+", m.group(1))] if m else None
            if have != values:
                problems.append(f"MeridianSettings.mc: ZONE_OFFSETS {have} differ from settings.xml {values}")
        elif values != list(range(len(values))):
            problems.append(f"settings.xml: {key} values {values} are not 0..{len(values) - 1}, "
                            f"which the on-watch menu assumes")
    for key, (kind, _) in settings.items():
        if kind == "alphaNumeric":
            continue
        if f'"{key}"' not in src:
            problems.append(f"MeridianSettings.mc: no on-watch item for setting {key}")
    if "GaugeLeft" not in lists or "AccentColor" not in lists or "DateSlot" not in lists \
            or "ZoneOffset" not in lists:
        problems.append("MeridianSettings.mc: missing one of the marked lists "
                        "(AccentColor, GaugeLeft, DateSlot, ZoneOffset)")
    return len(settings)


def check_editor(problems):
    """Item 6: watchface.xml against settings.xml and MeridianEditor.mc."""
    src = open(path("source", "MeridianEditor.mc"), encoding="utf-8").read()
    conf = ET.parse(path("resources", "configs", "watchface.xml")).getroot().find("watchface-config")
    if conf is None:
        problems.append("watchface.xml: no watchface-config")
        return
    styles = [int(s.get("id")) for s in conf.iter("style")]
    if styles != [1, 2, 3, 4]:
        problems.append(f"watchface.xml: style ids {styles}, MeridianEditor.mc expects [1, 2, 3, 4]")
    accents = conf.find("accentColors")
    colors = [(c.get("label", "").replace("@Strings.", ""), int((c.text or "0").strip(), 16))
              for c in (accents.iter("color") if accents is not None else [])]
    want = None
    for s in ET.parse(path("resources", "settings", "settings.xml")).getroot().iter("setting"):
        if s.get("propertyKey") == "@Properties.AccentColor":
            want = [(e.text or "").strip().replace("@Strings.", "") for e in s.iter("listEntry")]
    if [label for label, _ in colors] != want:
        problems.append(f"watchface.xml: accent labels {[l for l, _ in colors]} differ from AccentColor {want}")
    m = re.search(r"const COLORS = \[(.*?)\];", src, re.S)
    have = [int(v, 16) for v in re.findall(r"0x[0-9A-Fa-f]+", m.group(1))] if m else None
    if have != [c for _, c in colors]:
        problems.append("MeridianEditor.mc: COLORS differ from the accent colors in watchface.xml")
    view = open(path("source", "MeridianView.mc"), encoding="utf-8").read()
    body = re.sub(r"//.*", "", re.search(r"const COMPLICATIONS = \[(.*?)\]", view, re.S).group(1))
    metrics = ["COMPLICATION_TYPE_SLEEP_SCORE" if i.strip().startswith("42") else i.strip().split(".")[-1]
               for i in body.split(",")]
    offered = [t for i, t in enumerate(metrics) if t != "null" and metrics.index(t) == i]
    defaults = [metrics[int(i)] for i in const_list("SLOT_DEFAULTS")]
    gauges = {c.get("id"): [((t.text or "").strip().split(".")[-1], t.get("default") == "true")
                            for t in c.iter("type")] for c in conf.iter("complication")}
    if sorted(gauges) != ["1", "2", "3"]:
        problems.append(f"watchface.xml: data ids {sorted(gauges)}, MeridianEditor.mc expects 1, 2, 3")
    style = [s.get("id") for s in conf.iter("style") if s.get("default") == "true"]
    color = [i for i, c in enumerate(conf.find(".//accentColors")) if c.get("default") == "true"]
    if [str(i) for i in color] + style + const_list("SLOT_DEFAULTS") != const_list("DEFAULTS", "MeridianEditor.mc"):
        problems.append("MeridianEditor.mc: DEFAULTS differ from the defaults in watchface.xml")
    for i, default in enumerate(defaults):
        types = gauges.get(str(i + 1), [])
        if [t for t, _ in types] != offered:
            problems.append(f"watchface.xml: data {i + 1} types differ from Meridian.COMPLICATIONS")
        if [t for t, d in types if d] != [default]:
            problems.append(f"watchface.xml: data {i + 1} default is not {default}")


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
        have = set(strings(file))
        extra = sorted(have - set(base))
        if extra:
            problems.append(f"{os.path.relpath(file, ROOT)}: ids not in English strings: {extra}")
        missing = [sid for sid in base if sid not in have]
        if missing:
            problems.append(f"{os.path.relpath(file, ROOT)}: not translated: {missing}")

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
        missing = sorted({c for code in const_list("CITY_CODES") for c in code if ord(c) not in have})
        if missing:
            problems.append(f"{os.path.relpath(font, ROOT)}: no glyphs for {missing}, "
                            f"used by the city codes in CITY_CODES")
    for file in [path("resources", "strings", "strings.xml")] + translations:
        for sid, text in strings(file).items():
            if not sid.startswith("Label") or sid in NOT_REGISTER_LABELS or not roboto_text(text):
                continue
            for font, have in glyphs.items():
                missing = sorted({c for c in text if ord(c) not in have})
                if missing:
                    problems.append(f"{os.path.relpath(file, ROOT)}: {sid} \"{text}\" uses "
                                    f"{missing}, not in {os.path.relpath(font, ROOT)}")

    # 4. On-watch Customize menu
    menu_settings = check_watch_menu(problems)

    # 5. Second time zone cities
    codes = const_list("CITY_CODES")
    for name in ("CITY_STD", "CITY_DST"):
        if len(const_list(name)) != len(codes):
            problems.append(f"MeridianView.mc: {name} has {len(const_list(name))} entries, "
                            f"CITY_CODES {len(codes)}")
    bad = [c for c in codes if not 1 <= len(c) <= 5]
    if bad:
        problems.append(f"MeridianView.mc: city codes {bad} are not 1-5 characters")
    for setting in ET.parse(path("resources", "settings", "settings.xml")).getroot().iter("setting"):
        if setting.get("propertyKey") == "@Properties.ZoneCity":
            n_entries = len(list(setting.iter("listEntry")))
            if n_entries != len(codes) + 1:
                problems.append(f"settings.xml: ZoneCity has {n_entries} entries, "
                                f"expected {len(codes) + 1} (the fixed offset and {len(codes)} cities)")
            break
    else:
        problems.append("settings.xml: no ZoneCity setting")
    check_editor(problems)

    for p in problems:
        print(f"::error::{p}" if os.environ.get("GITHUB_ACTIONS") else p)
    if problems:
        return 1
    print(f"Resources OK: {len(GAUGES)} register lists of {n} metrics, "
          f"{len(translations)} translations, {len(fonts)} label fonts, "
          f"on-watch menu for {menu_settings} settings, {len(codes)} cities, watch face editor")
    return 0


if __name__ == "__main__":
    sys.exit(main())
