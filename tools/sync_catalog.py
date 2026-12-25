#!/usr/bin/env python3
"""Merge localizable keys into Couplion/Couplion/Localizable.xcstrings (keeps existing translations).
Sources: (1) compiler-extracted SwiftUI keys from a build's *.stringsdata, (2) L("...") calls in Swift sources.
Usage: tools/sync_catalog.py <DerivedData dir> [catalog path]"""
import json, glob, sys, re, os, collections
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
dd = sys.argv[1]
cat = sys.argv[2] if len(sys.argv) > 2 else os.path.join(root, "Couplion/Couplion/Localizable.xcstrings")
keys = collections.OrderedDict()
for f in sorted(glob.glob(dd + "/**/*.stringsdata", recursive=True)):
    for t, items in json.load(open(f)).get("tables", {}).items():
        if t == "Localizable":
            for i in items: keys.setdefault(i["key"], None)
lit = re.compile(r'\bL\(\s*"((?:[^"\\]|\\.)*)"')
for f in glob.glob(os.path.join(root, "Couplion/Couplion/**/*.swift"), recursive=True):
    for m in lit.finditer(open(f, encoding="utf8").read()):
        k = json.loads('"' + m.group(1).replace("\\(", "\\\\(") + '"') if "\\" in m.group(1) else m.group(1)
        keys.setdefault(k, None)
c = json.load(open(cat)); s = c["strings"]; new = 0
for k in keys:
    if k not in s: s[k] = {"extractionState": "manual", "localizations": {}}; new += 1
c["strings"] = dict(sorted(s.items()))
json.dump(c, open(cat, "w"), ensure_ascii=False, indent=2)
print("keys", len(c["strings"]), "new", new)
