extends Control
## 打擊時的「專注」和「猜球」按鈕，以及專注時的藍色畫面。

signal focus_pressed
signal guess_picked(which: int)      # Extras.Guess；再點一次同一個是取消，由接收的人處理

const Look := preload("res://scripts/game/ui_look.gd")
const Extras := preload("res://scripts/game/batting_extras.gd")
const TINT := Color(0.15, 0.4, 1.0, 0.16)

var _focus: Button
var _guesses: Array[Button] = []     # 速球、變化球、變速球
var _guess_title: Label
var _tint: ColorRect
var _keys := true
var _shown := []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint = ColorRect.new()
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.color = Color(TINT, 0.0)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tint)
	_focus = _button(func() -> void: focus_pressed.emit())
	for which: int in [Extras.Guess.FAST, Extras.Guess.BREAKING, Extras.Guess.CHANGE]:
		_guesses.append(_button(func() -> void: guess_picked.emit(which)))
	_guess_title = Label.new()
	_guess_title.add_theme_font_size_override("font_size", 17)
	_guess_title.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95, 0.9))
	_guess_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_guess_title.add_theme_constant_override("outline_size", 4)
	_guess_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_guess_title.visible = false
	add_child(_guess_title)


func _button(on_press: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(on_press)
	b.visible = false
	add_child(b)
	return b


## 跟強打、觸擊同一排：直式放在右下（猜球在左下），橫式放在右側。
func apply_layout(portrait: bool, touch: bool) -> void:
	_keys = not (portrait or touch)
	_shown = []
	var m := 16.0 if portrait else 24.0
	var w := 130.0 if portrait or touch else 170.0
	var h := 56.0 if portrait else 52.0
	if portrait:
		_place(_focus, Control.PRESET_BOTTOM_RIGHT, -m - w, -324.0, w, h)
		# 三顆排成一列，寬度讓出右邊的觸擊按鈕
		for i in _guesses.size():
			_place(_guesses[i], Control.PRESET_BOTTOM_LEFT, m + i * 134.0, -262.0, 128.0, h)
		_place(_guess_title, Control.PRESET_BOTTOM_LEFT, m + 138.0, -350.0, 260.0, 22.0)
	else:
		_place(_focus, Control.PRESET_CENTER_RIGHT, -m - w, -154.0, w, h)
		for i in _guesses.size():
			_place(_guesses[i], Control.PRESET_CENTER_RIGHT, -m - w, 128.0 + i * 54.0, w, 48.0)
		_place(_guess_title, Control.PRESET_CENTER_RIGHT, -m - w, 104.0, w, 22.0)
	_guess_title.text = "猜下一球" + ("（V）" if _keys else "")


func _place(c: Control, preset: int, left: float, top: float, width: float, height: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = left
	c.offset_top = top
	c.offset_right = left + width
	c.offset_bottom = top + height


## 每幀呼叫，內容有變才重畫。odds：各類球路這一球的機率（索引是 Extras.Guess），空的就不顯示。
func sync(at_plate: bool, can_guess: bool, x: Extras, real_dt: float, odds := PackedFloat32Array()) -> void:
	_tint.color.a = move_toward(_tint.color.a, TINT.a if x.slowing else 0.0, real_dt * 0.8)
	_focus.visible = at_plate and not x.slowing
	for b: Button in _guesses:
		b.visible = at_plate and can_guess
	_guess_title.visible = at_plate and can_guess
	var percents := Array(odds).map(func(p: float) -> int: return roundi(p * 100.0))
	var now := [roundi(x.focus * 100.0), x.armed, x.guess, percents]
	if now == _shown:
		return
	_shown = now
	var full := x.focus >= 1.0
	_focus.text = "專注：下一球" if x.armed else (("專注！" + ("（F）" if _keys else "")) if full else "專注 %d%%" % now[0])
	_style(_focus, Color(0.1, 0.45, 1.0) if x.armed else (Color(0.1, 0.3, 0.75) if full else Look.NEUTRAL))
	for i in _guesses.size():
		var which := i + 1
		_guesses[i].text = Extras.GUESS_NAMES[which] + ("" if percents.is_empty() else " %d%%" % percents[which])
		_style(_guesses[i], Color(0.5, 0.2, 0.65) if x.guess == which else Look.NEUTRAL)


func _style(b: Button, color: Color) -> void:
	if b.get_meta("tint", Color.TRANSPARENT) != color:
		b.set_meta("tint", color)
		Look.dress(b, color)
