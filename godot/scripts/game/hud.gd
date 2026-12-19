extends CanvasLayer
## 畫面上的介面：球數、球種與球速、擊球數據、結果大字、瞄準框、操作說明。

class Reticle:
	extends Control
	var rect := Rect2()
	var hint_pos := Vector2.ZERO
	var hint_visible := false
	var reticle_visible := true
	var locked := false
	var zone_visible := false
	var zone_rect := Rect2()

	func _draw() -> void:
		if zone_visible:
			# 投球模式：在畫面上畫出好球帶與九宮格，方便瞄準
			var zr := zone_rect
			draw_rect(zr, Color(1, 1, 1, 0.06))
			for i: int in [1, 2]:
				var fx: float = zr.position.x + zr.size.x * i / 3.0
				var fy: float = zr.position.y + zr.size.y * i / 3.0
				draw_line(Vector2(fx, zr.position.y), Vector2(fx, zr.end.y), Color(1, 1, 1, 0.22), 1.0)
				draw_line(Vector2(zr.position.x, fy), Vector2(zr.end.x, fy), Color(1, 1, 1, 0.22), 1.0)
			draw_rect(zr, Color(1, 1, 1, 0.75), false, 2.0)
		if hint_visible:
			draw_arc(hint_pos, 9.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.2, 0.85), 2.0, true)
		if not reticle_visible:
			return
		var c := Color(1.0, 0.35, 0.25, 0.95) if locked else Color(1.0, 1.0, 1.0, 0.85)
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
		draw_rect(Rect2(0, y, w, h), Color(0.03, 0.06, 0.11, 0.75))
		var good := Rect2(w * (sweet - 0.12), y, w * 0.24, h)
		draw_rect(good, Color(0.2, 0.75, 0.35, 0.75))
		draw_rect(Rect2(w * (sweet - 0.03), y, w * 0.06, h), Color(0.55, 1.0, 0.55, 0.95))
		draw_rect(Rect2(0, y, w, h), Color(1, 1, 1, 0.5), false, 2.0)
		var v := clampf(locked if locked >= 0.0 else value, 0.0, 1.0)
		var x := w * v
		var c := Color(1.0, 0.85, 0.25) if locked >= 0.0 else Color.WHITE
		draw_rect(Rect2(x - 3, y - 8, 6, h + 16), c)
		draw_string(get_theme_default_font(), Vector2(0, y - 14), "出手時機", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.9))


signal pause_pressed
signal pitch_selected(index: int)

var reticle: Reticle
var _meter: Meter
var _top_left: PanelContainer
var _pause_button: Button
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


func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC", "Microsoft JhengHei", "Noto Sans CJK JP", "sans-serif"])
	font.font_weight = 600
	# The web build has no system fonts: fall back to the bundled Chinese subset.
	font.fallbacks = [load("res://fonts/NotoSansTC-subset.ttf")]
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = 22

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)

	reticle = Reticle.new()
	reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)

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
	_pitch_menu = _panel(root)
	_pitch_menu.anchor_top = 1.0
	_pitch_menu.anchor_bottom = 1.0
	_pitch_menu.offset_left = 24.0
	_pitch_menu.offset_right = 330.0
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
	for st: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.07, 0.12, 0.85 if st == "pressed" else 0.72)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		_pause_button.add_theme_stylebox_override(st, sb)
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.pressed.connect(func() -> void: pause_pressed.emit())
	root.add_child(_pause_button)
	apply_layout(false, false)


## 直式（手機）與橫式的排版。portrait：畫面比寬還高；touch：有觸控螢幕，改顯示觸控說明與暫停鍵。
func apply_layout(portrait: bool, touch: bool) -> void:
	_portrait = portrait
	_touch = touch
	var m := 16.0 if portrait else 24.0
	_top_left.position = Vector2(m, m if portrait else 20.0)
	_count_label.add_theme_font_size_override("font_size", 28 if portrait else 30)
	_stats_label.add_theme_font_size_override("font_size", 16 if portrait else 18)

	_pause_button.visible = touch or portrait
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
	var pw := 520.0 if portrait else 600.0
	_pitch_label.offset_left = -pw * 0.5
	_pitch_label.offset_right = pw * 0.5
	_pitch_label.offset_top = -150.0 if portrait else -110.0
	_pitch_label.offset_bottom = _pitch_label.offset_top + 50.0
	_pitch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if portrait else TextServer.AUTOWRAP_OFF
	_pitch_label.add_theme_font_size_override("font_size", 28 if portrait else 34)

	# 擊球數據：直式放在上方天空的位置，橫式放在右側
	if portrait:
		_hit_panel.anchor_left = 0.0
		_hit_panel.anchor_right = 1.0
		_hit_panel.anchor_top = 0.0
		_hit_panel.anchor_bottom = 0.0
		_hit_panel.offset_left = m
		_hit_panel.offset_right = -m
		_hit_panel.offset_top = 205.0
		_hit_panel.offset_bottom = 205.0
		_hit_panel.grow_vertical = Control.GROW_DIRECTION_END
		_hit_label.add_theme_font_size_override("font_size", 20)
	else:
		_hit_panel.anchor_left = 1.0
		_hit_panel.anchor_right = 1.0
		_hit_panel.anchor_top = 0.5
		_hit_panel.anchor_bottom = 0.5
		_hit_panel.offset_left = -380.0
		_hit_panel.offset_right = -24.0
		_hit_panel.offset_top = -170.0
		_hit_panel.offset_bottom = 120.0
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
	var mw := 440.0 if portrait else 520.0
	_meter.offset_left = -mw * 0.5
	_meter.offset_right = mw * 0.5
	_meter.offset_top = -230.0 if portrait else -190.0
	_meter.offset_bottom = _meter.offset_top + 60.0

	# 球種選單
	_pitch_menu.offset_left = m
	_pitch_menu.offset_right = m + 306.0
	_pitch_menu.offset_top = -190.0 if portrait else -110.0
	_pitch_menu.offset_bottom = _pitch_menu.offset_top + 22.0
	if not _pitch_items.is_empty():
		set_pitch_menu(_pitch_items, _pitch_selected)

	# 操作說明：觸控裝置只講點畫面怎麼玩
	_help_label.add_theme_font_size_override("font_size", 16)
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


const HELP_BAT := "滑鼠 瞄準擊球點　左鍵 / 空白鍵 揮棒　WASD / 方向鍵 移動站位（兩球之間）　X 回到預設站位\n1 / 2 / 3 難度　B 換左右打　P 換左右投　H 進壘點提示　Z 好球帶　R 重置統計　Esc 暫停"
const HELP_BAT_TOUCH := "點一下畫面＝往點的位置揮棒，點的那一刻就是揮棒時機\n右上「暫停」可以換難度、左右打與投手"
const HELP_PITCH_TOUCH := "點左下選球種　點畫面瞄準進壘點並開始投球\n時機條跑到綠色區再點一下出手　右上「暫停」可換設定"
const HELP_PITCH := "1–5 / 滾輪 選球種　滑鼠 瞄準進壘點　左鍵 / 空白鍵 開始投球，再按一次出手\nB 換左右打　P 換左右投　Z 好球帶　R 重置統計　Esc 暫停"


func set_role(pitching: bool) -> void:
	_pitching = pitching
	if _touch:
		_help_label.text = HELP_PITCH_TOUCH if pitching else HELP_BAT_TOUCH
	else:
		_help_label.text = HELP_PITCH if pitching else HELP_BAT
	if not pitching:
		_meter.visible = false
		_pitch_menu.visible = false


func set_meter(show: bool, value: float, locked: float, sweet: float) -> void:
	_meter.visible = show and _pitching
	_meter.value = value
	_meter.locked = locked
	_meter.sweet = sweet
	_meter.queue_redraw()


func set_pitch_menu_visible(show: bool) -> void:
	_pitch_menu.visible = show and _pitching


## items：球種定義（name / mph / color），selected：目前選的索引。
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
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.1)
	hover.set_corner_radius_all(6)
	for i in items.size():
		var def: Dictionary = items[i]
		var b := Button.new()
		var sel := i == selected
		b.text = "%s %d  %s　%d mph" % ["▶" if sel else "  ", i + 1, def["name"], roundi(float(def["mph"]))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 40 if (_touch or _portrait) else 28)
		b.add_theme_font_size_override("font_size", 21 if sel else 19)
		var col: Color = def["color"]
		var fc := col.lerp(Color.WHITE, 0.25) if sel else Color(0.8, 0.83, 0.88, 0.85)
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, fc)
		b.add_theme_stylebox_override("normal", empty)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("focus", empty)
		b.pressed.connect(func() -> void: pitch_selected.emit(i))
		_pitch_menu_box.add_child(b)


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.12, 0.72)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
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
	if pitching:
		var np: int = st["pitches"]
		var spct := "--" if np == 0 else "%d%%" % roundi(100.0 * float(st["strike_pitches"]) / np)
		_stats_label.text = "面對打者 %d　被安打 %d　被全壘打 %d\n三振 %d　保送 %d　用球數 %d　好球率 %s" % [st["pa"], st["hits"], st["hr"], st["k"], st["bb"], np, spct]
		return
	var ab: int = st["ab"]
	var avg := "---" if ab == 0 else ("%.3f" % (float(st["hits"]) / ab)).trim_prefix("0")
	var ev_n: int = st["ev_n"]
	var ev := "--" if ev_n == 0 else "%.1f" % (float(st["ev_sum"]) / ev_n)
	_stats_label.text = "打席 %d　打擊率 %s　安打 %d　全壘打 %d\n三振 %d　保送 %d　平均擊球初速 %s mph" % [st["pa"], avg, st["hits"], st["hr"], st["k"], st["bb"], ev]


func set_settings(text: String) -> void:
	_settings_label.text = text


func set_pitch_info(text: String, color: Color) -> void:
	_pitch_label.text = text
	_pitch_label.modulate = Color(color.r, color.g, color.b, 1.0).lerp(Color.WHITE, 0.35)


func show_hit_info(text: String) -> void:
	_hit_label.text = text
	_hit_panel.visible = true


func hide_hit_info() -> void:
	_hit_panel.visible = false


func show_banner(text: String, color: Color, sub := "", big := false) -> void:
	if _banner_tween:
		_banner_tween.kill()
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	var fs := (96 if big else 68) if _portrait else (128 if big else 88)
	_banner.add_theme_font_size_override("font_size", fs)
	_sub_banner.text = sub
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


func flash(strength := 0.6) -> void:
	_flash.color.a = strength
	var t := create_tween().set_ignore_time_scale()
	t.tween_property(_flash, "color:a", 0.0, 0.35)
