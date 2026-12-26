extends Control
## 設定的選項清單：在設定鈕上按下就展開，按著拖到想要的選項放開即套用。
## 只點一下不拖的話清單留著，再點選項（或點旁邊關掉）。

const Look := preload("res://scripts/game/ui_look.gd")
const ROW := 46.0
const PAD := 8.0
const MIN_WIDTH := 190.0
const TAP_MOVE := 10.0                 # 按下後移動不到這個距離、時間又短，當成點一下
const TAP_MS := 300
const EDGE := 8.0

var _names: Array = []
var _current := -1
var _hover := -1
var _on_pick := Callable()
var _box := Rect2()
var _anchor: Control
var _press_at := Vector2.ZERO
var _press_ms := 0
var _panel := Look.panel(Color(0.055, 0.09, 0.16, 0.97), 12.0, PAD)
var _backing := StyleBoxFlat.new()
var _lit := Look.button(Look.ACCENT, "normal", 9.0)


func _ready() -> void:
	_backing.bg_color = Color(0.05, 0.08, 0.14)
	_backing.set_corner_radius_all(12)
	_backing.shadow_color = Color(0, 0, 0, 0.45)
	_backing.shadow_size = 10
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


## 在 anchor 上展開，目前的選項疊在 anchor 上，往上下拖一點就是相鄰的選項。
## on_pick(index) 在選了跟目前不同的選項時呼叫。press_at：按下的位置。
## 這裡收的位置都是 anchor.get_global_rect() 那個座標系。
func open(anchor: Control, names: Array, current: int, on_pick: Callable, press_at: Vector2) -> void:
	_anchor = anchor
	_names = names
	_current = current
	_on_pick = on_pick
	_press_at = press_at
	_press_ms = Time.get_ticks_msec()
	var font := get_theme_default_font()
	var width := maxf(MIN_WIDTH, anchor.size.x)
	for n: String in names:
		width = maxf(width, font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 56.0)
	var at := _local(anchor.get_global_rect().get_center())
	var box_size := Vector2(width, names.size() * ROW + PAD * 2.0)
	var top := at.y - PAD - (maxi(current, 0) + 0.5) * ROW
	_box = Rect2(Vector2(clampf(at.x - width * 0.5, EDGE, maxf(EDGE, size.x - width - EDGE)), clampf(top, EDGE, maxf(EDGE, size.y - box_size.y - EDGE))), box_size)
	_hover = _row_at(_local(press_at))
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	_anchor = null
	_on_pick = Callable()


## 按著拖的時候由設定鈕轉過來。
func drag(at: Vector2) -> void:
	var row := _row_at(_local(at))
	if row != _hover:
		_hover = row
		queue_redraw()


## 放開。只點一下（沒拖、時間短）時清單留著等下一次點。
func release(at: Vector2) -> void:
	if at.distance_to(_press_at) < TAP_MOVE and Time.get_ticks_msec() - _press_ms < TAP_MS and _anchor and _anchor.get_global_rect().has_point(at):
		return
	_choose(_row_at(_local(at)))


func _choose(row: int) -> void:
	var pick := _on_pick
	var changed := row >= 0 and row != _current
	close()
	if changed:
		pick.call(row)


func _local(global_at: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * global_at


func _row_at(at: Vector2) -> int:
	if not _box.has_point(at):
		return -1
	return clampi(int((at.y - _box.position.y - PAD) / ROW), 0, _names.size() - 1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		drag(get_global_transform() * (event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_choose(_row_at((event as InputEventMouseButton).position))
	accept_event()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_style_box(_backing, _box)       # 面板本身半透明，底下的設定列會透上來
	draw_style_box(_panel, _box)
	var font := get_theme_default_font()
	for i in _names.size():
		var row := Rect2(_box.position + Vector2(PAD, PAD + i * ROW), Vector2(_box.size.x - PAD * 2.0, ROW))
		if i == _hover:
			draw_style_box(_lit, row.grow(-2.0))
		var color := Look.INK if i == _hover else (Look.ACCENT if i == _current else Color(0.92, 0.94, 0.97))
		var text: String = ("● " if i == _current else "") + str(_names[i])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, row.position + Vector2((row.size.x - w) * 0.5, ROW * 0.5 + 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)
