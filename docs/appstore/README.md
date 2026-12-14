# App Store screenshots

8 pages per language, ready to upload in App Store Connect (App Store › iPhone screenshots):

- `en/`, `ja/`, `zh/` (English, Japanese, Simplified Chinese)
- `6.9/` is 1320 × 2868 (the 6.9" display, required); `6.5/` is 1284 × 2778 (6.5" display)
- Upload `01.png` … `08.png` in order.

Remake them with `python3 TamaApp/tools/appstore/make.py OUT_DIR` (needs Playwright). The app
screens are in `TamaApp/tools/appstore/shots` (real iPhone screenshots with the status bar
wiped; the generator draws a clean 9:41 status bar and the Dynamic Island).
