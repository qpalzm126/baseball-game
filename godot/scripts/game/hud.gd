extends CanvasLayer
## 畫面上的介面：球數、球種與球速、擊球數據、結果大字、瞄準框、操作說明。

const Look := preload("res://scripts/game/ui_look.gd")


class Reticle:
	extends Control
	var rect := Rect2()
	var hint_pos := Vector2.ZERO
	var hint_visible := false
	var hint_strike := true        # 進壘點提示：好球金色、壞球藍色
	## 時機圈：ring_left 1 → 0 是離該揮棒還剩多少，負的代表已經過了。
	var ring_visible := false
	var ring_left := 1.0
	var ring_ready := false
	const RING_INNER := 38.0
	const RING_TRAVEL := 120.0
	var reticle_visible := true
	var locked := false
	var power := false
	var zone_visible := false
	var zone_rect := Rect2()
	## 電腦打者的冷熱區（PitchPlan.zones 的順序），空的就不畫；zone_flipped：畫面的左右跟世界座標 x 相反。
	var zone_heat := PackedInt32Array()
	var zone_flipped := false
	var aim_note := 0              # 投球瞄準點跟上一球的關係：1 拉開、-1 同位置
	const HEAT_COLORS := {1: Color(1.0, 0.3, 0.22, 0.3), -1: Color(0.3, 0.6, 1.0, 0.3)}

	func _draw() -> void:
		if zone_visible:
			# 投球模式：在畫面上畫出好球帶與九宮格，方便瞄準
			var zr := zone_rect
			draw_rect(zr, Color(1, 1, 1, 0.06))
			for i in zone_heat.size():
				if zone_heat[i] != 0:
					var col := (2 - i % 3) if zone_flipped else i % 3
					draw_rect(Rect2(zr.position + Vector2(col, i / 3) * zr.size / 3.0, zr.size / 3.0), HEAT_COLORS[zone_heat[i]])
			for i: int in [1, 2]:
				var fx: float = zr.position.x + zr.size.x * i / 3.0
				var fy: float = zr.position.y + zr.size.y * i / 3.0
				draw_line(Vector2(fx, zr.position.y), Vector2(fx, zr.end.y), Color(1, 1, 1, 0.22), 1.0)
				draw_line(Vector2(zr.position.x, fy), Vector2(zr.end.x, fy), Color(1, 1, 1, 0.22), 1.0)
			draw_rect(zr, Color(1, 1, 1, 0.75), false, 2.0)
		if hint_visible:
			draw_arc(hint_pos, 9.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.2, 0.9) if hint_strike else Color(0.45, 0.75, 1.0, 0.9), 3.0, true)
		if not reticle_visible:
			return
		var c := Color(1.0, 0.35, 0.25, 0.95) if locked else (Color(1.0, 0.72, 0.2, 0.95) if power else Color(1.0, 1.0, 1.0, 0.85))
		var center := rect.get_center()
		var rx := rect.size.x * 0.5
		var ry := rect.size.y * 0.5
		var pts := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_polyline(pts, c, 2.0, true)
		draw_line(center - Vector2(6, 0), center + Vector2(6, 0), c, 2.0, true)
		draw_line(center - Vector2(0, 6), center + Vector2(0, 6), c, 2.0, true)
		if aim_note != 0:
			_text(center + Vector2(rx + 8.0, 5.0), "▲ 位置拉開" if aim_note > 0 else "▼ 同位置", Color("86efac") if aim_note > 0 else Color("fca5a5"))
		if ring_visible and ring_left > -0.25:
			var rc := Color(0.45, 1.0, 0.5) if ring_ready else Color(1.0, 0.9, 0.3)
			draw_arc(center, RING_INNER, 0.0, TAU, 40, Color(rc, 0.95), 4.0 if ring_ready else 2.5, true)
			if ring_left > 0.0:
				draw_arc(center, RING_INNER + RING_TRAVEL * ring_left, 0.0, TAU, 56, Color(1, 1, 1, 0.85), 3.0, true)


	func _text(at: Vector2, text: String, color: Color) -> void:
		var font := get_theme_default_font()
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.85))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)


## 本打席的配球圖：從捕手後方看的好球帶，每一球標上順序，顏色代表結果。
class PitchChart:
	extends Control
	const KIND_COLORS := {"ball": Color("60a5fa"), "strike": Color("ef4444"), "swing": Color("f97316"), "foul": Color("facc15"), "play": Color("4ade80"), "hbp": Color("c084fc")}
	## 每一球：{"pos": Vector2（公尺，x 從捕手看出去往右為正）, "kind": KIND_COLORS 的 key}
	var pitches: Array = []
	var plate_half := 0.216
	var zone := Vector2(0.48, 1.07)
	## 打者的冷熱區（PitchPlan.zones 的順序），空的就不畫；heat_flipped：圖的左右跟世界座標 x 相反。
	var heat := PackedInt32Array()
	var heat_flipped := false

	func _map(p: Vector2) -> Vector2:
		var r := Rect2(Vector2(8, 8), size - Vector2(16, 16))
		return Vector2(r.position.x + (clampf(p.x, -0.6, 0.6) + 0.6) / 1.2 * r.size.x, r.position.y + (1.5 - p.y) / 1.35 * r.size.y)

	func _draw() -> void:
		draw_style_box(Look.glass(10.0), Rect2(Vector2.ZERO, size))
		var a := _map(Vector2(-plate_half, zone.y))
		var b := _map(Vector2(plate_half, zone.x))
		var cell := (b - a) / 3.0
		for i in heat.size():
			if heat[i] != 0:
				var col := (2 - i % 3) if heat_flipped else i % 3
				draw_rect(Rect2(a + Vector2(col, i / 3) * cell, cell), Color(Reticle.HEAT_COLORS[heat[i]], 0.55))
		draw_rect(Rect2(a, b - a), Color(1, 1, 1, 0.7), false, 1.5)
		var font := get_theme_default_font()
		if not heat.is_empty():
			draw_string(font, Vector2(8, size.y - 6), "紅 愛打　藍 打不好", HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, 12, Color(1, 1, 1, 0.8))
		for i in pitches.size():
			var p: Dictionary = pitches[i]
			var c: Color = KIND_COLORS.get(p["kind"], Color.WHITE)
			var at := _map(p["pos"])
			draw_circle(at, 9.0, c)
			draw_arc(at, 9.0, 0.0, TAU, 20, Color(0, 0, 0, 0.5), 1.0, true)
			var label := str(i + 1)
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
			draw_string(font, at + Vector2(-w * 0.5, 5), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(0.05, 0.05, 0.08))


## 投球模式的出手時機條：指針由左往右跑，停在綠色區最好。
class Meter:
	extends Control
	var value := 0.0
	var locked := -1.0
	var sweet := 0.8

	func _draw() -> void:
		var w := size.x
		var h := 18.0
		var y := size.y - h
		var ci := get_canvas_item()
		Look.bar(ci, Rect2(0, y, w, h), 0.0, Color.WHITE)
		Look.gradient(ci, Rect2(w * (sweet - 0.12), y, w * 0.24, h), 4.0, Color(0.36, 0.88, 0.50, 0.9), Color(0.10, 0.50, 0.24, 0.9))
		Look.gradient(ci, Rect2(w * (sweet - 0.03), y, w * 0.06, h), 3.0, Color(0.88, 1.0, 0.86), Color(0.45, 0.95, 0.45))
		var v := clampf(locked if locked >= 0.0 else value, 0.0, 1.0)
		var x := w * v
		var c := Color(1.0, 0.85, 0.25) if locked >= 0.0 else Color.WHITE
		Look.gradient(ci, Rect2(x - 4.5, y - 9.5, 9, h + 19), 4.5, Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.7))
		Look.gradient(ci, Rect2(x - 3, y - 8, 6, h + 16), 3.0, c.lightened(0.4), c.darkened(0.1))
		draw_string(get_theme_default_font(), Vector2(0, y - 14), "出手時機　早偏高・晚偏低", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.9))


## 投手體力條：過半是綠色，低於一半開始變累（中間有刻度），越低越紅。
class StaminaBar:
	extends Control
	var value := 1.0

	func _draw() -> void:
		var font := get_theme_default_font()
		draw_string_outline(font, Vector2(0, 14), "體力", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(0, 14), "體力", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
		var r := Rect2(38, 3, size.x - 38, 12)
		var c := Color("4ade80") if value > 0.5 else Color("ef4444").lerp(Color("facc15"), value * 2.0)
		Look.bar(get_canvas_item(), r, value, c)
		draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color(1, 1, 1, 0.6), 1.5)


class MomentRing:
	extends Control
	const INNER := 30.0
	var at := Vector2.ZERO
	var closing := 0.0
	var in_window := false
	var label := ""

	func _draw() -> void:
		var c := Color(0.45, 1.0, 0.5) if in_window else Color(1.0, 0.9, 0.3)
		draw_arc(at, INNER, 0.0, TAU, 40, c, 4.0, true)
		draw_arc(at, INNER + 90.0 * maxf(closing, 0.0), 0.0, TAU, 48, Color(1, 1, 1, 0.9), 3.0, true)
		var font := get_theme_default_font()
		draw_string_outline(font, at + Vector2(-60, -INNER - 14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 30, 8, Color(0, 0, 0, 0.9))
		draw_string(font, at + Vector2(-60, -INNER - 14), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 30, c)


## 揮棒時機條：左邊是太早、右邊是太晚，中間綠色區是 ±SWEET_MS 以內。
class TimingBar:
	extends Control
	const RANGE_MS := 80.0
	const SWEET_MS := 18.0
	var ms := 0.0
	var perfect_ms := 0.0

	func _draw() -> void:
		draw_style_box(Look.glass(10.0), Rect2(Vector2(-16, -8), size + Vector2(32, 20)))
		var w := size.x
		var h := 16.0
		var y := size.y - h
		var font := get_theme_default_font()
		var ci := get_canvas_item()
		Look.bar(ci, Rect2(0, y, w, h), 0.0, Color.WHITE)
		var half := w * 0.5 * SWEET_MS / RANGE_MS
		Look.gradient(ci, Rect2(w * 0.5 - half, y, half * 2.0, h), 4.0, Color(0.36, 0.88, 0.50, 0.95), Color(0.10, 0.50, 0.24, 0.95))
		var core := w * 0.5 * perfect_ms / RANGE_MS
		Look.gradient(ci, Rect2(w * 0.5 - core, y, core * 2.0, h), 3.0, Color(1.0, 0.96, 0.70), Color(0.98, 0.72, 0.12))
		var good := absf(ms) <= SWEET_MS
		var perfect := absf(ms) <= perfect_ms
		var c := Color(1.0, 0.88, 0.25) if perfect else (Color(0.55, 1.0, 0.55) if good else Color(1.0, 0.85, 0.25))
		var x := w * (0.5 + 0.5 * clampf(ms / RANGE_MS, -1.0, 1.0))
		Look.gradient(ci, Rect2(x - 4.5, y - 8.5, 9, h + 17), 4.5, Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.7))
		Look.gradient(ci, Rect2(x - 3, y - 7, 6, h + 14), 3.0, c.lightened(0.4), c.darkened(0.1))
		draw_string(font, Vector2(0, y - 12), "早", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.75))
		draw_string(font, Vector2(w - 40, y - 12), "晚", HORIZONTAL_ALIGNMENT_RIGHT, 40, 18, Color(1, 1, 1, 0.75))
		var text := "完美時機！" if perfect else "時機剛好"
		if absf(ms) > RANGE_MS:
			text = "太早出棒" if ms < 0.0 else "太晚出棒"
		elif not good:
			text = "%s %d ms" % ["早了" if ms < 0.0 else "晚了", absi(roundi(ms))]
		draw_string(font, Vector2(0, y - 12), text, HORIZONTAL_ALIGNMENT_CENTER, w, 26, c)


## 比賽模式左上角的記分板：兩隊比分、局數、壘包、球數與出局數。
class Scorebug:
	extends Control
	var data := {}

	func _draw() -> void:
		if data.is_empty():
			return
		var font := get_theme_default_font()
		var w := size.x
		var h := size.y
		draw_style_box(Look.glass(10.0), Rect2(0, 0, w, h))
		var batting: int = data["batting"]
		for t in 2:
			var y := 8.0 + t * 40.0
			var col: Color = data["colors"][t]
			if t == batting:       # 進攻的那一隊整條亮起來
				draw_polygon(PackedVector2Array([Vector2(30, y), Vector2(122, y), Vector2(122, y + 34), Vector2(30, y + 34)]), PackedColorArray([Color(col, 0.75), Color(col, 0.0), Color(col, 0.0), Color(col, 0.75)]))
			Look.gradient(get_canvas_item(), Rect2(10, y, 44, 34), 6.0, col.lightened(0.18), col.darkened(0.22))
			draw_string(font, Vector2(10, y + 26), data["short"][t], HORIZONTAL_ALIGNMENT_CENTER, 44, 22, Color.WHITE)
			if t == batting:
				draw_colored_polygon(PackedVector2Array([Vector2(58, y + 11), Vector2(66, y + 17), Vector2(58, y + 23)]), Color("fbbf24"))
			draw_string(font, Vector2(68, y + 28), str(data["score"][t]), HORIZONTAL_ALIGNMENT_RIGHT, 46, 30, Color.WHITE)
		draw_line(Vector2(126, 8), Vector2(126, h - 8), Color(1, 1, 1, 0.18), 1.0)
		var arrow := "▲" if data["top"] else "▼"
		draw_string(font, Vector2(132, h * 0.5 + 10), "%s%d" % [arrow, data["inning"]], HORIZONTAL_ALIGNMENT_CENTER, 52, 26, Color.WHITE)
		var c := Vector2(214, h * 0.5 + 2)
		var r := 15.0
		var spots := [c + Vector2(r, 0), c + Vector2(0, -r), c + Vector2(-r, 0)]
		for b in 3:
			var p: Vector2 = spots[b]
			var sq := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0)])
			if data["bases"][b]:
				draw_colored_polygon(sq, Color("fbbf24"))
			else:
				sq.append(sq[0])
				draw_polyline(sq, Color(1, 1, 1, 0.55), 2.0, true)
		var x := 252.0
		var rows := [["B", data["balls"], data.get("max_balls", 3), Color("4ade80")], ["S", data["strikes"], data.get("max_strikes", 2), Color("facc15")], ["O", data["outs"], 2, Color("f87171")]]
		for i in 3:
			var y := 26.0 + i * 26.0
			draw_string(font, Vector2(x, y), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.75))
			for k in int(rows[i][2]):
				var on: bool = k < int(rows[i][1])
				var pc := Vector2(x + 28 + k * 20, y - 6)
				if on:
					draw_circle(pc, 9.5, Color(rows[i][3], 0.28), true, -1.0, true)
					draw_circle(pc, 7.0, rows[i][3], true, -1.0, true)
					draw_circle(pc + Vector2(-2, -2), 2.2, Color(1, 1, 1, 0.65), true, -1.0, true)
				else:
					draw_arc(pc, 7.0, 0.0, TAU, 20, Color(1, 1, 1, 0.4), 1.5, true)


const CutIn := preload("res://scripts/game/cut_in.gd")
const UiFont := preload("res://scripts/game/ui_font.gd")

## 橫式時盜壘按鈕離畫面垂直中線的距離。
const STEAL_TOP := 40.0
const STEAL_TOP_UNDER_HIT_PANEL := 128.0

signal pause_pressed
signal steal_pressed
signal power_pressed
signal bullpen_pressed
## 在牛棚清單點了一位投手，index 是呼叫 show_bullpen 時給的。
signal reliever_chosen(index: int)
signal pickoff_pressed
signal bunt_pressed
signal special_pressed
signal pitch_selected(index: int)

const CardRules := preload("res://scripts/cards/card_rules.gd")
var _stamina: StaminaBar
var _bullpen_panel: PanelContainer
var _bullpen_box: VBoxContainer
const BatButtons := preload("res://scripts/game/bat_buttons.gd")
var bat_buttons: BatButtons
var reticle: Reticle
var _meter: Meter
var _timing: TimingBar
var _moment: MomentRing
var _timing_tween: Tween
var _top_left: PanelContainer
var _pause_button: Button
var _steal_button: Button
var _power_button: Button
var _bullpen_button: Button
var _pickoff_button: Button
var _bunt_button: Button
var _chart: PitchChart
var _portrait := false
var _touch := false
var _pitch_items: Array = []
var _pitch_selected := 0
var _pitch_menu: PanelContainer
var _pitch_menu_box: VBoxContainer
var _help_label: Label
var _pitching := false
var _count_label: Label
var _stats_label: Label
var _pitch_label: Label
var _hit_panel: PanelContainer
var _hit_label: Label
var _banner: Label
var _sub_banner: Label
var _flash: ColorRect
var _settings_label: Label
var _banner_tween: Tween
var _scorebug: Scorebug
var _matchup_label: Label
var _line_holder: Control
var _line_tween: Tween
var _game := false
var _root: Control
var _popup_y := 0.0
var _replay_label: Label


func _ready() -> void:
	var font := UiFont.make(600)
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 22

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	_root = root

	reticle = Reticle.new()
	reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)
	_moment = MomentRing.new()
	_moment.set_anchors_preset(Control.PRESET_FULL_RECT)
	_moment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moment.visible = false
	_moment.z_index = 10    # 野手跑到擊球數據面板後面時，提示圈還是要看得到
	root.add_child(_moment)

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	# 左上：球數與統計
	var top_left := _panel(root)
	_top_left = top_left
	top_left.position = Vector2(24, 20)
	var vb := VBoxContainer.new()
	top_left.add_child(vb)
	_count_label = Label.new()
	_count_label.add_theme_font_size_override("font_size", 30)
	vb.add_child(_count_label)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 18)
	_stats_label.modulate = Color(0.85, 0.9, 0.95)
	vb.add_child(_stats_label)

	_scorebug = Scorebug.new()
	_scorebug.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scorebug.size = Vector2(330, 92)
	_scorebug.visible = false
	root.add_child(_scorebug)
	_matchup_label = Label.new()
	_matchup_label.add_theme_font_size_override("font_size", 17)
	_matchup_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_matchup_label.add_theme_constant_override("outline_size", 6)
	_matchup_label.visible = false
	# 後面可能是記分大螢幕或觀眾，墊一塊半透明底才看得清楚
	var back := Look.glass(10.0, 10.0)
	back.content_margin_top = 4
	back.content_margin_bottom = 5
	_matchup_label.add_theme_stylebox_override("normal", back)
	root.add_child(_matchup_label)
	_stamina = StaminaBar.new()
	_stamina.size = Vector2(230, 18)
	_stamina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina.visible = false
	root.add_child(_stamina)
	_line_holder = CenterContainer.new()
	_line_holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_line_holder.offset_top = 120
	_line_holder.offset_bottom = 300
	_line_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_line_holder)

	# 右上：設定
	_settings_label = Label.new()
	_settings_label.add_theme_font_size_override("font_size", 18)
	_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_settings_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_settings_label.position = Vector2(-520, 22)
	_settings_label.size = Vector2(496, 60)
	_settings_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_settings_label.add_theme_constant_override("outline_size", 6)
	root.add_child(_settings_label)

	# 下方中央：球種與球速
	_pitch_label = Label.new()
	_pitch_label.add_theme_font_size_override("font_size", 34)
	_pitch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pitch_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pitch_label.position = Vector2(-300, -110)
	_pitch_label.size = Vector2(600, 50)
	_pitch_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_pitch_label.add_theme_constant_override("outline_size", 8)
	root.add_child(_pitch_label)

	# 右側：擊球數據
	_hit_panel = _panel(root)
	_hit_panel.anchor_left = 1.0
	_hit_panel.anchor_right = 1.0
	_hit_panel.anchor_top = 0.5
	_hit_panel.anchor_bottom = 0.5
	_hit_panel.offset_left = -380.0
	_hit_panel.offset_right = -24.0
	_hit_panel.offset_top = -170.0
	_hit_panel.offset_bottom = 120.0
	_hit_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hit_label = Label.new()
	_hit_label.add_theme_font_size_override("font_size", 24)
	_hit_panel.add_child(_hit_label)
	_hit_panel.visible = false

	# 中央大字
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 96)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.size = Vector2(1200, 140)
	_banner.position = Vector2(-600, -250)
	_banner.pivot_offset = Vector2(600, 70)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 16)
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_sub_banner = Label.new()
	_sub_banner.add_theme_font_size_override("font_size", 28)
	_sub_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_banner.set_anchors_preset(Control.PRESET_CENTER)
	_sub_banner.size = Vector2(1200, 40)
	_sub_banner.position = Vector2(-600, -150)
	_sub_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_sub_banner.add_theme_constant_override("outline_size", 8)
	_sub_banner.modulate.a = 0.0
	root.add_child(_sub_banner)

	# 投球模式：出手時機條（下方中央）與球種選單（右下）
	_meter = Meter.new()
	_meter.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.position = Vector2(-260, -190)
	_meter.size = Vector2(520, 60)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.visible = false
	root.add_child(_meter)
	_timing = TimingBar.new()
	_timing.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_timing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timing.modulate.a = 0.0
	root.add_child(_timing)
	_pitch_menu = _panel(root)
	_pitch_menu.anchor_top = 1.0
	_pitch_menu.anchor_bottom = 1.0
	_pitch_menu.offset_left = 24.0
	_pitch_menu.offset_right = 420.0
	_pitch_menu.offset_top = -110.0
	_pitch_menu.offset_bottom = -88.0
	_pitch_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pitch_menu_box = VBoxContainer.new()
	_pitch_menu_box.add_theme_constant_override("separation", 4)
	_pitch_menu.add_child(_pitch_menu_box)
	_pitch_menu.visible = false

	# 左下：操作說明
	var help := Label.new()
	_help_label = help
	help.text = HELP_BAT
	help.add_theme_font_size_override("font_size", 16)
	help.modulate = Color(1, 1, 1, 0.8)
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(24, -64)
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	help.add_theme_constant_override("outline_size", 5)
	root.add_child(help)

	# 右上：暫停鍵（手機沒有 Esc 可以按）
	_pause_button = Button.new()
	_pause_button.text = "暫停"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.add_theme_font_size_override("font_size", 22)
	Look.dress(_pause_button, Look.NEUTRAL, Color.WHITE, 16.0)
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	root.add_child(_pause_button)

	_steal_button = Button.new()
	_steal_button.focus_mode = Control.FOCUS_NONE
	_steal_button.add_theme_font_size_override("font_size", 22)
	Look.dress(_steal_button, Color("c97a0a"), Color.WHITE, 18.0)
	_steal_button.add_theme_stylebox_override("disabled", Look.button(Color(0.16, 0.50, 0.26), "normal", 11.0, 18.0))
	_steal_button.add_theme_color_override("font_disabled_color", Color.WHITE)
	_steal_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_steal_button.pressed.connect(func() -> void: steal_pressed.emit())
	_steal_button.visible = false
	root.add_child(_steal_button)

	_tactics_button = Button.new()
	_tactics_button.focus_mode = Control.FOCUS_NONE
	_tactics_button.add_theme_font_size_override("font_size", 20)
	_tactics_button.pressed.connect(func() -> void:
		set_tactics(not _tactics)
		tactics_toggled.emit(_tactics))
	_tactics_button.visible = false
	root.add_child(_tactics_button)
	set_tactics(false)

	_power_button = Button.new()
	_power_button.focus_mode = Control.FOCUS_NONE
	_power_button.add_theme_font_size_override("font_size", 20)
	_power_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_power_button.pressed.connect(func() -> void: power_pressed.emit())
	_power_button.visible = false
	root.add_child(_power_button)
	set_power(false, false)

	_bullpen_button = Button.new()
	_bullpen_button.focus_mode = Control.FOCUS_NONE
	_bullpen_button.add_theme_font_size_override("font_size", 20)
	Look.dress(_bullpen_button, Color("1f4f9e"))
	_bullpen_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_bullpen_button.pressed.connect(func() -> void: bullpen_pressed.emit())
	_bullpen_button.visible = false
	_bullpen_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN      # 字比較長時往左長，不要超出畫面右邊
	root.add_child(_bullpen_button)

	_bunt_button = Button.new()
	_bunt_button.focus_mode = Control.FOCUS_NONE
	_bunt_button.add_theme_font_size_override("font_size", 20)
	_bunt_button.pressed.connect(func() -> void: bunt_pressed.emit())
	_bunt_button.visible = false
	root.add_child(_bunt_button)

	_pickoff_button = Button.new()
	_pickoff_button.focus_mode = Control.FOCUS_NONE
	_pickoff_button.add_theme_font_size_override("font_size", 20)
	Look.dress(_pickoff_button, Look.NEUTRAL)
	_pickoff_button.pressed.connect(func() -> void: pickoff_pressed.emit())
	_pickoff_button.visible = false
	_pickoff_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN      # 字比較長時往左長，不要超出畫面右邊
	root.add_child(_pickoff_button)

	_bullpen_panel = _panel(root)
	_bullpen_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_bullpen_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bullpen_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bullpen_panel.z_index = 20
	_bullpen_box = VBoxContainer.new()
	_bullpen_box.add_theme_constant_override("separation", 8)
	_bullpen_panel.add_child(_bullpen_box)
	_bullpen_panel.visible = false

	bat_buttons = BatButtons.new()
	root.add_child(bat_buttons)

	_chart = PitchChart.new()
	_chart.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart.visible = false
	root.add_child(_chart)
	cut_in = CutIn.new()
	_root.add_child(cut_in)
	apply_layout(false, false)


## 特殊能力發動的特寫。
func show_trait(roster: CutIn.CardView.Roster, card: Dictionary, trait_id: String) -> void:
	cut_in.show_trait(roster, card, trait_id, _cut_in_y(), _cut_in_wait())


## 球員說一句話。
func show_quote(roster: CutIn.CardView.Roster, card: Dictionary, text: String) -> void:
	cut_in.show_quote(roster, card, text, _cut_in_y(), _cut_in_wait())


## 橫式放在雷達圖和球種清單中間。
func _cut_in_y() -> float:
	return 250.0 if _portrait else 418.0


## 大字還在的時候等它收掉再出來。
func _cut_in_wait() -> float:
	return BANNER_WAIT if _banner_tween != null and _banner_tween.is_running() else 0.0


## 直式（手機）與橫式的排版。portrait：畫面比寬還高；touch：有觸控螢幕，改顯示觸控說明與暫停鍵。
func apply_layout(portrait: bool, touch: bool) -> void:
	_portrait = portrait
	_touch = touch
	var m := 16.0 if portrait else 24.0
	_top_left.position = Vector2(m, m if portrait else 20.0)
	_scorebug.position = Vector2(m, m if portrait else 20.0)
	_matchup_label.position = _scorebug.position + Vector2(2, 98)
	_line_holder.offset_top = 260.0 if portrait else 130.0
	_count_label.add_theme_font_size_override("font_size", 28 if portrait else 30)
	_stats_label.add_theme_font_size_override("font_size", 16 if portrait else 18)

	_pause_button.visible = touch or portrait
	_sync_settings_visible()
	if portrait:
		# 直式：好球帶外側就在按鈕旁邊，點外角球會誤觸，改放到畫面下方的地面上
		_steal_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_steal_button.grow_horizontal = Control.GROW_DIRECTION_END
		_steal_button.offset_left = m
		_steal_button.offset_right = m + 130.0
		_steal_button.offset_top = -200.0
		_steal_button.offset_bottom = -144.0
		# 左下是球種清單
		_pickoff_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_pickoff_button.offset_left = -m - 130.0
		_pickoff_button.offset_right = -m
		_pickoff_button.offset_top = -262.0
		_pickoff_button.offset_bottom = -206.0
		for b: Button in [_power_button, _bullpen_button]:
			b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			b.offset_left = -m - 130.0
			b.offset_right = -m
			b.offset_top = -200.0
			b.offset_bottom = -144.0
		_bunt_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_bunt_button.offset_left = -m - 130.0
		_bunt_button.offset_right = -m
		_bunt_button.offset_top = -262.0
		_bunt_button.offset_bottom = -206.0
	else:
		_steal_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_steal_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_steal_button.offset_left = -m - (130.0 if touch else 170.0)
		_steal_button.offset_right = -m
		_steal_button.offset_top = STEAL_TOP
		_steal_button.offset_bottom = STEAL_TOP + 56.0
		_pickoff_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_pickoff_button.offset_left = _steal_button.offset_left
		_pickoff_button.offset_right = -m
		_pickoff_button.offset_top = 40.0
		_pickoff_button.offset_bottom = 96.0
		for b: Button in [_power_button, _bullpen_button]:
			b.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			b.offset_left = _steal_button.offset_left
			b.offset_right = -m
			b.offset_top = -30.0
			b.offset_bottom = 22.0
		_bunt_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_bunt_button.offset_left = _steal_button.offset_left
		_bunt_button.offset_right = -m
		_bunt_button.offset_top = -92.0
		_bunt_button.offset_bottom = -40.0
	# 「戰術」：直式在左邊、猜球的上面；橫式在「專注」的左邊
	_tactics_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if portrait else Control.PRESET_CENTER_RIGHT)
	_tactics_button.offset_left = m if portrait else -m - 268.0
	_tactics_button.offset_right = _tactics_button.offset_left + 130.0
	_tactics_button.offset_top = -324.0 if portrait else -154.0
	_tactics_button.offset_bottom = _tactics_button.offset_top + (56.0 if portrait else 52.0)
	bat_buttons.apply_layout(portrait, touch)
	_chart.offset_left = -m - 140.0
	_chart.offset_right = -m
	_chart.offset_top = 110.0
	_chart.offset_bottom = 110.0 + 160.0
	_pause_button.offset_left = -m - (84.0 if portrait else 96.0)
	_pause_button.offset_right = -m
	_pause_button.offset_top = m
	_pause_button.offset_bottom = m + (52.0 if portrait else 56.0)

	if portrait:
		# 直式：設定放在球數面板下方，靠左
		_settings_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_settings_label.position = Vector2(m + 4, 132)
		_settings_label.size = Vector2(500, 60)
		_settings_label.add_theme_font_size_override("font_size", 15)
	else:
		_settings_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var y := 92.0 if _pause_button.visible else 22.0
		_settings_label.offset_left = -520
		_settings_label.offset_right = -24
		_settings_label.offset_top = y
		_settings_label.offset_bottom = y + 60
		_settings_label.add_theme_font_size_override("font_size", 18)

	# 球種與球速
	_pitch_label.offset_top = -150.0 if portrait else -110.0
	_pitch_label.offset_bottom = _pitch_label.offset_top + 50.0
	_pitch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if portrait else TextServer.AUTOWRAP_OFF
	_pitch_label.add_theme_font_size_override("font_size", 28 if portrait else 34)

	# 擊球數據：直式放在下方、按鈕的上面，橫式放在右側
	if portrait:
		_hit_panel.anchor_left = 0.0
		_hit_panel.anchor_right = 1.0
		_hit_panel.anchor_top = 1.0
		_hit_panel.anchor_bottom = 1.0
		_hit_panel.offset_left = m
		_hit_panel.offset_right = -m
		_hit_panel.offset_top = -272.0
		_hit_panel.offset_bottom = -272.0
		_hit_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hit_label.add_theme_font_size_override("font_size", 18)
	else:
		_hit_panel.anchor_left = 1.0
		_hit_panel.anchor_right = 1.0
		_hit_panel.anchor_top = 0.5
		_hit_panel.anchor_bottom = 0.5
		_hit_panel.offset_left = -380.0
		_hit_panel.offset_right = -24.0
		_hit_panel.offset_top = -170.0
		_hit_panel.offset_bottom = 120.0
		_hit_panel.grow_vertical = Control.GROW_DIRECTION_END
		_hit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_hit_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		_hit_label.add_theme_font_size_override("font_size", 24)

	# 中央大字
	var bw := 540.0 if portrait else 1200.0
	_banner.offset_left = -bw * 0.5
	_banner.offset_right = bw * 0.5
	_banner.offset_top = -250.0
	_banner.offset_bottom = -110.0
	_banner.pivot_offset = Vector2(bw * 0.5, 70)
	var sw := bw - (40.0 if portrait else 0.0)
	_sub_banner.offset_left = -sw * 0.5
	_sub_banner.offset_right = sw * 0.5
	_sub_banner.offset_top = -150.0
	_sub_banner.offset_bottom = -110.0
	_sub_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if portrait else TextServer.AUTOWRAP_OFF
	_sub_banner.add_theme_font_size_override("font_size", 22 if portrait else 28)

	# 出手時機條
	_meter.offset_top = -230.0 if portrait else -190.0
	_meter.offset_bottom = _meter.offset_top + 60.0
	_place_meter()
	_timing.offset_left = -190.0
	_timing.offset_right = 190.0
	_timing.offset_top = -440.0 if portrait else _meter.offset_top - 20.0    # 直式：放在右下那排按鈕上面
	_timing.offset_bottom = _timing.offset_top + 58.0

	# 球種選單
	_pitch_menu.offset_left = m
	_pitch_menu.offset_right = m + 396.0
	_pitch_menu.offset_top = -190.0 if portrait else -110.0
	_pitch_menu.offset_bottom = _pitch_menu.offset_top + 22.0
	if not _pitch_items.is_empty():
		set_pitch_menu(_pitch_items, _pitch_selected)

	# 操作說明：觸控裝置只講點畫面怎麼玩
	_help_label.add_theme_font_size_override("font_size", 16)
	_help_label.grow_vertical = Control.GROW_DIRECTION_BEGIN      # 字多換成三行時往上長，不會掉出畫面
	if portrait:
		_help_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_help_label.offset_left = m
		_help_label.offset_right = -m
		_help_label.offset_top = -90
		_help_label.offset_bottom = -m
		_help_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		_help_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_help_label.offset_left = 24
		_help_label.offset_right = 1400
		_help_label.offset_top = -64
		_help_label.offset_bottom = -16
		_help_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_help_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	set_role(_pitching)


const SIT_WARN := 40           # 打者等這一類球的機率到這個百分比，球種用橘色提醒
const HELP_BAT := "滑鼠 瞄準擊球點　左鍵 / 空白鍵 揮棒　Q 強力揮棒　F 專注　V 猜球　WASD / 方向鍵 移動站位（兩球之間）　X 回到預設站位\n1 / 2 / 3 難度　B 換左右打　P 換左右投　T 打擊方式　H 提示　Z 好球帶　R 重置統計　Esc 暫停"
const HELP_GAME_BAT := "滑鼠 瞄準擊球點　左鍵 / 空白鍵 揮棒　Q 強力揮棒　F 專注　V 猜球　E / 右鍵 觸擊　G 盜壘　WASD 移動站位\n守備時連點兩下 / Tab 快轉　1 / 2 / 3 難度　T 打擊方式　H 提示　Z 好球帶　Esc 暫停"
const HELP_GAME_PITCH := "1–5 / 滾輪 選球種　滑鼠 瞄準進壘點　左鍵 / 空白鍵 開始投球，再按一次出手\nF 牽制　C 換投　守備時連點兩下 / Tab 快轉　Z 好球帶　Esc 暫停"
const HELP_TIMING := "球飛進來時準星會自己對準，外圈縮到內圈的瞬間%s揮棒\n右上「暫停」可以換打擊方式與難度"
const HELP_BAT_TOUCH := "按住畫面拖曳瞄準（瞄準框在手指上方），手指放開的瞬間揮棒\n右上「暫停」可以換打擊方式、難度與左右打"
const HELP_PITCH := "1–5 / 滾輪 選球種　滑鼠 瞄準進壘點　左鍵 / 空白鍵 開始投球，再按一次出手\nB 換左右打　P 換左右投　Z 好球帶　R 重置統計　Esc 暫停"


## 打擊方式（見 batting_assist.gd 的 Style），只影響操作說明。
var _bat_style := 1


func set_bat_style(style: int) -> void:
	_bat_style = style
	set_role(_pitching)


## 手機上的說明只在打擊的前幾球出現，會玩了就不佔畫面。投球時中間的提示已經逐步教，不再重複。
const HELP_PITCHES := 6
var _seen := 0
var _help_on := true           # 教學時有自己的說明，這行先收起來


func pitch_seen() -> void:
	if not _pitching:
		_seen += 1
	_sync_help()


func _sync_help() -> void:
	_help_label.visible = _help_on and (not _touch or (not _pitching and _seen < HELP_PITCHES))


func set_role(pitching: bool) -> void:
	_pitching = pitching
	_sync_help()
	_place_meter()
	if _touch:
		_help_label.text = HELP_TIMING % "點一下" if _bat_style == 0 else HELP_BAT_TOUCH
	else:
		if _game:
			_help_label.text = HELP_GAME_PITCH if pitching else HELP_GAME_BAT
		else:
			_help_label.text = HELP_PITCH if pitching else HELP_BAT
	if not pitching:
		_meter.visible = false
		_pitch_menu.visible = false


var _pitcher_side := 1.0


## 橫式投球時投手站在畫面的右邊（左投在左邊），時機條和提示要讓開，才不會被身體擋住。
func set_pitcher_side(hand: float) -> void:
	if hand != _pitcher_side:
		_pitcher_side = hand
		_place_meter()


func _place_meter() -> void:
	var mid := 0.0
	if _pitching and not _portrait:
		mid = -135.0 if _pitcher_side > 0.0 else 170.0
	for item: Array in [[_meter, 440.0 if _portrait else 520.0], [_pitch_label, 520.0 if _portrait else 600.0]]:
		(item[0] as Control).offset_left = mid - float(item[1]) * 0.5
		(item[0] as Control).offset_right = mid + float(item[1]) * 0.5


func set_meter(show: bool, value: float, locked: float, sweet: float) -> void:
	_meter.visible = show and _pitching
	_meter.value = value
	_meter.locked = locked
	_meter.sweet = sweet
	_meter.queue_redraw()


## ms：球棒到擊球點的時間差，負的是太早；超過 TimingBar.RANGE_MS 顯示成完全沒跟上。
## perfect_ms：完美時機的範圍（前後各這麼多毫秒），在時機條中央畫成金色。
func show_timing(ms: float, perfect_ms: float) -> void:
	if _timing_tween:
		_timing_tween.kill()
	_timing.ms = ms
	_timing.perfect_ms = perfect_ms
	_timing.queue_redraw()
	_timing.modulate.a = 1.0
	_timing_tween = create_tween().set_ignore_time_scale()
	_timing_tween.tween_interval(1.5)
	_timing_tween.tween_property(_timing, "modulate:a", 0.0, 0.3)


var _tip: Label


## 教練的一句話建議，顯示在揮棒時機條上方。
func show_tip(text: String) -> void:
	if _tip == null:
		_tip = Label.new()
		_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tip.add_theme_color_override("font_color", Color("fde68a"))
		_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_tip.add_theme_constant_override("outline_size", 8)
		_tip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_root.add_child(_tip)
	_tip.text = text
	_tip.add_theme_font_size_override("font_size", 26 if _portrait else 30)
	_tip.offset_left = -270.0
	_tip.offset_right = 270.0
	_tip.offset_top = _timing.offset_top - 58.0
	_tip.offset_bottom = _tip.offset_top + 44.0
	_tip.modulate.a = 1.0
	var tw := _tip.create_tween().set_ignore_time_scale()
	tw.tween_interval(1.6)
	tw.tween_property(_tip, "modulate:a", 0.0, 0.3)


func set_help_visible(on: bool) -> void:
	if on != _help_on:
		_help_on = on
		_sync_help()


func set_pitch_menu_visible(show: bool) -> void:
	# 直式的時機條就在清單的位置，跑的時候清單先收起來
	_pitch_menu.visible = show and _pitching and not (_portrait and _meter.visible)


## items：球種定義（name / mph / color / note / gap），selected：目前選的索引。note：1 = 跟上一球有速差（gap mph），-1 = 被看穿。
func set_pitch_menu(items: Array, selected: int) -> void:
	_pitch_items = items
	_pitch_selected = selected
	for c in _pitch_menu_box.get_children():
		c.queue_free()
	var head := Label.new()
	head.text = "球種（點選）" if _touch else "球種"
	head.add_theme_font_size_override("font_size", 16)
	head.modulate = Color(0.75, 0.8, 0.88)
	_pitch_menu_box.add_child(head)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 8
	empty.content_margin_right = 12
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.1)
	hover.set_corner_radius_all(8)
	hover.content_margin_left = 8
	hover.content_margin_right = 12
	for i in items.size():
		var def: Dictionary = items[i]
		var b := Button.new()
		var sel := i == selected
		var note: int = def.get("note", 0)
		var sit: int = def.get("sit", -1)       # 打者等這一類球的機率（%），-1 不顯示
		b.text = "%s %d  %s　%d mph%s" % ["▶" if sel else "  ", i + 1, def["name"], roundi(float(def["mph"])), ["　▼ 被看穿", "", "　▲ 速差 %+d" % roundi(float(def.get("gap", 0.0)))][note + 1] + ("" if sit < 0 else "　等 %d%%" % sit)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 40 if (_touch or _portrait) else 28)
		b.add_theme_font_size_override("font_size", 21 if sel else 19)
		var col: Color = def["color"]
		var fc := col.lerp(Color.WHITE, 0.25) if sel else Color(0.8, 0.83, 0.88, 0.85)
		if note < 0:
			fc = Color("fca5a5")
		if sit >= SIT_WARN and note >= 0:
			fc = Color("fdba74")
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, fc)
		var on := Look.panel(Color(col, 0.30), 8.0, 8.0, Color(col, 0.75))
		on.content_margin_right = 12
		on.content_margin_top = 2
		on.content_margin_bottom = 2
		b.add_theme_stylebox_override("normal", on if sel else empty)
		b.add_theme_stylebox_override("hover", on if sel else hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("focus", empty)
		b.pressed.connect(func() -> void: pitch_selected.emit(i))
		_pitch_menu_box.add_child(b)


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := Look.glass(12.0, 16.0)
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func set_count(balls: int, strikes: int) -> void:
	_count_label.text = "B %s   S %s" % [_dots(balls, 3), _dots(strikes, 2)]


func _dots(n: int, total: int) -> String:
	var s := ""
	for i in total:
		s += "●" if i < n else "○"
	return s


func set_stats(st: Dictionary, pitching := false) -> void:
	var walks := "保送 %d" % st["bb"]
	if int(st["hbp"]) > 0:
		walks += "　觸身球 %d" % st["hbp"]
	if pitching:
		var np: int = st["pitches"]
		var spct := "--" if np == 0 else "%d%%" % roundi(100.0 * float(st["strike_pitches"]) / np)
		_stats_label.text = "面對打者 %d　被安打 %d　被全壘打 %d\n三振 %d　%s　用球數 %d　好球率 %s" % [st["pa"], st["hits"], st["hr"], st["k"], walks, np, spct]
		return
	var ab: int = st["ab"]
	var avg := "---" if ab == 0 else ("%.3f" % (float(st["hits"]) / ab)).trim_prefix("0")
	var ev_n: int = st["ev_n"]
	var ev := "--" if ev_n == 0 else "%.1f" % (float(st["ev_sum"]) / ev_n)
	_stats_label.text = "打席 %d　打擊率 %s　安打 %d　全壘打 %d\n三振 %d　%s　平均擊球初速 %s mph" % [st["pa"], avg, st["hits"], st["hr"], st["k"], walks, ev]


## 全壘打大賽：左上角改顯示全壘打數與剩下的出局數。
func set_derby(score: int, hr: int, outs: int, max_outs: int, longest: float, best: int) -> void:
	_count_label.text = "%d 分　全壘打 %d　出局 %d / %d" % [score, hr, outs, max_outs]
	_stats_label.text = "最遠 %s　最佳紀錄 %d 分" % ["--" if longest <= 0.0 else "%d ft" % roundi(longest), best]


var _power_on := -1


## 強力揮棒開關：visible = 現在是玩家打擊，on = 已經開啟。
func set_power(visible: bool, on: bool) -> void:
	_power_button.visible = visible and not teaching and (tactics_open() or on)
	_tactics_button.visible = visible and _touch and not teaching
	reticle.power = on
	var keys := "" if _touch or _portrait else "（Q）"
	_power_button.text = ("強打：開" if on else "強打：關") + keys
	if _power_on != int(on):
		_power_on = int(on)
		Look.dress(_power_button, Color("d9690f") if on else Look.NEUTRAL)


## 配球圖：pitches 見 PitchChart；直式畫面沒有空間就不顯示。
func set_chart_heat(heat: PackedInt32Array, flipped: bool) -> void:
	if _chart.heat != heat or _chart.heat_flipped != flipped:
		_chart.heat = heat
		_chart.heat_flipped = flipped
		_chart.queue_redraw()


func set_pitch_chart(pitches: Array, plate_half: float, zone: Vector2) -> void:
	_chart.pitches = pitches
	_chart.plate_half = plate_half
	_chart.zone = zone
	_chart.queue_redraw()


## 每幀呼叫：擊球數據面板出現時讓位（矮的畫面兩個會疊在一起）。
func sync_chart() -> void:
	_chart.visible = not (_chart.pitches.is_empty() and _chart.heat.is_empty()) and not _portrait and not _hit_panel.visible


signal tactics_toggled(open: bool)
var _tactics_button: Button
var _tactics := false
var teaching := false          # 教學只用到專注和猜球，其他按鈕先收起來


## 手機上強打、觸擊、猜球平常收在「戰術」裡，畫面才不會一排按鈕；已經開著的會留在畫面上。用鍵盤的裝置全部顯示。
func tactics_open() -> bool:
	return _tactics or not _touch


func set_tactics(open: bool) -> void:
	_tactics = open
	_tactics_button.text = "戰術 ▲" if open else "戰術 ▼"
	Look.dress(_tactics_button, Look.NEUTRAL)


var _bunt_style := -1


func set_bunt(visible: bool, on: bool) -> void:
	_bunt_button.visible = visible and not teaching and (tactics_open() or on)
	if _bunt_style == int(on):
		_bunt_button.text = ("觸擊中" if on else "觸擊") + ("" if _touch or _portrait else "（E）")
		return
	_bunt_style = int(on)
	_bunt_button.text = ("觸擊中" if on else "觸擊") + ("" if _touch or _portrait else "（E）")
	Look.dress(_bunt_button, Color("0e7f98") if on else Look.NEUTRAL)


func set_pickoff(visible: bool) -> void:
	_pickoff_button.visible = visible
	_pickoff_button.text = "牽制" if _touch or _portrait else "牽制（F）"


## 換投鍵：牛棚還有 left 位投手、可以換的時候顯示。
func set_bullpen(visible: bool, left: int) -> void:
	_bullpen_button.visible = visible
	_bullpen_button.text = "換投（剩 %d）%s" % [left, "" if _touch or _portrait else " C"]


func bullpen_open() -> bool:
	return _bullpen_panel.visible


func hide_bullpen() -> void:
	_bullpen_panel.visible = false


## 牛棚清單。items：{"index", "card", "stats"}，點了會發出 reliever_chosen(index)。
func show_bullpen(items: Array) -> void:
	for c in _bullpen_box.get_children():
		_bullpen_box.remove_child(c)
		c.queue_free()
	var head := Label.new()
	head.text = "牛棚：換誰上場？"
	head.add_theme_font_size_override("font_size", 24)
	_bullpen_box.add_child(head)
	for item: Dictionary in items:
		var card: Dictionary = item["card"]
		var st: Array = item["stats"]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(440, 74)
		b.add_theme_font_size_override("font_size", 19)
		var grades: Array[String] = []
		for i in 5:
			grades.append("%s %s" % [CardRules.Data.PIT_STATS[i], CardRules.grade(st[i])])
		b.text = "%s　%s　%s\n%s" % [card["name"], "右投" if int(card["hand"]) > 0 else "左投",
			"、".join(item["traits"].map(func(t: String) -> String: return CardRules.Data.TRAITS[t]["name"])), "　".join(grades)]
		b.pressed.connect(func() -> void: reliever_chosen.emit(int(item["index"])))
		_bullpen_box.add_child(b)
	var cancel := Button.new()
	cancel.text = "先不換"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.custom_minimum_size = Vector2(0, 48)
	cancel.pressed.connect(hide_bullpen)
	_bullpen_box.add_child(cancel)
	_bullpen_panel.visible = true
	_bullpen_panel.reset_size()
	_bullpen_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)


## 盜壘鍵：can = 現在可以喊盜壘，running = 這一球已經要跑了。
## send：球在場內時改當「多衝一個壘」的按鈕，給按鈕上的字（空字串 = 不是這個用途）。
func set_steal(can: bool, running: bool, send := "") -> void:
	_steal_button.visible = can or running or send != ""
	if not _portrait:
		# 球在場內時右邊中間是擊球數據面板，按鈕往下讓開
		_steal_button.offset_top = STEAL_TOP_UNDER_HIT_PANEL if send != "" else STEAL_TOP
		_steal_button.offset_bottom = _steal_button.offset_top + 56.0
	_steal_button.disabled = running and send == ""
	if send != "":
		_steal_button.text = send + ("！" if _touch or _portrait else "！（G）")
	else:
		_steal_button.text = "跑者起跑！" if running else ("盜壘" if _touch or _portrait else "盜壘（G）")


## 守備關鍵時刻的提示圈：外圈縮到內圈的瞬間點下去。closing 1 → 0 是外圈還剩多少，負的代表已經過了。
func set_moment(show: bool, at := Vector2.ZERO, closing := 0.0, in_window := false, label := "") -> void:
	_moment.visible = show
	_moment.at = at
	_moment.closing = closing
	_moment.in_window = in_window
	_moment.label = label
	_moment.queue_redraw()


## 精彩重播時在右上角顯示 REPLAY，並提示可以跳過。
func set_replay(on: bool) -> void:
	if _replay_label == null and not on:
		return
	if _replay_label == null:
		_replay_label = Label.new()
		_replay_label.text = "● REPLAY　精彩重播（點一下跳過）"
		_replay_label.add_theme_font_size_override("font_size", 26)
		_replay_label.add_theme_color_override("font_color", Color("f87171"))
		_replay_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_replay_label.add_theme_constant_override("outline_size", 8)
		_replay_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_replay_label.offset_left = -300
		_replay_label.offset_right = 300
		_replay_label.offset_top = -170
		_replay_label.offset_bottom = -130
		_replay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_root.add_child(_replay_label)
	_replay_label.visible = on
	_hit_panel.visible = _hit_panel.visible and not on


func set_settings(text: String) -> void:
	_settings_label.text = text


func set_pitch_info(text: String, color: Color) -> void:
	_pitch_label.text = text
	_pitch_label.modulate = Color(color.r, color.g, color.b, 1.0).lerp(Color.WHITE, 0.35)


## data：speed、angle、field、distance、timing、spot、where，都是寫好的字。
## 直式只有兩行，放在畫面下方，不蓋住打者資料和球；brief（全壘打大賽）與投球時只留結果，揮棒的細節是給打者看的。
func show_hit_info(data: Dictionary, brief := false) -> void:
	var short := brief or _pitching
	if _portrait:
		_hit_label.text = "%s　%s　%s　%s" % [data["speed"], data["angle"], data["field"], data["distance"]]
		if not short:
			_hit_label.text += "\n時機%s　%s　%s" % [data["timing"], str(data["spot"]).get_slice("（", 0), str(data["where"]).get_slice("（", 0)]
	else:
		_hit_label.text = "擊球初速　%s\n仰角　　　%s\n方向　　　%s\n飛行距離　%s" % [data["speed"], data["angle"], data["field"], data["distance"]]
		if not _pitching:
			_hit_label.text += "\n時機　　　%s\n擊球點　　%s\n擊中位置　%s" % [data["timing"], data["spot"], data["where"]]
	_hit_panel.visible = true
	# 高度照行數長：直式從底邊往上，橫式從上往下
	if _portrait:
		_hit_panel.offset_top = _hit_panel.offset_bottom
	else:
		_hit_panel.offset_bottom = _hit_panel.offset_top


func hide_hit_info() -> void:
	_hit_panel.visible = false


func show_banner(text: String, color: Color, sub := "", big := false) -> void:
	if _banner_tween:
		_banner_tween.kill()
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	var fs := (96 if big else 68) if _portrait else (128 if big else 88)
	# 直式手機放不下的長字就縮小，不要被切掉
	var wide := _banner.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	fs = int(fs * minf(1.0, (_banner.get_viewport_rect().size.x - 48.0) / maxf(wide, 1.0)))
	_banner.add_theme_font_size_override("font_size", fs)
	_sub_banner.text = sub
	_sub_banner.offset_top = -164.0 + fs * 0.55    # 緊貼在大字下面，字再大也不疊在一起
	_sub_banner.offset_bottom = _sub_banner.offset_top + 40.0
	_banner.scale = Vector2.ONE * (1.8 if big else 1.4)
	_banner.modulate.a = 0.0
	_sub_banner.modulate.a = 0.0
	_banner_tween = create_tween().set_parallel(true).set_ignore_time_scale()
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.12)
	_banner_tween.tween_property(_sub_banner, "modulate:a", 1.0, 0.25).set_delay(0.15)
	_banner_tween.chain().tween_interval(1.6 if big else 1.0)
	_banner_tween.chain().tween_property(_banner, "modulate:a", 0.0, 0.35)
	_banner_tween.parallel().tween_property(_sub_banner, "modulate:a", 0.0, 0.35)


## 比賽模式：用記分板取代練習模式的球數與統計面板。
func set_game_mode(on: bool) -> void:
	_game = on
	_scorebug.visible = on
	_matchup_label.visible = on
	_stamina.visible = on
	if not on:
		hide_bullpen()
	_top_left.visible = not on
	_sync_settings_visible()
	set_role(_pitching)


## 比賽時左上角已經有記分板跟對戰資訊，設定到暫停選單看就好；練習模式才顯示。
func _sync_settings_visible() -> void:
	_settings_label.visible = not _game


## 投手的氣勢條，集滿會發光。
class MomentumBar:
	extends Control
	var value := 0.0
	var color := Color.WHITE

	func _draw() -> void:
		var font := get_theme_default_font()
		draw_string_outline(font, Vector2(0, 14), "氣勢", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0, 0, 0, 0.85))
		draw_string(font, Vector2(0, 14), "氣勢", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
		var r := Rect2(38, 3, size.x - 38, 12)
		var c := color if value >= 1.0 else color.darkened(0.25)
		if value >= 1.0:           # 集滿：外面一圈光
			Look.gradient(get_canvas_item(), r.grow(4.0), 10.0, Color(color.lightened(0.5), 0.7), Color(color, 0.7))
		Look.bar(get_canvas_item(), r, value, c)


var _momentum: MomentumBar
var _special_button: Button
var _special_state := ""


## 氣勢條與必殺球按鈕。value 0–1；ready：集滿而且現在可以選；armed：下一球就投必殺球。
func set_special(show: bool, value := 0.0, ready := false, armed := false, title := "", color := Color.WHITE) -> void:
	if _momentum == null:
		_momentum = MomentumBar.new()
		_momentum.size = Vector2(230, 18)
		_momentum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_momentum)
		_special_button = Button.new()
		_special_button.focus_mode = Control.FOCUS_NONE
		_special_button.add_theme_font_size_override("font_size", 20)
		_special_button.pressed.connect(func() -> void: special_pressed.emit())
		_root.add_child(_special_button)
	_momentum.visible = show
	_momentum.position = _stamina.position + Vector2(0, 21)
	if _momentum.value != value or _momentum.color != color:
		_momentum.value = value
		_momentum.color = color
		_momentum.queue_redraw()
	_special_button.visible = show and ready
	var key := "%s%s%s%s" % [armed, title, _portrait, _touch]
	if not show or key == _special_state:
		return
	_special_state = key
	_special_button.text = ("%s 準備！" if armed else "必殺・%s") % title + ("" if _touch or _portrait else "（V）")
	Look.dress(_special_button, color if armed else color.darkened(0.45), Color(0.08, 0.05, 0.02) if armed else Color.WHITE)
	_special_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if _portrait else Control.PRESET_CENTER_RIGHT)
	_special_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_special_button.offset_right = _bullpen_button.offset_right
	_special_button.offset_left = _special_button.offset_right - (170.0 if _portrait else 210.0)
	_special_button.offset_top = -330.0 if _portrait else -104.0
	_special_button.offset_bottom = _special_button.offset_top + (60.0 if _portrait else 56.0)


## 風向：箭頭是畫面上球會被吹去的方向（上 = 往畫面深處），下面是風速。
class WindArrow:
	extends Control
	var wind := Vector3.ZERO
	var flip := false

	func _draw() -> void:
		draw_style_box(Look.glass(10.0), Rect2(Vector2.ZERO, size))
		var d := Vector2(wind.x, wind.z).normalized() * (-1.0 if flip else 1.0)
		var c := Vector2(size.x * 0.5, 34)
		var side := d.orthogonal()
		var col := Color("7dd3fc")
		draw_line(c - d * 20, c + d * 10, col, 5.0, true)
		draw_colored_polygon(PackedVector2Array([c + d * 24, c + d * 6 + side * 11, c + d * 6 - side * 11]), col)
		draw_string(get_theme_default_font(), Vector2(0, size.y - 8), "風 %d m/s" % roundi(wind.length()), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color.WHITE)


var _wind: WindArrow


func set_wind(wind: Vector3) -> void:
	if _wind == null:
		_wind = WindArrow.new()
		_wind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wind.size = Vector2(76, 88)
		_root.add_child(_wind)
	_wind.wind = wind
	_wind.visible = wind != Vector3.ZERO
	_wind.position = _scorebug.position + Vector2(_scorebug.size.x + 8.0, 0)
	_wind.queue_redraw()


## 投手視角跟打擊視角相反，箭頭要跟著轉。
func turn_wind(flip: bool) -> void:
	if _wind and _wind.flip != flip:
		_wind.flip = flip
		_wind.queue_redraw()


const GOAL_NARROW := 166.0
var _goal_label: Label


## 特殊比賽的目標，顯示在畫面上方中央（直式在暫停鍵下面，才不會被擊球數據蓋住）。空字串 = 不顯示。
func set_goal(text: String) -> void:
	if _goal_label == null:
		_goal_label = Label.new()
		_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_goal_label.add_theme_color_override("font_color", Color("fde68a"))
		var sb := Look.glass(10.0, 12.0)
		_goal_label.add_theme_stylebox_override("normal", sb)
		_goal_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_goal_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_root.add_child(_goal_label)
	_goal_label.visible = text != ""
	_goal_label.text = text
	_goal_label.add_theme_font_size_override("font_size", 19 if _portrait else 24)
	# 直式只剩記分板右邊的一小塊，字太長就折行
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_goal_label.custom_minimum_size.x = 0
	if _portrait and _goal_label.get_minimum_size().x > GOAL_NARROW:
		_goal_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_goal_label.custom_minimum_size.x = GOAL_NARROW
	_goal_label.reset_size()
	_goal_label.position = Vector2(_root.size.x - _goal_label.size.x - 16.0, 78.0) if _portrait else Vector2((_root.size.x - _goal_label.size.x) * 0.5, 18.0)


## data：short、colors、score、inning、top、batting、bases（三個 bool）、balls、strikes、outs。
func set_scoreboard(data: Dictionary, matchup: String) -> void:
	_scorebug.data = data
	_scorebug.queue_redraw()
	_matchup_label.text = matchup
	_matchup_label.reset_size()
	_stamina.position = _matchup_label.position + Vector2(0, _matchup_label.get_minimum_size().y + 4)
	if _momentum:
		_momentum.position = _stamina.position + Vector2(0, 21)


## 場上投手的體力，1 = 滿的。
func set_stamina(value: float) -> void:
	_stamina.value = value
	_stamina.queue_redraw()


## 畫面上方跳出一行短提示（出局、得分），往上飄後消失。同時跳好幾個會往下排。
const BANNER_WAIT := 1.9
var cut_in: CutIn


func popup(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 40 if not _portrait else 32)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH    # 長的句子往兩邊延伸，不會偏右
	l.offset_left = -200
	l.offset_right = 200
	var y := (300.0 if _portrait else 150.0) + _popup_y
	_popup_y = fmod(_popup_y + 48.0, 144.0)
	l.offset_top = y
	l.offset_bottom = y + 56
	l.pivot_offset = Vector2(200, 28)
	l.scale = Vector2.ONE * 1.5
	_root.add_child(l)
	var tw := l.create_tween().set_ignore_time_scale()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.parallel().tween_property(l, "position:y", l.position.y - 30.0, 0.4)
	tw.tween_callback(l.queue_free)


## 逐局比分表，顯示 duration 秒後淡出。
func show_line_score(data: Dictionary, duration: float) -> void:
	for c in _line_holder.get_children():
		c.queue_free()
	var panel := PanelContainer.new()
	var sb := Look.glass(12.0, 16.0)
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line_score_grid(data, 20 if not _portrait else 15))
	_line_holder.add_child(panel)
	_line_holder.modulate.a = 1.0
	if _line_tween:
		_line_tween.kill()
	_line_tween = create_tween().set_ignore_time_scale()
	_line_tween.tween_interval(duration)
	_line_tween.tween_property(_line_holder, "modulate:a", 0.0, 0.5)


## 逐局比分的表格（選單的比賽結束畫面也用這個）。
static func line_score_grid(data: Dictionary, font_size: int) -> GridContainer:
	var n: int = data["innings"]
	var grid := GridContainer.new()
	grid.columns = n + 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	var cell := func(text: String, color := Color.WHITE, bold := false) -> void:
		var l := Label.new()
		l.text = text
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(font_size * 1.3, 0)
		l.add_theme_font_size_override("font_size", font_size + (4 if bold else 0))
		l.add_theme_color_override("font_color", color)
		grid.add_child(l)
	cell.call("", Color.WHITE)
	for i in n:
		cell.call(str(i + 1), Color(1, 1, 1, 0.6))
	cell.call("R", Color("fbbf24"))
	cell.call("H", Color(1, 1, 1, 0.6))
	cell.call("E", Color(1, 1, 1, 0.6))
	for t in 2:
		cell.call(data["names"][t], (data["colors"][t] as Color).lightened(0.35))
		var line: Array = data["line"][t]
		for i in n:
			var text := str(line[i]) if i < line.size() else ""
			if text == "" and t == 1 and i == n - 1 and data.get("final", false):
				text = "X"   # 主隊領先，最後半局不用打
			cell.call(text, Color.WHITE)
		cell.call(str(data["score"][t]), Color("fbbf24"), true)
		cell.call(str(data["hits"][t]))
		cell.call(str(data["errors"][t]))
	return grid


func flash(strength := 0.6) -> void:
	_flash.color.a = strength
	var t := create_tween().set_ignore_time_scale()
	t.tween_property(_flash, "color:a", 0.0, 0.35)
