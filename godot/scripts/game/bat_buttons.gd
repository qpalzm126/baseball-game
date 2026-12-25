extends Control
## 打擊時的「專注」和「猜球」按鈕，以及專注時的藍色畫面。

signal focus_pressed
signal guess_pressed

const Extras := preload("res://scripts/game/batting_extras.gd")
const TINT := Color(0.15, 0.4, 1.0, 0.16)

var _focus: Button
var _guess: Button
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
	_focus = _button(focus_pressed)
	_guess = _button(guess_pressed)


func _button(sig: Signal) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(func() -> void: sig.emit())
	b.visible = false
	add_child(b)
	return b


## 跟強打、觸擊同一排：直式放在右下（猜球在左下），橫式放在右側。
func apply_layout(portrait: bool, touch: bool) -> void:
	_keys = not (portrait or touch)
	_shown = []
	var m := 16.0 if portrait else 24.0
	var w := 130.0 if portrait or touch else 170.0
	if portrait:
		_place(_focus, Control.PRESET_BOTTOM_RIGHT, -m - w, -324.0)
		_place(_guess, Control.PRESET_BOTTOM_LEFT, m, -262.0)
	else:
		_place(_focus, Control.PRESET_CENTER_RIGHT, -m - w, -154.0)
		_place(_guess, Control.PRESET_CENTER_RIGHT, -m - w, 106.0)
	for b: Button in [_focus, _guess]:
		b.offset_right = b.offset_left + w
		b.offset_bottom = b.offset_top + (56.0 if portrait else 52.0)


func _place(b: Button, preset: int, left: float, top: float) -> void:
	b.set_anchors_preset(preset)
	b.offset_left = left
	b.offset_top = top


## 每幀呼叫，內容有變才重畫。
func sync(at_plate: bool, can_guess: bool, x: Extras, real_dt: float) -> void:
	_tint.color.a = move_toward(_tint.color.a, TINT.a if x.slowing else 0.0, real_dt * 0.8)
	_focus.visible = at_plate and not x.slowing
	_guess.visible = at_plate and can_guess
	var now := [roundi(x.focus * 100.0), x.armed, x.guess]
	if now == _shown:
		return
	_shown = now
	var full := x.focus >= 1.0
	_focus.text = "專注：下一球" if x.armed else (("專注！" + ("（F）" if _keys else "")) if full else "專注 %d%%" % now[0])
	_style(_focus, Color(0.1, 0.45, 1.0, 0.95) if x.armed else (Color(0.1, 0.3, 0.75, 0.92) if full else Color(0.04, 0.07, 0.12, 0.72)))
	_guess.text = "猜：%s%s" % [Extras.GUESS_NAMES[x.guess], "（V）" if _keys else ""]
	_style(_guess, Color(0.5, 0.2, 0.65, 0.92) if x.guess > 0 else Color(0.04, 0.07, 0.12, 0.72))


func _style(b: Button, color: Color) -> void:
	for st: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.12) if st == "hover" else color
		sb.set_corner_radius_all(12)
		b.add_theme_stylebox_override(st, sb)
