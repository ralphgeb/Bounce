#!/usr/bin/env python3
"""Turns tools/l10n/<code>.tsv into Resources/l10n/<lproj>.lproj/Localizable.strings (read by L.t
and the widget) and InfoPlist.strings (the permission prompts). English and Japanese stay in
Sources/Core/L10n.swift. Run after changing a translation:  python3 tools/l10n/build.py"""
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "Resources", "l10n")
# tsv name -> lproj folder (Apple's language codes)
LANGS = {"es": "es", "fr": "fr", "de": "de", "pt": "pt-BR", "ko": "ko",
         "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant", "ar": "ar"}
PLIST = json.load(open(os.path.join(HERE, "infoplist.json")))

def esc(s):
    # the TSVs keep "\n" as two characters, which .strings reads as a newline
    return s.replace('"', '\\"')

for code, lproj in LANGS.items():
    d = os.path.join(OUT, lproj + ".lproj")
    os.makedirs(d, exist_ok=True)
    lines = []
    for line in open(os.path.join(HERE, code + ".tsv"), encoding="utf-8"):
        line = line.rstrip("\n")
        if not line: continue
        k, _, v = line.partition("\t")
        lines.append(f'"{k}" = "{esc(v)}";')
    open(os.path.join(d, "Localizable.strings"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
    p = PLIST.get(code, {})
    open(os.path.join(d, "InfoPlist.strings"), "w", encoding="utf-8").write(
        "".join(f'"{k}" = "{esc(v)}";\n' for k, v in p.items()))
    print(lproj, len(lines))
ja = PLIST.get("ja")
if ja:
    d = os.path.join(OUT, "ja.lproj"); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, "InfoPlist.strings"), "w", encoding="utf-8").write(
        "".join(f'"{k}" = "{esc(v)}";\n' for k, v in ja.items()))
