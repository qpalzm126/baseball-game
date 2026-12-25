extends CanvasLayer
## 打擊教學的畫面：第一次玩時問要不要學、每一步的說明卡，以及結束時的按鈕。

signal accepted
signal declined
signal skipped
signal finished

const UiFont := preload("res://scripts/game/ui_font.gd")
const Tutorial := preload("res://scripts/game/batting_tutorial.gd")
const ACCENT := Color("f59e0b")

var _root: Control
var _ask: Control
var _card: PanelContainer
var _title: Label
var _note: Label
var _text: Label
var _button: Button
var _shown := ""


func _ready() -> void:
	layer = 11
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = UiFont.make(600)
	theme.default_font_size = 22
	_root.theme = theme
	add_child(_root)
	_build_ask()
	_build_card()
	close()


func close() -> void:
	_ask.visible = false
	_card.visible = false
	_shown = ""


func ask() -> void:
	_ask.visible = true


func asking() -> bool:
	return _ask.visible


func apply_layout(portrait: bool) -> void:
	# 直式放在下方蓋住操作說明，橫式放在上方中間
	_card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if portrait else Control.PRESET_CENTER_TOP)
	_card.offset_left = 12.0 if portrait else -330.0
	_card.offset_right = -12.0 if portrait else 330.0
	_card.offset_top = -136.0 if portrait else 20.0
	_card.offset_bottom = -10.0 if portrait else 146.0
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN if portrait else Control.GROW_DIRECTION_END


func show_step(t: Tutorial, touch: bool, aims: bool) -> void:
	var body := t.text(touch, aims)
	var key := "%d%s%s" % [t.step, body, t.note]
	if key == _shown:
		return
	_shown = key
	var done := t.step == Tutorial.Step.DONE
	_title.text = t.TITLES[t.step] if done else "打擊教學 %d / %d　%s" % [t.step + 1, Tutorial.Step.DONE, t.TITLES[t.step]]
	_note.text = t.note
	_note.visible = t.note != ""
	_text.text = body
	_button.text = "開始" if done else "略過"
	_card.visible = true


func _style(color: Color, margin: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(margin)
	return sb


func _make_button(text: String, main: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 52)
	var color := ACCENT if main else Color(1, 1, 1, 0.14)
	b.add_theme_stylebox_override("normal", _style(color, 12.0))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.12), 12.0))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.12), 12.0))
	if main:
		for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Color(0.1, 0.07, 0.02))
	b.pressed.connect(cb)
	return b


func _build_ask() -> void:
	_ask = ColorRect.new()
	(_ask as ColorRect).color = Color(0, 0, 0, 0.6)
	_ask.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_ask)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ask.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.06, 0.11, 0.95), 28.0))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = Vector2(400, 0)
	panel.add_child(col)
	var title := Label.new()
	title.text = "第一次打擊？"
	title.add_theme_font_size_override("font_size", 36)
	col.add_child(title)
	var body := Label.new()
	body.text = "花一分鐘用慢球學會抓時機、選球、專注和猜球。之後在「操作說明」裡可以再看一次。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body)
	col.add_child(_make_button("先學打擊", true, func() -> void: accepted.emit()))
	col.add_child(_make_button("直接開始", false, func() -> void: declined.emit()))


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _style(Color(0.03, 0.06, 0.11, 0.88), 14.0))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE    # 點說明卡也算揮棒
	_root.add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", ACCENT)
	col.add_child(_title)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 20)
	_note.add_theme_color_override("font_color", Color("86efac"))
	col.add_child(_note)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	_button = _make_button("略過", false, func() -> void:
		if _button.text == "開始":
			finished.emit()
		else:
			skipped.emit())
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.custom_minimum_size = Vector2(80, 52)
	row.add_child(_button)
