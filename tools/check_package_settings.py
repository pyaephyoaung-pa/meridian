#!/usr/bin/env python3
"""Checks the built Store package (.iq) watch by watch.

  python3 tools/check_package_settings.py bin/Meridian.iq [--devices DIR]

The build can pass and still ship a package in which some watches get no
settings, or the wrong ones, and nothing else shows it. This reads the
package's own manifest.xml and checks each build in it (one per part number):

- its .prg and its settings file are in the package;
- the settings file is valid JSON and offers every setting in
  resources/settings/settings.xml (Garmin Connect builds the settings page
  from it);
- on MIP screens it also offers the "Wrist down" group
  (resources-mip/settings/settings.xml), on AMOLED screens the "Always-on"
  group (resources-amoled/settings/settings.xml), and neither the other's;
- builds for Connect IQ 6.0.3 or newer have the watch face editor code
  (MeridianDelegate.onWatchFaceConfigEdited) and older ones don't, so a
  watch missing from the editor list in monkey.jungle fails here: without
  it, those watches offer no way to change the settings on the watch;
- every watch in manifest.xml has all its part numbers in the package.

The last three need the SDK's device files (screen type and part numbers);
without --devices the usual folders are tried, and if none exists those
checks are skipped with a note.

The .iq is a ZIP file before SDK 9.3 and a 7-Zip file since; the latter is
unpacked with bsdtar or 7z, whichever is installed.

Exits 1 with a list of problems.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IQ = "{http://www.garmin.com/xml/connectiq}"
EDITOR_MIN_CIQ = (6, 0, 3)
EDITOR_SYMBOL = "onWatchFaceConfigEdited"
GROUP_NAMES = {"mip": "Wrist down", "amoled": "Always-on"}
DEVICE_DIRS = [
    "~/Library/Application Support/Garmin/ConnectIQ/Devices",  # macOS
    "~/.Garmin/ConnectIQ/Devices",                             # Linux
]


def setting_keys(path):
    """The property keys of the settings in a settings.xml."""
    keys = []
    for s in ET.parse(path).getroot().iter("setting"):
        m = re.match(r"@Properties\.(\w+)$", s.get("propertyKey", ""))
        if m:
            keys.append(m.group(1))
    return keys


def json_keys(node):
    """Every "key" in a compiled settings file, at any depth."""
    if isinstance(node, dict):
        found = []
        if isinstance(node.get("key"), str):
            found.append(node["key"])
        for v in node.values():
            found += json_keys(v)
        return found
    if isinstance(node, list):
        return [k for v in node for k in json_keys(v)]
    return []


def version(text):
    return tuple(int(p) for p in re.findall(r"\d+", text or "")[:3])


def unpack(package, dest):
    if zipfile.is_zipfile(package):
        with zipfile.ZipFile(package) as z:
            z.extractall(dest)
        return "zip"
    tools = [
        ("bsdtar", ["bsdtar", "-xf", package, "-C", dest]),
        ("7z", ["7z", "x", "-y", "-o" + dest, package]),
        ("7zz", ["7zz", "x", "-y", "-o" + dest, package]),
    ]
    for name, cmd in tools:
        if shutil.which(name):
            r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if r.returncode != 0:
                sys.exit("%s could not unpack %s:\n%s"
                         % (name, package, r.stdout.decode("utf-8", "replace")))
            return "7z (%s)" % name
    sys.exit("%s is not a ZIP file, and neither bsdtar nor 7z is installed to "
             "unpack it (7-Zip packages come from SDK 9.3 and later)" % package)


def find_devices(arg):
    if arg:
        if not os.path.isdir(arg):
            sys.exit("--devices: no such folder: %s" % arg)
        return arg
    for d in DEVICE_DIRS:
        d = os.path.expanduser(d)
        if os.path.isdir(d):
            return d
    return None


def read_devices(folder, ids):
    """Device id -> (display type, part numbers), for the watches in ids."""
    devices = {}
    for i in ids:
        path = os.path.join(folder, i, "compiler.json")
        if os.path.isfile(path):
            with open(path, encoding="utf-8") as f:
                j = json.load(f)
            devices[i] = (j.get("displayType", ""),
                          [p["number"] for p in j.get("partNumbers", [])])
    return devices


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("package", help="the .iq file, or a folder it was unpacked to")
    ap.add_argument("--devices", help="the SDK's Devices folder")
    args = ap.parse_args()

    base_keys = setting_keys(os.path.join(ROOT, "resources", "settings", "settings.xml"))
    mip_keys = setting_keys(os.path.join(ROOT, "resources-mip", "settings", "settings.xml"))
    amoled_keys = setting_keys(os.path.join(ROOT, "resources-amoled", "settings", "settings.xml"))
    watch_ids = [p.get("id") for p in
                 ET.parse(os.path.join(ROOT, "manifest.xml")).getroot().iter(IQ + "product")]

    tmp = None
    if os.path.isdir(args.package):
        pkg, kind = args.package, "folder"
    else:
        tmp = tempfile.mkdtemp(prefix="meridian-iq-")
        pkg, kind = tmp, unpack(args.package, tmp)
    try:
        problems, notes, summary = check(pkg, base_keys, {"mip": mip_keys, "amoled": amoled_keys},
                                         watch_ids, find_devices(args.devices))
    finally:
        if tmp:
            shutil.rmtree(tmp, ignore_errors=True)

    print("%s (%s)" % (args.package, kind))
    for line in summary:
        print("  " + line)
    for n in notes:
        print("Note: " + n)
        if os.environ.get("GITHUB_ACTIONS"):
            print("::warning::" + n)
    if problems:
        print("\nProblems:")
        for p in problems:
            print("  " + p)
            if os.environ.get("GITHUB_ACTIONS"):
                print("::error::" + p)
        sys.exit(1)
    print("Package OK")


def check(pkg, base_keys, screen_keys, watch_ids, device_dir):
    """screen_keys: display type -> the keys of its own settings group."""
    problems, notes, summary = [], [], []
    manifest = os.path.join(pkg, "manifest.xml")
    if not os.path.isfile(manifest):
        return ["no manifest.xml in the package"], notes, summary
    products = list(ET.parse(manifest).getroot().iter(IQ + "product"))
    if not products:
        return ["the package's manifest.xml lists no builds"], notes, summary

    devices = {}
    if device_dir:
        devices = read_devices(device_dir, watch_ids)
        missing = [i for i in watch_ids if i not in devices]
        if missing:
            problems.append("no device files in %s for %s"
                            % (device_dir, ", ".join(missing)))
    else:
        notes.append("no device files found (pass --devices): skipped the "
                     "screen type and part number checks")
    screen = {}                       # part number -> "amoled" / "mip" / ...
    for i, (display, parts) in devices.items():
        for p in parts:
            screen[p] = display

    built = set()
    have_debug = 0
    group_builds = {d: 0 for d in screen_keys}
    editor_builds = 0
    for prod in products:
        part = prod.get("partNumber")
        built.add(part)
        ciq = prod.get("connectIqVersion")
        if devices and part not in screen:
            problems.append("%s: not a part number of any watch in manifest.xml" % part)
        for attr, what in (("filename", ".prg"), ("settings", "settings")):
            f = prod.get(attr)
            if not f or not os.path.isfile(os.path.join(pkg, f)):
                problems.append("%s: no %s file (%s)" % (part, what, f))
        sfile = prod.get("settings")
        if sfile and os.path.isfile(os.path.join(pkg, sfile)):
            with open(os.path.join(pkg, sfile), encoding="utf-8") as f:
                text = f.read()
            try:
                keys = set(json_keys(json.loads(text)))
            except ValueError as e:
                problems.append("%s: settings file is not valid JSON (%s)" % (part, e))
                keys = None
            if keys is not None:
                lacking = [k for k in base_keys if k not in keys]
                if lacking:
                    problems.append("%s: settings lack %s" % (part, ", ".join(lacking)))
                display = screen.get(part)
                for d, own in screen_keys.items():
                    has = all(k in keys for k in own)
                    group_builds[d] += has
                    if display == d and not has:
                        problems.append("%s (%s): settings lack its %s group (%s)"
                                        % (part, d, GROUP_NAMES[d], ", ".join(own)))
                    elif display and display != d and any(k in keys for k in own):
                        problems.append("%s (%s): settings have the %s-only %s group"
                                        % (part, display, d, GROUP_NAMES[d]))

        debug = os.path.join(pkg, os.path.dirname(prod.get("filename") or ""), "debug.xml")
        if os.path.isfile(debug):
            have_debug += 1
            with open(debug, encoding="utf-8", errors="replace") as f:
                has_editor = ('"%s"' % EDITOR_SYMBOL) in f.read()
            editor_builds += has_editor
            wants_editor = version(ciq) >= EDITOR_MIN_CIQ
            if wants_editor and not has_editor:
                problems.append("%s (Connect IQ %s): no watch face editor code; add the "
                                "watch to the editor list in monkey.jungle" % (part, ciq))
            elif has_editor and not wants_editor:
                problems.append("%s (Connect IQ %s): has watch face editor code, which "
                                "needs 6.0.3" % (part, ciq))

    if have_debug == 0:
        notes.append("no debug.xml in the package: skipped the watch face editor check")
    elif have_debug < len(products):
        problems.append("debug.xml in only %d of %d builds" % (have_debug, len(products)))

    for i, (display, parts) in sorted(devices.items()):
        lacking = [p for p in parts if p not in built]
        if lacking:
            problems.append("%s: part numbers not in the package: %s"
                            % (i, ", ".join(lacking)))

    summary.append("%d builds%s, each with %d settings: %s"
                   % (len(products),
                      " for %d watches" % len(devices) if devices else "",
                      len(base_keys), ", ".join(base_keys)))
    for d, own in screen_keys.items():
        screens = sum(1 for p in built if screen.get(p) == d)
        summary.append("%s group (%s): %d builds%s"
                       % (GROUP_NAMES[d], ", ".join(own), group_builds[d],
                          "; %d have %s screens" % (screens, d) if devices else ""))
    if have_debug:
        summary.append("watch face editor: %d builds (Connect IQ %s and newer)"
                       % (editor_builds, ".".join(map(str, EDITOR_MIN_CIQ))))
    return problems, notes, summary


if __name__ == "__main__":
    main()
