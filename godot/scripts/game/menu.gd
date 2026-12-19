extends CanvasLayer
## 標題選單與暫停選單。選單只負責畫面和選項，實際設定由 main.gd 透過 signal 套用。

signal start_requested
signal resume_requested
signal restart_requested
signal main_menu_requested
signal setting_changed(key: String, value: Variant)

const ACCENT := Color("f59e0b")
const DIFFICULTY_NAMES := ["輕鬆", "標準", "職業"]

var settings := {"role": 0, "difficulty": 1, "batter_side": 1, "pitcher_hand": 1, "hint": false}

var _root: Control
var _title_page: Control
var _pause_page: Control
var _help_panel: PanelContainer
var _value_labels := {}
var _font: Font
var _start_button: Button
var _kicker: Label
var _sub: Label
var _help_text: Label
var _hint_rows: Array[Control] = []
var _portrait := false
var _touch := false

const HELP_BAT := "打擊模式\n\n滑鼠移動　瞄準擊球點\n左鍵／空白鍵　揮棒\nWASD／方向鍵　在打擊區內移動（兩球之間）\nX　回到預設站位\nEsc　暫停\n\n1 / 2 / 3　切換難度\nB　換左右打　P　換左右投\nH　進壘點提示　Z　好球帶\nR　重置統計\n\n小技巧：太早出棒會拉打、太晚會推打；\n打到球的下緣會飛得高，打到上半部是滾地球。\n站近本壘板好打外角、內角容易被塞；\n站前面能在變化球還沒變完前打到，但反應時間變短。"
const HELP_BAT_TOUCH := "打擊模式\n\n點一下畫面　往點的位置揮棒\n　（點的那一刻就是揮棒時機）\n右上「暫停」　換難度、左右打、投手\n\n小技巧：太早出棒會拉打、太晚會推打；\n打到球的下緣會飛得高，打到上半部是滾地球。\n橫拿手機畫面更寬，比較好瞄準。"
const HELP_PITCH_TOUCH := "投球模式\n\n點左下的球種清單　選球種\n點畫面　瞄準進壘點並開始投球\n再點一下　在時機條的綠色區出手\n右上「暫停」　換設定\n\n出手越準，球越快、控球越精準。\n小技巧：速球之後接變速球、\n把變化球投到好球帶邊緣最容易騙到揮空。"
const HELP_PITCH := "投球模式\n\n1–5／滾輪　選球種\n滑鼠移動　瞄準進壘點\n左鍵／空白鍵　開始投球\n再按一次　在時機條的綠色區出手\nEsc　暫停\n\n出手越準，球越快、控球越精準。\n小技巧：AI 打者會用速球的軌跡和上一球的速度去等球，\n速球之後接變速球、把變化球投到好球帶邊緣最容易騙到揮空。"


func _ready() -> void:
	layer = 10
	_font = _make_font()
	var theme := Theme.new()
	theme.default_font = _font
	theme.default_font_size = 24
	_style_buttons(theme)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = theme
	add_child(_root)

	_build_pages()


func _build_pages() -> void:
	_value_labels.clear()
	_hint_rows.clear()
	_title_page = _build_title_page()
	_root.add_child(_title_page)
	_pause_page = _build_pause_page()
	_root.add_child(_pause_page)
	_pause_page.visible = false
	_refresh_values()


## 直式（手機）與橫式切換時重建選單頁面，保留目前顯示的那一頁。
func apply_layout(portrait: bool, touch: bool) -> void:
	if portrait == _portrait and touch == _touch:
		return
	_portrait = portrait
	_touch = touch
	var title_shown := _title_page.visible
	var pause_shown := _pause_page.visible
	for page: Control in [_title_page, _pause_page]:
		_root.remove_child(page)
		page.queue_free()
	_build_pages()
	_title_page.visible = title_shown
	_pause_page.visible = pause_shown


static func _make_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang TC", "Heiti TC", "Noto Sans CJK TC", "Noto Sans TC", "Microsoft JhengHei", "Noto Sans CJK JP", "sans-serif"])
	font.font_weight = 700
	# 網頁版沒有系統字型，改用打包的中文字型子集
	if ResourceLoader.exists("res://fonts/NotoSansTC-subset.ttf"):
		font.fallbacks = [load("res://fonts/NotoSansTC-subset.ttf")]
	return font


func _style_buttons(theme: Theme) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.08)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.18)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(1, 1, 1, 0.12)
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(ACCENT, 0.5)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_color("font_color", "Button", Color(0.95, 0.96, 0.98))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)


func _panel_style(alpha := 0.78) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.11, alpha)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 32
	sb.content_margin_bottom = 32
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 24
	return sb


func _button(text: String, cb: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 62 if big else 52)
	if big:
		b.add_theme_font_size_override("font_size", 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = ACCENT
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 22
		b.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.bg_color = ACCENT.lightened(0.15)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("focus", sbh)
		b.add_theme_color_override("font_color", Color(0.1, 0.07, 0.02))
		b.add_theme_color_override("font_hover_color", Color(0.1, 0.07, 0.02))
		b.add_theme_color_override("font_focus_color", Color(0.1, 0.07, 0.02))
	b.pressed.connect(cb)
	return b


## 一列可切換的設定：名稱　◀ 值 ▶
func _selector(label: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(380, 52)
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(150, 0)
	name_label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.88))
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var prev := Button.new()
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(52, 52)
	prev.pressed.connect(_cycle.bind(key, -1))
	row.add_child(prev)
	var value := Label.new()
	value.custom_minimum_size = Vector2(124, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	if not _value_labels.has(key):
		_value_labels[key] = []
	_value_labels[key].append(value)
	var next := Button.new()
	next.text = "▶"
	next.custom_minimum_size = Vector2(52, 52)
	next.pressed.connect(_cycle.bind(key, 1))
	row.add_child(next)
	return row


func _build_title_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 左側漸層壓暗，讓文字在球場背景上清楚
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.04, 0.08, 0.85))
	grad.set_color(1, Color(0.02, 0.04, 0.08, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	if _portrait:
		# 直式：整個畫面壓暗，選單置中
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.modulate.a = 0.85
		grad.set_color(1, Color(0.02, 0.04, 0.08, 0.55))
	else:
		shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		shade.custom_minimum_size = Vector2(900, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(shade)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10 if _portrait else 12)
	if _portrait:
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		page.add_child(center)
		center.add_child(col)
	else:
		col.position = Vector2(90, 90)
		page.add_child(col)

	var kicker := Label.new()
	_kicker = kicker
	kicker.text = "BASEBALL  ·  打擊練習"
	kicker.add_theme_font_size_override("font_size", 22)
	kicker.add_theme_color_override("font_color", ACCENT)
	col.add_child(kicker)
	var title := Label.new()
	title.text = "全壘打大挑戰"
	title.add_theme_font_size_override("font_size", 62 if _portrait else 76)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("outline_size", 10)
	col.add_child(title)
	var sub := Label.new()
	_sub = sub
	sub.text = "真實物理的打擊手感：抓準時機，把球轟出全壘打牆！"
	sub.add_theme_font_size_override("font_size", 20)
	if _portrait:
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size = Vector2(400, 0)
	sub.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12 if _portrait else 26)
	col.add_child(gap)

	var start := _button("▶  開始打擊", func() -> void: start_requested.emit(), true)
	start.name = "Start"
	_start_button = start
	col.add_child(start)
	col.add_child(_selector("模式", "role"))
	col.add_child(_selector("難度", "difficulty"))
	col.add_child(_selector("打者", "batter_side"))
	col.add_child(_selector("投手", "pitcher_hand"))
	var hint_row := _selector("進壘點提示", "hint")
	_hint_rows.append(hint_row)
	col.add_child(hint_row)
	col.add_child(_button("操作說明", func() -> void: _help_panel.visible = not _help_panel.visible))
	if not OS.has_feature("web"):
		col.add_child(_button("離開遊戲", func() -> void: get_tree().quit()))

	_help_panel = PanelContainer.new()
	_help_panel.add_theme_stylebox_override("panel", _panel_style(0.85))
	if _portrait:
		# 直式：說明蓋在選單上，點一下關掉
		_help_panel.set_anchors_preset(Control.PRESET_CENTER)
		_help_panel.anchor_left = 0.0
		_help_panel.anchor_right = 1.0
		_help_panel.offset_left = 16
		_help_panel.offset_right = -16
		_help_panel.offset_top = -300
		_help_panel.offset_bottom = 300
		_help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		_help_panel.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed:
				_help_panel.visible = false)
	else:
		_help_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_help_panel.anchor_left = 1.0
		_help_panel.anchor_right = 1.0
		_help_panel.anchor_top = 0.5
		_help_panel.anchor_bottom = 0.5
		_help_panel.offset_left = -620
		_help_panel.offset_right = -80
		_help_panel.offset_top = -240
		_help_panel.offset_bottom = 240
		_help_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var help := Label.new()
	help.add_theme_font_size_override("font_size", 19 if _portrait else 20)
	if _portrait:
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_text = help
	_help_panel.add_child(help)
	_help_panel.visible = false
	page.add_child(_help_panel)
	_refresh_values()
	return page


func _build_pause_page() -> Control:
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := Label.new()
	title.text = "暫停"
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var resume := _button("▶  繼續", func() -> void: resume_requested.emit(), true)
	resume.name = "Resume"
	col.add_child(resume)
	# 手機沒有鍵盤快捷鍵，常用設定也放在暫停選單
	col.add_child(_selector("難度", "difficulty"))
	col.add_child(_selector("打者", "batter_side"))
	col.add_child(_selector("投手", "pitcher_hand"))
	var hint_row := _selector("進壘點提示", "hint")
	_hint_rows.append(hint_row)
	col.add_child(hint_row)
	col.add_child(_button("重新開始（清除統計）", func() -> void: restart_requested.emit()))
	col.add_child(_button("回到主選單", func() -> void: main_menu_requested.emit()))
	return page


func _cycle(key: String, dir: int) -> void:
	match key:
		"difficulty":
			settings[key] = wrapi(int(settings[key]) + dir, 0, 3)
		"role":
			settings[key] = 1 - int(settings[key])
		"batter_side", "pitcher_hand":
			settings[key] = -int(settings[key])
		"hint":
			settings[key] = not bool(settings[key])
	_refresh_values()
	setting_changed.emit(key, settings[key])


func _set_value(key: String, text: String) -> void:
	for l: Label in _value_labels.get(key, []):
		l.text = text


func _refresh_values() -> void:
	if _value_labels.is_empty():
		return
	var pitching := int(settings["role"]) == 1
	_set_value("role", "投球" if pitching else "打擊")
	_set_value("difficulty", DIFFICULTY_NAMES[int(settings["difficulty"])])
	_start_button.text = "▶  開始投球" if pitching else "▶  開始打擊"
	_kicker.text = "BASEBALL  ·  投球對決" if pitching else "BASEBALL  ·  打擊練習"
	_sub.text = "換你站上投手丘：配好球種、投準位置，三振 AI 打者！" if pitching else "真實物理的打擊手感：抓準時機，把球轟出全壘打牆！"
	if _touch:
		_help_text.text = HELP_PITCH_TOUCH if pitching else HELP_BAT_TOUCH
	else:
		_help_text.text = HELP_PITCH if pitching else HELP_BAT
	for row in _hint_rows:
		row.visible = not pitching   # 進壘點提示只用在打擊
	_set_value("batter_side", "右打" if int(settings["batter_side"]) > 0 else "左打")
	_set_value("pitcher_hand", "右投" if int(settings["pitcher_hand"]) > 0 else "左投")
	_set_value("hint", "開" if bool(settings["hint"]) else "關")


func sync(new_settings: Dictionary) -> void:
	settings.merge(new_settings, true)
	_refresh_values()


func show_title() -> void:
	_title_page.visible = true
	_pause_page.visible = false
	_help_panel.visible = false
	visible = true
	_title_page.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_title_page, "modulate:a", 1.0, 0.4)
	(_title_page.find_child("Start", true, false) as Button).grab_focus.call_deferred()


func show_pause() -> void:
	_title_page.visible = false
	_pause_page.visible = true
	visible = true
	(_pause_page.find_child("Resume", true, false) as Button).grab_focus.call_deferred()


func hide_menu() -> void:
	visible = false
