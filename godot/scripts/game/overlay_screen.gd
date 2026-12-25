extends CanvasLayer
## 蓋在主選單上面的全螢幕頁面的共用部分：主題、小元件、直式橫式切換。頁面內容由子類別的 _build() 產生。

signal opened
signal closed

const UiFont := preload("res://scripts/game/ui_font.gd")
const ACCENT := Color("f59e0b")
const DIM := Color(0.72, 0.78, 0.87)
const BAD := Color("f87171")
const GOOD := Color("4ade80")

var _portrait := false
var _root: Control
var _cover := 0.95          # 底色多不透明


func _ready() -> void:
	layer = 11
	visible = false
	var theme := Theme.new()
	theme.default_font = UiFont.make(700)
	theme.default_font_size = 20
	for st: Array in [["normal", 0.1], ["hover", 0.2], ["pressed", 0.3], ["disabled", 0.04]]:
		theme.set_stylebox(st[0], "Button", flat(Color(1, 1, 1, st[1])))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = theme
	add_child(_root)


func apply_layout(portrait: bool) -> void:
	if portrait == _portrait:
		return
	_portrait = portrait
	if visible:
		rebuild()


func open_page() -> void:
	visible = true
	opened.emit()
	rebuild()


func close() -> void:
	visible = false
	for c in _root.get_children():
		c.queue_free()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()


## Esc 的動作，子類別可以改成回上一頁。
func _back() -> void:
	close()


## 子類別把內容放進 page。
func _build(_page: VBoxContainer) -> void:
	pass


func rebuild() -> void:
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.06, 0.11, _cover)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14 if _portrait else 28)
	_root.add_child(margin)
	var page := vbox(12)
	margin.add_child(page)
	_build(page)


# ---------------------------------------------------------------- 小元件

static func flat(color: Color, radius := 10, margin := 14, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(2)
	return sb


static func label(text: String, font_size := 20, color := Color.WHITE, wrap := false, center := false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## on：主要動作，用橘色底。
static func button(text: String, cb: Callable, on := false, font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", font_size)
	if on:
		b.add_theme_stylebox_override("normal", flat(ACCENT))
		b.add_theme_stylebox_override("hover", flat(ACCENT.lightened(0.15)))
		b.add_theme_stylebox_override("pressed", flat(ACCENT.darkened(0.15)))
		for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color(0.1, 0.07, 0.02))
	b.pressed.connect(cb)
	return b


## 整塊可以按的面板：內容放進回傳的 [按鈕, 內容容器]。高度跟著內容長。
static func tile(cb: Callable, color: Color, border := Color.TRANSPARENT) -> Array:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS    # 在清單裡按住拖曳時，讓外層可以捲動
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", flat(color, 12, 14, border))
	b.add_theme_stylebox_override("hover", flat(color.lightened(0.08), 12, 14, border))
	b.add_theme_stylebox_override("pressed", flat(color.lightened(0.16), 12, 14, border))
	b.add_theme_stylebox_override("disabled", flat(Color(color, color.a * 0.6), 12, 14, border))
	b.pressed.connect(cb)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	for side: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	b.add_child(m)
	var v := vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var fit := func() -> void: b.custom_minimum_size.y = m.get_combined_minimum_size().y
	m.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return [b, v]


static func panel(content: Control, color := Color(1, 1, 1, 0.06), margin := 18, border := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS      # 按住面板拖曳時，讓外層可以捲動
	p.add_theme_stylebox_override("panel", flat(color, 12, margin, border))
	p.add_child(content)
	return p


static func hbox(separation := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func vbox(separation := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func scroller() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return s


## 置中、寬度固定的一欄，太高時可以捲（結果、詳細說明這種不用滿版的頁面）。
func centered(page: VBoxContainer, width := 760.0) -> VBoxContainer:
	var scroll := scroller()                       # 內容比畫面高時（橫拿手機）可以捲，按鈕才不會跑到畫面外
	page.add_child(scroll)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var col := vbox(14)
	col.custom_minimum_size = Vector2(minf(width, 508.0) if _portrait else width, 0)
	center.add_child(col)
	return col


static func star_text(got: Array) -> String:
	return "".join(got.map(func(on: bool) -> String: return "★" if on else "☆"))
