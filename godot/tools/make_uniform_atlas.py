#!/usr/bin/env python3
"""Draw the uniform print atlas (digits, team wordmarks, cap letters) and the cloth wrinkle height map.

Needs Pillow and numpy. Fonts are from Google Fonts: Graduate (OFL) and Lobster (OFL).
    python3 tools/make_uniform_atlas.py <folder with Graduate-Regular.ttf and Lobster-Regular.ttf>

uniform_atlas.png, 1024x512: red = letter, green = letter plus outline.
  y 0-191    digits 0-9, 102 px each
  y 192-511  wordmarks on a 2x3 grid of 512x106 cells; the last cell holds the five cap letters
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = Path(sys.argv[1])
OUT = Path(__file__).resolve().parent.parent / "assets/characters"
WORDS = ["Whales", "Foxes", "Bears", "Falcons", "Dragons"]
SS = 4  # supersampling
SLOPE = 24.0  # slope (height per tile) stored as full scale; the shader uses the same number


def stamp(img, text, font_file, box, outline, slant=0.0):
    """Fit text into box (x, y, w, h) on the two-channel atlas."""
    x, y, w, h = [v * SS for v in box]
    pad = outline * SS + 2 * SS
    font = ImageFont.truetype(str(FONTS / font_file), 400)
    l, t, r, b = font.getbbox(text)
    glyph = Image.new("L", (r - l, b - t), 0)
    ImageDraw.Draw(glyph).text((-l, -t), text, font=font, fill=255)
    if text == "0":  # the font puts a dot inside the zero
        cx, cy = glyph.width // 2, glyph.height // 2
        ImageDraw.Draw(glyph).rectangle((cx - 45, cy - 45, cx + 45, cy + 45), fill=0)
    if slant:
        gw, gh = glyph.size
        extra = int(gh * slant)
        glyph = glyph.transform((gw + extra, gh), Image.AFFINE, (1, slant, -extra, 0, 1, 0), Image.BICUBIC)
    s = min((w - 2 * pad) / glyph.width, (h - 2 * pad) / glyph.height)
    glyph = glyph.resize((int(glyph.width * s), int(glyph.height * s)), Image.LANCZOS)
    layer = Image.new("L", (w, h), 0)
    layer.paste(glyph, ((w - glyph.width) // 2, (h - glyph.height) // 2))
    fat = layer.filter(ImageFilter.MaxFilter(2 * outline * SS + 1)).filter(ImageFilter.GaussianBlur(SS))
    img[0].paste(layer, (x, y))
    img[1].paste(fat, (x, y))


def atlas():
    img = [Image.new("L", (1024 * SS, 512 * SS), 0) for _ in range(2)]
    for d in range(10):
        stamp(img, str(d), "Graduate-Regular.ttf", (d * 102, 0, 102, 192), 5)
    for i, word in enumerate(WORDS):
        stamp(img, word, "Lobster-Regular.ttf", ((i % 2) * 512, 192 + (i // 2) * 106, 512, 106), 4, 0.12)
        stamp(img, word[0], "Graduate-Regular.ttf", (512 + i * 102, 192 + 2 * 106, 102, 106), 4)
    r, g = [c.resize((1024, 512), Image.LANCZOS) for c in img]
    Image.merge("RGB", (r, g, Image.new("L", r.size, 0))).save(OUT / "uniform_atlas.png", optimize=True)


def wrinkles(size=256):
    """Tileable cloth folds: red and green are the slope along u and v, blue is the height.

    Slopes instead of heights, because an 8-bit height map shows terraces when it is magnified."""
    rng = np.random.default_rng(7)
    f = np.fft.fftfreq(size) * size
    fx, fy = np.meshgrid(f, f)
    h = np.zeros((size, size))
    for angle, weight in [(0.35, 1.0), (-0.5, 0.8), (0.0, 0.7)]:
        u = fx * np.cos(angle) + fy * np.sin(angle)   # along the fold
        v = -fx * np.sin(angle) + fy * np.cos(angle)  # across it
        band = np.exp(-((np.hypot(v, 1e-6) - 5.0) / 3.0) ** 2) * np.exp(-(u / 2.2) ** 2)
        layer = np.fft.ifft2(np.fft.fft2(rng.standard_normal((size, size))) * band).real
        h += weight * layer / layer.std()
    h = -np.abs(h) ** 0.8  # sharp creases, round cloth between them
    h = (h - h.min()) / (h.max() - h.min())
    soft = np.exp(-(fx**2 + fy**2) / (2 * 22.0**2))
    h = np.fft.ifft2(np.fft.fft2(h) * soft).real
    du = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * size / 2
    dv = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * size / 2
    rgb = np.stack([128 + du * 127 / SLOPE, 128 + dv * 127 / SLOPE, h * 255], -1)
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(OUT / "cloth_folds.png", optimize=True)


atlas()
wrinkles()
