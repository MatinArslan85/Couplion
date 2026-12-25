#!/usr/bin/env python3
"""Merge {key: {lang: text}} JSON files into Localizable.xcstrings, validating printf placeholders.
Usage: tools/merge_translations.py out_1.json [out_2.json ...]"""
import json, re, sys, os, collections
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cat = os.path.join(root, "Couplion/Couplion/Localizable.xcstrings")
LANGS = ["az", "ru", "tr", "de", "fr", "es"]
ph = re.compile(r"%(?:\d+\$)?[-+ 0#]*\d*(?:\.\d+)?(?:lld|ld|d|@|f|s|u)")
def sig(s): return collections.Counter(re.sub(r"\d+\$", "", m) for m in ph.findall(s))
c = json.load(open(cat)); strings = c["strings"]
bad = 0; merged = 0
for f in sys.argv[1:]:
    for key, tr in json.load(open(f)).items():
        if key not in strings or key == "": continue
        loc = strings[key].setdefault("localizations", {})
        for lang in LANGS:
            v = tr.get(lang, "")
            if not v or sig(v) != sig(key):
                print("SKIP", lang, repr(key[:50]), "->", repr(v[:50])); bad += 1; continue
            loc[lang] = {"stringUnit": {"state": "translated", "value": v}}
        merged += 1
strings.pop("", None)
json.dump(c, open(cat, "w"), ensure_ascii=False, indent=2)
missing = [k for k, v in strings.items() if len(v.get("localizations", {})) < len(LANGS)]
print("merged", merged, "skipped", bad, "incomplete keys", len(missing))
