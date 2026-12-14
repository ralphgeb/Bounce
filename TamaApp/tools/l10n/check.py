#!/usr/bin/env python3
"""Checks a translation (tools/l10n/<code>.tsv) against the English: unknown keys, and the
same %d / %@ / %1$@ placeholders in each line. Prints what's missing (those fall back to English)."""
import json, re, sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = json.load(open(os.path.join(HERE, "source.json")))
spec = re.compile(r'%(?:\d\$)?[@d]')
def load(code):
    out = {}
    for n, line in enumerate(open(os.path.join(HERE, code + ".tsv")), 1):
        line = line.rstrip("\n")
        if not line: continue
        k, _, v = line.partition("\t")
        out[k] = v
    return out
bad = 0
for code in sys.argv[1:]:
    t = load(code)
    for k, v in t.items():
        if k not in src: print(code, "unknown key", k); bad += 1; continue
        a, b = sorted(spec.findall(src[k][0])), sorted(spec.findall(v))
        # positional and plain forms may be mixed only if the counts match
        if len(a) != len(b) or sorted(x[-1] for x in a) != sorted(x[-1] for x in b):
            print(code, "placeholders", k, a, b); bad += 1
        if '"' in v and '\\"' not in v: print(code, "quote", k); bad += 1
    print(code, len(t), "lines;", len([k for k in src if k not in t]), "fall back to English")
sys.exit(1 if bad else 0)
