#!/usr/bin/env python3
"""Rebuild fonts/NotoSansTC-subset.ttf with every non-ASCII character used in scripts/.

The web build has no system fonts, so Chinese text needs a bundled font.
Google Fonts' `text=` API returns a subset that contains only those glyphs (~200 KB).
Run from anywhere: python3 godot/tools/update_cjk_font.py
"""
import pathlib
import re
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "fonts" / "NotoSansTC-subset.ttf"

chars = set(chr(i) for i in range(32, 127))
chars |= set("，。：；！？、（）「」『』…—～·％")
for path in (ROOT / "scripts").rglob("*.gd"):
    chars |= {c for c in path.read_text(encoding="utf-8") if ord(c) > 126 and not c.isspace()}

text = "".join(sorted(chars))
css_url = "https://fonts.googleapis.com/css2?family=Noto+Sans+TC:wght@600&text=" + urllib.parse.quote(text)
# An old user agent makes the API answer with TrueType instead of WOFF2.
req = urllib.request.Request(css_url, headers={"User-Agent": "Mozilla/4.0"})
css = urllib.request.urlopen(req).read().decode()
font_url = re.search(r"url\((https://fonts\.gstatic\.com/[^)]+)\)", css).group(1)
OUT.write_bytes(urllib.request.urlopen(font_url).read())
print(f"{OUT.relative_to(ROOT)}: {len(chars)} characters, {OUT.stat().st_size // 1024} KB")
