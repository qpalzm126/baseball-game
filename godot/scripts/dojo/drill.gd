extends Control
## 修煉小遊戲的共用部分：倒數、計時、分數與連擊、飄字、碎片、震動、輸入。
## 子類別實作 _begin / _step / _press / _release / _drag / _paint，用「單位座標」畫圖：
## 畫面短邊固定是 540 單位（直式 540×960 左右，橫式 960×540 左右），w、h 是目前的寬高。

signal finished(result: Dictionary)
signal cue(sound: String, pitch: float)     # 要播的音效，名稱見 dojo_sfx.gd

const Art := preload("res://scripts/dojo/dojo_art.gd")
const InkShader := preload("res://shaders/ink.gdshader")
const InkNoise := preload("res://assets/stadium/ground_noise.png")
const UNIT := 540.0
const READY := 1.8               # 開始前的倒數
const OUTRO := 1.1               # 時間到之後停一下再結算
const GOLD := Color("fbbf24")
const GOOD := Color("4ade80")
const BAD := Color("f87171")
const MAX_SLIPS := 5             # 「五條命」
const RUSH := 20.0               # 「一炷香」只有幾秒
const FONT_STEPS: Array[int] = [16, 20, 24, 28, 32, 40, 48, 64, 80, 112, 160]   # 畫字用的字級
const TOP := 74.0                # 上方計時與分數佔的高度

var level := 0                   # 難度 0–2（渡劫是境界）
var rng := RandomNumberGenerator.new()
var duration := 35.0
var par := 100.0                 # 拿滿分（評價 1.0）需要的分數
var hint := ""                   # 倒數時顯示的一句操作說明

var guide := []                  # 第一次玩的說明，有內容時先停住，點一下才開始
var title := ""
var twist := ""                  # 師父的考驗的特殊規則，見 dojo.gd 的 TWISTS
var rival := {}                  # 武林大會的對手：{"name", "target", "color"}，沒有就是空的
var slips := 0                   # 斷連擊的次數

var t := -READY                  # 遊戲時間，倒數時是負的
var points := 0.0
var combo := 0
var best_combo := 0
var holding := false
var pointer := Vector2.ZERO
var k := 1.0
var w := UNIT
var h := 960.0

var _over := false
var _outro := 0.0
var _begun := false
var _shake := 0.0
var _pops: Array[Dictionary] = []
var _bits: Array[Dictionary] = []
var _backdrop: Control
var _ink: ShaderMaterial
var _canvas: SubViewport
var _picture: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	# 背景每個像素要算很多次，先畫成一張圖再貼上去，不用每幀重畫
	_canvas = SubViewport.new()
	_canvas.disable_3d = true
	add_child(_canvas)
	var look := _scenery()
	if not look.is_empty():
		_ink = ShaderMaterial.new()
		_ink.shader = InkShader
		_ink.set_shader_parameter("noise_tex", InkNoise)
		for key: String in look:
			_ink.set_shader_parameter(key, look[key])
		var paper := ColorRect.new()
		paper.material = _ink
		paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_canvas.add_child(paper)
	_backdrop = Control.new()
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.draw.connect(func() -> void:
		var s := _canvas.size.x / (w + _panorama())
		_backdrop.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		_paint_backdrop(_backdrop))
	_canvas.add_child(_backdrop)
	_picture = TextureRect.new()
	_picture.texture = _canvas.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.show_behind_parent = true
	add_child(_picture)
	resized.connect(_measure)
	_measure()


func _measure() -> void:
	k = maxf(minf(size.x, size.y), 1.0) / UNIT
	w = size.x / k
	h = size.y / k
	if _ink:
		_ink.set_shader_parameter("size", Vector2(w + _panorama(), h))
	_canvas.size = Vector2i(Vector2(w + _panorama(), h) * clampf(k, 0.5, 2.0 if _panorama() == 0.0 else 1.0))
	_picture.size = Vector2(w + _panorama(), h) * k
	_backdrop.queue_redraw()
	_repaint_scenery()
	if _begun:
		_layout()


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))
	queue_redraw()


## 推進一步。測試也直接呼叫這個，不需要真的等時間過。
func advance(dt: float) -> void:
	if not _begun:
		_begun = true
		_begin()
		if twist == "rush":
			par *= RUSH / duration
			duration = RUSH
		_layout()
	if not guide.is_empty():
		return
	_shake = maxf(0.0, _shake - dt * 30.0)
	for p in _pops:
		p["age"] += dt
	_pops = _pops.filter(func(p: Dictionary) -> bool: return p["age"] < 0.9)
	for b in _bits:
		b["age"] += dt
		b["vel"].y += float(b["g"]) * dt
		b["at"] += b["vel"] * dt
	_bits = _bits.filter(func(b: Dictionary) -> bool: return b["age"] < b["life"])
	if _over:
		_outro += dt
		if _outro >= OUTRO:
			_over = false
			set_process(false)
			finished.emit(result())
		return
	if _outro > 0.0:
		return
	if twist == "fast" and t >= 0.0:
		dt *= 1.35
	var before := t
	t += dt
	if t < 0.0:
		if ceilf(-before / 0.6) != ceilf(-t / 0.6):
			cue.emit("tick", 1.0)
		return
	if before < 0.0:
		cue.emit("gong", 1.0)
	_step(dt)
	if t >= duration:
		end()


func running() -> bool:
	return t >= 0.0 and not _over and _outro == 0.0


func end() -> void:
	if not _over and _outro == 0.0:
		_over = true
		holding = false
		cue.emit("gong", 0.8)


func rating() -> float:
	return clampf(points / par, 0.0, 1.0)


## 對手現在的分數：大致照時間往上，中間有快有慢，時間到剛好是 target。
func rival_points() -> float:
	var f := clampf(t / duration, 0.0, 1.0)
	return float(rival["target"]) * par * clampf(f + sin(f * PI * 5.0) * 0.035, 0.0, 1.0)


func result() -> Dictionary:
	return {"score": rating(), "points": roundi(points), "combo": best_combo, "passed": true}


# ---------------------------------------------------------------- 子類別實作

func _begin() -> void:
	pass


## 畫面大小改變（轉向）時重新擺位置。
func _layout() -> void:
	pass


func _step(_dt: float) -> void:
	pass


func _press(_at: Vector2) -> void:
	pass


func _release(_at: Vector2) -> void:
	pass


func _paint() -> void:
	pass


## 背景比畫面多寬多少（單位）。會往前捲的小遊戲把背景畫成長卷，再移動 _picture。
func _panorama() -> float:
	return 0.0


## 水墨背景的參數改了，重畫一次。
func _repaint_scenery() -> void:
	_canvas.render_target_update_mode = SubViewport.UPDATE_ONCE


## 水墨背景的顏色和位置（shaders/ink.gdshader 的參數），空的就不畫。
func _scenery() -> Dictionary:
	return {}


## 背景上不會動的東西，只在大小改變時畫一次。
func _paint_backdrop(_c: CanvasItem) -> void:
	pass


# ---------------------------------------------------------------- 分數與效果

## 連擊加成：每一連多 4%，最多 +60%。
func combo_mult() -> float:
	return 1.0 + minf(combo, 15) * 0.04


func hit(base: float, at: Vector2, text := "", color := GOLD) -> void:
	var got := base * combo_mult()
	points += got
	combo += 1
	best_combo = maxi(best_combo, combo)
	if text != "":      # 有名堂的好球才震，一般得分不震，免得一直抖
		buzz(12)
	pop(("%s +%d" % [text, roundi(got)]).strip_edges(), at, color)


func miss(at: Vector2, text := "", shake := 6.0) -> void:
	combo = 0
	_shake = shake
	buzz(45)
	slip()
	if text != "":
		pop(text, at, BAD)


## 手機震一下。只在觸控裝置上，iPhone 的瀏覽器不支援，會自動略過。
static func buzz(ms: int) -> void:
	if DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)


## 記一次失誤，「五條命」的考驗用完就結束。
func slip() -> void:
	slips += 1
	if twist == "lives" and slips >= MAX_SLIPS:
		end()


func pop(text: String, at: Vector2, color := Color.WHITE, font_size := 26.0) -> void:
	_pops.append({"text": text, "at": at, "color": color, "size": font_size, "age": 0.0})


func burst(at: Vector2, color: Color, n := 12, speed := 260.0, dot := 5.0, gravity := 700.0) -> void:
	for _i in n:
		_bits.append({"at": at, "vel": Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.3, 1.0) + Vector2(0, -speed * 0.4),
			"color": color, "dot": dot * rng.randf_range(0.6, 1.3), "age": 0.0, "life": rng.randf_range(0.35, 0.75), "g": gravity})


# ---------------------------------------------------------------- 輸入

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touch(event.position / k, event.pressed)
		accept_event()
	elif event is InputEventMouseMotion:
		pointer = event.position / k


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		touch(pointer, event.pressed)
		get_viewport().set_input_as_handled()


func touch(at: Vector2, down: bool) -> void:
	pointer = at
	if not guide.is_empty():
		if down:
			guide = []
			cue.emit("tick", 1.2)
		return
	var was := holding
	holding = down
	if not running():
		return
	if down:
		_press(at)
	elif was:
		_release(at)


# ---------------------------------------------------------------- 畫面

func _base() -> void:
	var off := Vector2(sin(_shake * 7.0), cos(_shake * 9.0)) * _shake
	draw_set_transform(off * k, 0.0, Vector2(k, k))


## 之後畫的東西以 at 為原點、轉 angle、放大 s。用完呼叫 _base() 還原。
func _at(at: Vector2, angle := 0.0, s := Vector2.ONE) -> void:
	draw_set_transform(at * k, angle, s * k)


## 字用實際像素大小畫才會清楚。align：-1 靠左、0 置中、1 靠右，at 是那一側的基線位置。
## 實際用來畫字的字級：不小於想要的大小，而且只有少數幾種。
static func raster_size(want: float) -> int:
	for step: int in FONT_STEPS:
		if step >= want:
			return step
	return FONT_STEPS[-1]


func write(text: String, at: Vector2, font_size: float, color := Color.WHITE, align := 0, outline := true) -> void:
	var font := get_theme_default_font()
	# 每一種字級都會在記憶體裡多一份字圖，所以只用固定幾種字級，中間的大小用縮放補。
	var want := maxf(1.0, font_size * k)
	var fs := raster_size(want)
	var zoom := want / fs
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * zoom
	var px := at * k - Vector2(width * (0.5 if align == 0 else (1.0 if align > 0 else 0.0)), 0)
	draw_set_transform(px, 0.0, Vector2(zoom, zoom))
	if outline:
		draw_string_outline(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.22)), Color(0.04, 0.05, 0.1, color.a * 0.75))
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	_base()


func _draw() -> void:
	if not _begun:
		return
	_base()
	_paint()
	_base()
	if twist == "fog":
		_paint_fog()
	for b in _bits:
		var f: float = 1.0 - b["age"] / b["life"]
		draw_circle(b["at"], b["dot"] * f, Color(b["color"], f))
	for p in _pops:
		var a: float = p["age"] / 0.9
		var grow := 1.0 + 0.35 * maxf(0.0, 1.0 - a * 6.0)
		var at: Vector2 = p["at"] + Vector2(0, -46.0 * a)
		at.x = clampf(at.x, 70.0, w - 70.0)
		write(p["text"], at, float(p["size"]) * grow, Color(p["color"], 1.0 - a * a))
	if guide.is_empty():
		_paint_hud()
	else:
		_paint_guide()


## 說明卡：蓋在還沒開始的畫面上。
func _paint_guide() -> void:
	draw_rect(Rect2(-20, -20, w + 40, h + 40), Color(0.02, 0.04, 0.09, 0.62))
	var box := Rect2(w * 0.5 - 250, h * 0.5 - 165, 500, 330)
	draw_rect(box, Color(0.06, 0.1, 0.18, 0.96))
	draw_rect(box, GOLD, false, 3)
	write(title, Vector2(w * 0.5, box.position.y + 56), 34, GOLD)
	for i in guide.size():
		var y := box.position.y + 112 + i * 50
		draw_circle(Vector2(box.position.x + 34, y - 8), 15, GOLD)
		write(str(i + 1), Vector2(box.position.x + 34, y), 20, Art.INK, 0, false)
		write(guide[i], Vector2(box.position.x + 60, y), 23, Color.WHITE, -1)
	write("點一下開始", Vector2(w * 0.5, box.end.y - 26), 25, Color(GOOD, 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.006)))


## 濃霧：幾團霧慢慢飄過畫面。
func _paint_fog() -> void:
	for i in 5:
		var span := w + 320.0
		var at := Vector2(fposmod(i * span * 0.37 + maxf(t, 0.0) * (34.0 + i * 9.0), span) - 160.0, lerpf(TOP + 60, h * 0.74, i / 4.0))
		for r: Array in [[112.0, 0.28], [84.0, 0.42], [56.0, 0.5]]:
			Art.ellipse(self, at, Vector2(r[0] * 1.35, r[0] * 0.62), Color(0.86, 0.9, 0.94, r[1]))


func _paint_hud() -> void:
	var left := clampf(1.0 - t / duration, 0.0, 1.0)
	var bar := Rect2(76, 20, w - 76 - 16, 12)
	draw_rect(bar, Color(0, 0, 0, 0.4))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), BAD if left < 0.2 else GOLD)
	write("%d" % roundi(points), Vector2(76, 62), 28, Color.WHITE, -1)
	if not rival.is_empty():
		var them := rival_points()
		draw_rect(Rect2(bar.position + Vector2(0, 13), Vector2(bar.size.x * minf(1.0, them / par), 4)), rival["color"])
		write("%s %d" % [rival["name"], roundi(them)], Vector2(w * 0.5, 66), 22, GOOD if points >= them else BAD)
	if twist == "lives":
		write("剩 %d 條命" % (MAX_SLIPS - slips), Vector2(w * 0.5, 62), 24, BAD)
	if combo >= 2:
		write("連擊 %d" % combo, Vector2(w - 16, 62), 24, GOLD, 1)
	if t < 0.0:
		write(hint, Vector2(w * 0.5, h * 0.36), 24)
		var n := ceili(-t / 0.6)
		var f := fposmod(-t, 0.6) / 0.6
		write(str(n), Vector2(w * 0.5, h * 0.36 + 100), 70 + 30 * f, GOLD)
	elif t < 0.5:
		write("開始！", Vector2(w * 0.5, h * 0.36 + 80), 56, Color(GOLD, 1.0 - t * 2.0))
	elif _over or _outro > 0.0:
		write(_end_text(), Vector2(w * 0.5, h * 0.42), 60, GOLD)


func _end_text() -> String:
	return "收功！"
