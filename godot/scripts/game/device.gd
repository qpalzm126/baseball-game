extends Node
## 跟裝置要東西：選檔案、輸入文字，以及網頁版字型裡沒有的字。網頁版走瀏覽器，桌面版用系統的對話框。

const UiFont := preload("res://scripts/game/ui_font.gd")

signal file_chosen(bytes: PackedByteArray)     # 檔案太大或讀不到時是空的
signal text_entered(text: String)

const GLYPH := 48             # 瀏覽器畫字用的格子大小
const GLYPH_COLUMNS := 16

var _dialog: FileDialog
var _keep: Array = []         # JavaScript 的回呼要留著參照，不然會被回收


static func on_web() -> bool:
	return OS.has_feature("web")


## accept：副檔名，例如 ["png", "jpg"]。網頁版一定要在按鈕的 pressed 裡直接呼叫，瀏覽器才會放行。
func pick_file(accept: Array, max_bytes: int, any_type := false) -> void:
	if on_web():
		_pick_on_web(accept, max_bytes, any_type)
		return
	if _dialog:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.filters = PackedStringArray([",".join(accept.map(func(e: String) -> String: return "*." + e))])
	_dialog.file_selected.connect(func(path: String) -> void:
		var f := FileAccess.open(path, FileAccess.READ)
		file_chosen.emit(f.get_buffer(f.get_length()) if f and f.get_length() <= max_bytes else PackedByteArray()))
	add_child(_dialog)
	_dialog.popup_centered_ratio(0.7)


func _pick_on_web(accept: Array, max_bytes: int, any_type: bool) -> void:
	var done := JavaScriptBridge.create_callback(func(args: Array) -> void:
		file_chosen.emit(JavaScriptBridge.js_buffer_to_packed_byte_array(args[0]) if args[0] != null else PackedByteArray()))
	_keep = [done]
	var window := JavaScriptBridge.get_interface("window")
	window.gdImportDone = done
	# Android 的檔案選擇器不認得 .vrm，所以模型不限制類型，選完再檢查內容
	var types := "" if any_type else ",".join(accept.map(func(e: String) -> String: return "." + e))
	JavaScriptBridge.eval("""(function () {
		var i = document.createElement('input');
		i.type = 'file';
		i.accept = '%s';
		i.style.display = 'none';
		i.onchange = function () {
			var f = i.files[0];
			i.remove();
			if (!f) return;
			if (f.size > %d) { window.gdImportDone(null); return; }
			f.arrayBuffer().then(function (b) { window.gdImportDone(b); }, function () { window.gdImportDone(null); });
		};
		i.oncancel = function () { i.remove(); };
		document.body.appendChild(i);
		i.click();
	})()""" % [types, max_bytes], true)


## 手機瀏覽器叫不出遊戲裡的鍵盤，所以網頁版用瀏覽器自己的輸入框。只有網頁版能用。
func ask_text(title: String, now: String) -> void:
	var got: Variant = JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(title), JSON.stringify(now)], true)
	if got is String:
		text_entered.emit(got)


## 存好檔案之後呼叫：網頁版馬上寫進瀏覽器的儲存空間，並請瀏覽器不要自動清掉。
## 寫入的途中檔案又變動的話，那次寫入會整批失敗而且不會重試，所以過幾秒再寫一次。
func keep_files() -> void:
	if on_web():
		JavaScriptBridge.force_fs_sync()
		for wait: float in [2.0, 6.0]:
			get_tree().create_timer(wait).timeout.connect(JavaScriptBridge.force_fs_sync)
		JavaScriptBridge.eval("navigator.storage && navigator.storage.persist && navigator.storage.persist()", true)


# ---------------------------------------------------------------- 缺字

static var _patched := {}      # 補過的字

## 網頁版的字型只有遊戲用到的字。玩家取的名字如果有別的字，請瀏覽器用系統字型畫出來，做成一個點陣字型補上。
static func patch_font(text: String) -> void:
	if not on_web():
		return
	var base := UiFont.make(700)
	var missing := {}
	for i in text.length():
		var code := text.unicode_at(i)
		if code > 32 and not _patched.has(code) and not base.has_char(code):
			missing[code] = true
	if missing.is_empty():
		return
	for code: int in missing:
		_patched[code] = true
	var codes: Array = _patched.keys()
	var rows := ceili(codes.size() / float(GLYPH_COLUMNS))
	var size := Vector2i(GLYPH_COLUMNS * GLYPH, rows * GLYPH)
	var data: Variant = JavaScriptBridge.eval("""(function () {
		var c = document.createElement('canvas');
		c.width = %d; c.height = %d;
		var g = c.getContext('2d');
		g.font = '700 %dpx "Noto Sans TC", "PingFang TC", "Microsoft JhengHei", "Noto Sans CJK TC", sans-serif';
		g.fillStyle = '#fff';
		g.textAlign = 'center';
		g.textBaseline = 'alphabetic';
		%s.forEach(function (code, i) {
			g.fillText(String.fromCodePoint(code), (i %% %d + 0.5) * %d, Math.floor(i / %d) * %d + %d, %d);
		});
		return new Uint8Array(g.getImageData(0, 0, c.width, c.height).data.buffer);
	})()""" % [size.x, size.y, int(GLYPH * 0.84), JSON.stringify(codes), GLYPH_COLUMNS, GLYPH, GLYPH_COLUMNS, GLYPH, int(GLYPH * 0.80), GLYPH - 4], true)
	if data is PackedByteArray and data.size() == size.x * size.y * 4:
		UiFont.set_extra(build_font(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data), codes))


## 一張排成格子的字圖 → 點陣字型。
static func build_font(sheet: Image, codes: Array) -> FontFile:
	for y in sheet.get_height():       # 只留透明度，顏色固定白色，才不會有黑邊
		for x in sheet.get_width():
			sheet.set_pixel(x, y, Color(1, 1, 1, sheet.get_pixel(x, y).a))
	var em := int(GLYPH * 0.84)
	var at := Vector2i(em, 0)
	var font := FontFile.new()
	font.fixed_size = em
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.set_cache_ascent(0, em, em * 0.88)
	font.set_cache_descent(0, em, em * 0.24)
	font.set_texture_image(0, at, 0, sheet)
	for i in codes.size():
		var code: int = codes[i]
		var cell := Vector2(i % GLYPH_COLUMNS, i / GLYPH_COLUMNS) * GLYPH
		font.set_glyph_advance(0, em, code, Vector2(em, 0))
		font.set_glyph_offset(0, at, code, Vector2((em - GLYPH) * 0.5, -GLYPH * 0.80))
		font.set_glyph_size(0, at, code, Vector2(GLYPH, GLYPH))
		font.set_glyph_uv_rect(0, at, code, Rect2(cell, Vector2(GLYPH, GLYPH)))
		font.set_glyph_texture_idx(0, at, code, 0)
	return font
