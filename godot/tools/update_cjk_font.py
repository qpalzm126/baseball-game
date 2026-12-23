#!/usr/bin/env python3
"""Rebuild fonts/NotoSansTC-subset*.ttf with every non-ASCII character used in scripts/.

The web build has no system fonts, so Chinese text needs a bundled font.
Google Fonts' `text=` API returns a subset that contains only those glyphs.
When the request URL gets too long the API silently returns the whole font (~7 MB),
so the characters are split across several subset files (scripts/game/ui_font.gd loads them all).
Run from anywhere: python3 godot/tools/update_cjk_font.py
"""
import pathlib
import re
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "fonts"
MAX_FILES = 3          # keep in sync with ui_font.gd
CHUNK = 520            # characters per request; ~4.7 KB of URL after percent-encoding

ascii_chars = set(chr(i) for i in range(32, 127))
chars = set("，。：；！？、（）「」『』…—～·％")
for path in (ROOT / "scripts").rglob("*.gd"):
    chars |= {c for c in path.read_text(encoding="utf-8") if ord(c) > 126 and not c.isspace()}

ordered = sorted(chars)
chunks = [ordered[i:i + CHUNK] for i in range(0, len(ordered), CHUNK)]
if len(chunks) > MAX_FILES:
    raise SystemExit(f"{len(chunks)} subsets needed; raise MAX_FILES here and in ui_font.gd")
chunks[0] = sorted(ascii_chars) + chunks[0]

for old in FONTS.glob("NotoSansTC-subset*.ttf"):
    old.unlink()
for i, chunk in enumerate(chunks):
    text = "".join(chunk)
    css_url = "https://fonts.googleapis.com/css2?family=Noto+Sans+TC:wght@600&text=" + urllib.parse.quote(text)
    # An old user agent makes the API answer with TrueType instead of WOFF2.
    req = urllib.request.Request(css_url, headers={"User-Agent": "Mozilla/4.0"})
    css = urllib.request.urlopen(req).read().decode()
    if "kit=" not in css:
        raise SystemExit("Google Fonts returned the full font instead of a subset; lower CHUNK")
    font_url = re.search(r"url\((https://fonts\.gstatic\.com/[^)]+)\)", css).group(1)
    out = FONTS / ("NotoSansTC-subset.ttf" if i == 0 else f"NotoSansTC-subset{i + 1}.ttf")
    out.write_bytes(urllib.request.urlopen(font_url).read())
    print(f"{out.relative_to(ROOT)}: {len(chunk)} characters, {out.stat().st_size // 1024} KB")
