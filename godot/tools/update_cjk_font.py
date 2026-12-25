#!/usr/bin/env python3
"""Rebuild fonts/NotoSansTC-subset*.ttf with every non-ASCII character used in scripts/.

The web build has no system fonts, so Chinese text needs a bundled font.
Google Fonts' `text=` API returns a subset that contains only those glyphs.
When the request URL gets too long the API silently returns the whole font (~7 MB),
so the characters are requested in several parts and merged into one file afterwards.
One file matters for speed: neighbouring characters from different files cannot share a draw call.
Merging needs fontTools (pip install fonttools); without it the parts are kept as separate files,
which scripts/game/ui_font.gd also accepts.
Run from anywhere: python3 godot/tools/update_cjk_font.py
"""
import io
import pathlib
import re
import tempfile
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "fonts"
MAX_FILES = 4          # keep in sync with ui_font.gd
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

parts = []
for i, chunk in enumerate(chunks):
    text = "".join(chunk)
    css_url = "https://fonts.googleapis.com/css2?family=Noto+Sans+TC:wght@600&text=" + urllib.parse.quote(text)
    # An old user agent makes the API answer with TrueType instead of WOFF2.
    req = urllib.request.Request(css_url, headers={"User-Agent": "Mozilla/4.0"})
    css = urllib.request.urlopen(req).read().decode()
    if "kit=" not in css:
        raise SystemExit("Google Fonts returned the full font instead of a subset; lower CHUNK")
    font_url = re.search(r"url\((https://fonts\.gstatic\.com/[^)]+)\)", css).group(1)
    parts.append(urllib.request.urlopen(font_url).read())
    print(f"part {i + 1}: {len(chunk)} characters, {len(parts[-1]) // 1024} KB")


def merge(fonts):
    """Merge the parts into one font, or return them unchanged when fontTools is missing."""
    try:
        from fontTools.merge import Merger, Options
        from fontTools.ttLib import TTFont
    except ImportError:
        print("fontTools is not installed, keeping separate files")
        return fonts
    # Vertical writing and layout tables are not used by the game and only make merging harder.
    unused = ["GSUB", "GPOS", "GDEF", "BASE", "vhea", "vmtx", "VORG", "STAT", "DSIG"]
    with tempfile.TemporaryDirectory() as tmp:
        paths = []
        for n, data in enumerate(fonts):
            font = TTFont(io.BytesIO(data))
            for tag in unused:
                if tag in font:
                    del font[tag]
            paths.append(f"{tmp}/{n}.ttf")
            font.save(paths[-1])
        merged = Merger(options=Options(drop_tables=[])).merge(paths)
        out = io.BytesIO()
        merged.save(out)
    missing = {ord(c) for c in ordered} & set().union(*(TTFont(io.BytesIO(d)).getBestCmap() for d in fonts)) - set(merged.getBestCmap())
    if missing:
        raise SystemExit(f"{len(missing)} characters were lost while merging")
    return [out.getvalue()]


parts = merge(parts)
for old in FONTS.glob("NotoSansTC-subset*.ttf*"):
    if old.name != "NotoSansTC-subset.ttf.import":
        old.unlink()
for i, data in enumerate(parts):
    out = FONTS / ("NotoSansTC-subset.ttf" if i == 0 else f"NotoSansTC-subset{i + 1}.ttf")
    out.write_bytes(data)
    print(f"{out.relative_to(ROOT)}: {len(data) // 1024} KB")
