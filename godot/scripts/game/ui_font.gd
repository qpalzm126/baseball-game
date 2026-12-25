extends RefCounted
## 介面字型：先用系統的中文字型，網頁版沒有系統字型時改用打包的中文子集
## （tools/update_cjk_font.py 產生，平常是一個檔案，沒裝 fontTools 時會是好幾個）。

const MAX_FILES := 4   # 跟 tools/update_cjk_font.py 的 MAX_FILES 一致


static func make(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC", "Microsoft JhengHei", "Noto Sans CJK JP", "sans-serif"])
	font.font_weight = weight
	var fallbacks: Array[Font] = []
	for i in MAX_FILES:
		var path := "res://fonts/NotoSansTC-subset%s.ttf" % ("" if i == 0 else str(i + 1))
		if ResourceLoader.exists(path):
			fallbacks.append(load(path))
	font.fallbacks = fallbacks
	return font
