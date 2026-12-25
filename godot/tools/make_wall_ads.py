#!/usr/bin/env python3
"""畫全壘打牆的廣告（都是虛構的店家），輸出 assets/stadium/wall_ads.png：兩欄四列，每格 512x128。

字型是 Noto Sans TC（OFL），只跟 Google Fonts 要用到的字，不存進 repo。
用法：python3 godot/tools/make_wall_ads.py（需要 Pillow）
"""
import io
import re
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[1] / "assets/stadium/wall_ads.png"
W, H = 512, 128
S = 3   # 先畫大再縮小，邊緣比較平滑
ADS = [   # 店名、標語、底色、字色、強調色、圖案
    ("藍鯨汽水", "一口喝到延長賽", "#0b4f9e", "#ffffff", "#7dd3fc", "bubbles"),
    ("再見轟雞排", "比外野看台還大", "#b91c1c", "#fff7d6", "#fbbf24", "burst"),
    ("曲球麻花捲", "轉得越多越好吃", "#f3e3c3", "#6b3410", "#c2691c", "waves"),
    ("滿壘便當", "四樣配菜一次回來", "#14532d", "#f7fee7", "#facc15", "diamond"),
    ("夜貓球具行", "開到第十八局", "#1e1b4b", "#fde68a", "#a78bfa", "moon"),
    ("三振洗衣粉", "紅土髒污一次出局", "#f8fafc", "#0f3d8c", "#ef4444", "bubbles"),
    ("牛棚鮮乳", "熱身就喝這一瓶", "#e0f2fe", "#1f2937", "#111827", "spots"),
    ("盜壘宅配", "還沒看到就到了", "#ea580c", "#ffffff", "#1f2937", "speed"),
]


def font(size: int, text: str) -> ImageFont.FreeTypeFont:
    url = "https://fonts.googleapis.com/css2?family=Noto+Sans+TC:wght@900&text=" + urllib.parse.quote(text)
    css = urllib.request.urlopen(url).read().decode()
    ttf = re.search(r"url\((https://fonts\.gstatic\.com/[^)]+)\)", css).group(1)
    return ImageFont.truetype(io.BytesIO(urllib.request.urlopen(ttf).read()), size)


def motif(d: ImageDraw.ImageDraw, kind: str, c: str) -> None:
    """左邊的圖案，畫在 128x128 裡。"""
    def dot(x, y, r, fill=c):
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=fill)

    def poly(pts, fill=c):
        d.polygon([(x * S, y * S) for x, y in pts], fill=fill)

    if kind == "bubbles":
        for x, y, r in [(46, 78, 26), (84, 50, 17), (52, 34, 9), (88, 90, 10), (100, 24, 6)]:
            dot(x, y, r)
    elif kind == "burst":
        import math
        poly([(64 + math.cos(i * math.pi / 10) * (50 if i % 2 else 27), 64 + math.sin(i * math.pi / 10) * (50 if i % 2 else 27)) for i in range(20)])
    elif kind == "waves":
        import math
        for k in range(3):
            pts = [(18 + i * 2, 40 + k * 24 + math.sin(i * 0.28) * 9) for i in range(47)]
            d.line([(x * S, y * S) for x, y in pts], fill=c, width=11 * S, joint="curve")
    elif kind == "diamond":
        for x, y in [(64, 26), (102, 64), (64, 102), (26, 64)]:
            poly([(x, y - 20), (x + 20, y), (x, y + 20), (x - 20, y)])
    elif kind == "moon":
        dot(64, 64, 42)
        dot(82, 52, 36, "#1e1b4b")
    elif kind == "spots":
        for x, y, r in [(40, 40, 22), (56, 48, 16), (92, 78, 22), (76, 88, 14), (94, 28, 11), (34, 96, 12)]:
            dot(x, y, r)
    elif kind == "speed":
        for y, x in [(36, 40), (64, 18), (92, 48)]:
            poly([(x, y - 7), (112, y - 7), (104, y + 7), (x - 8, y + 7)])


def main() -> None:
    big = font(66 * S, "".join(a[0] for a in ADS))
    small = font(27 * S, "".join(a[1] for a in ADS))
    sheet = Image.new("RGB", (W * 2, H * 4))
    for i, (name, line, back, fore, accent, kind) in enumerate(ADS):
        im = Image.new("RGB", (W * S, H * S), back)
        d = ImageDraw.Draw(im)
        motif(d, kind, accent)
        d.text((318 * S, 46 * S), name, font=big, fill=fore, anchor="mm")
        d.text((318 * S, 102 * S), line, font=small, fill=accent if kind not in ("spots",) else fore, anchor="mm")
        sheet.paste(im.resize((W, H), Image.LANCZOS), ((i % 2) * W, (i // 2) * H))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.quantize(128, dither=Image.Dither.NONE).save(OUT)
    print(OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
