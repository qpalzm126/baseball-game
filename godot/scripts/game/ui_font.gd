extends RefCounted
## 介面字型：先用系統的中文字型，網頁版沒有系統字型時改用打包的中文子集
## （tools/update_cjk_font.py 產生，平常是一個檔案，沒裝 fontTools 時會是好幾個）。

const MAX_FILES := 4   # 跟 tools/update_cjk_font.py 的 MAX_FILES 一致


static var _made: Array[WeakRef] = []
static var _extra: Font


## 補字用的字型（device.gd 做的），加到已經在用的每一個字型後面。
static func set_extra(font: Font) -> void:
	for w in _made:
		var f := w.get_ref() as Font
		if f:
			f.fallbacks = f.fallbacks.filter(func(b: Font) -> bool: return b != _extra) + [font]
	_extra = font


static func make(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC", "Microsoft JhengHei", "Noto Sans CJK JP", "sans-serif"])
	font.font_weight = weight
	var fallbacks: Array[Font] = []
	for i in MAX_FILES:
		var path := "res://fonts/NotoSansTC-subset%s.ttf" % ("" if i == 0 else str(i + 1))
		if ResourceLoader.exists(path):
			fallbacks.append(load(path))
	if _extra:
		fallbacks.append(_extra)
	font.fallbacks = fallbacks
	_made = _made.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	_made.append(weakref(font))
	return font
