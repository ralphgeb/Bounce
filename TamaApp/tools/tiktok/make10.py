#!/usr/bin/env python3
"""Renders the 10 social reels (r01 ... r10) in every language, 4 at a time, and zips each language.

  python3 tools/tiktok/make10.py OUTDIR [--lang en,ja,...] [--only r01_tier,...] [--jobs 4] [--sheet]

Each reel module has setup() (builds its words for kit.LANG), LENGTH, frame(i), audio() and SHEET
(the times for a contact sheet). Output: OUTDIR/<lang>/kibi_<name>_<lang>.mp4, and OUTDIR/kibi_reels_<lang>.zip.
"""
import importlib, os, sys, zipfile
from multiprocessing import Pool

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit, loc

REELS = ["r01_tier", "r02_chat", "r03_bedtime", "r04_oops", "r05_drama", "r06_glowup", "r07_teach",
         "r08_custody", "r09_widget", "r10_elder"]


def one(job):
    name, lang, out, sheet = job
    kit.set_lang(lang)
    m = importlib.import_module(name)
    m.setup()
    short = name.split("_", 1)[1]
    if sheet:
        path = os.path.join(out, f"sheet_{short}_{lang}.png")
        kit.contact(m.frame, m.SHEET, path)
        return path
    path = os.path.join(out, lang, f"kibi_{short}_{lang}.mp4")
    kit.render(path, m.LENGTH, m.frame, m.audio())
    return path


def main():
    out = os.path.abspath(sys.argv[1])
    arg = lambda k, d: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
    langs = arg("--lang", ",".join(loc.LANGS)).split(",")
    only = arg("--only", ",".join(REELS)).split(",")
    jobs = int(arg("--jobs", "4"))
    sheet = "--sheet" in sys.argv
    for lang in langs:                     # fonts are fetched once, before the workers start
        kit.set_lang(lang)
    os.makedirs(out, exist_ok=True)
    work = [(r, l, out, sheet) for l in langs for r in only]
    with Pool(jobs) as p:
        for path in p.imap_unordered(one, work):
            print(path, flush=True)
    if not sheet:
        for lang in langs:
            folder = os.path.join(out, lang)
            z = os.path.join(out, f"kibi_reels_{lang}.zip")
            with zipfile.ZipFile(z, "w", zipfile.ZIP_STORED) as zf:
                for f in sorted(os.listdir(folder)):
                    if f.endswith(".mp4"):
                        zf.write(os.path.join(folder, f), f)
            print(z)


if __name__ == "__main__":
    main()
