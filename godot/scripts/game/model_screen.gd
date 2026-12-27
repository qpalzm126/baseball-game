extends "res://scripts/game/overlay_screen.gd"
## 檢視球員 3D 模型的頁面：拖曳轉圈、雙指或滾輪縮放、看全身或臉、換動作、換人。3D 的部分在 model_view.gd。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const ModelView := preload("res://scripts/game/model_view.gd")

const MAX_PIXELS := 1.5e6              # 手機螢幕像素很多，最多畫這麼多

var _view: ModelView
var _ids: Array = []                   # ◀ ▶ 換人的順序
var _id := ""


## 顯示 3D 畫面，並把手指和滑鼠的動作換成鏡頭的動作。
class Stage extends TextureRect:
	const TURN := 3.6                  # 拖過整個畫面高度轉多少（弧度）
	const DOUBLE := 0.3                # 點兩下最多隔幾秒
	var view: ModelView
	var _fingers := {}                 # 手指編號 → 位置
	var _moved := 0.0
	var _speed := 0.0
	var _drag_usec := 0
	var _tap_usec := -1000000

	func _gui_input(event: InputEvent) -> void:
		if event.device == InputEvent.DEVICE_ID_EMULATION:      # 觸控另外處理，不要算兩次
			accept_event()
			return
		if event is InputEventScreenTouch:
			_touch(event.index, event.position, event.pressed and not event.canceled)
		elif event is InputEventScreenDrag:
			_drag(event.index, event.position)
		elif event is InputEventMouseButton:
			var step: float = 1.12 ** (event.factor if event.factor > 0.0 else 1.0)
			match event.button_index:
				MOUSE_BUTTON_LEFT:
					_touch(0, event.position, event.pressed)
				MOUSE_BUTTON_WHEEL_UP when event.pressed:
					view.zoom(step, _level(event.position))
				MOUSE_BUTTON_WHEEL_DOWN when event.pressed:
					view.zoom(1.0 / step, _level(event.position))
		elif event is InputEventMouseMotion:
			if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
				view.pan(event.relative.y / (size.y * 0.5))
			elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_drag(0, event.position)
		elif event is InputEventMagnifyGesture:                 # Mac 觸控板
			view.zoom(event.factor, _level(event.position))
		elif event is InputEventPanGesture:
			view.zoom(1.03 ** -event.delta.y, _level(event.position))
		else:
			return
		accept_event()

	## 畫面上的高度：1 是最上面、-1 是最下面。
	func _level(at: Vector2) -> float:
		return 1.0 - 2.0 * at.y / size.y

	func _touch(finger: int, at: Vector2, down: bool) -> void:
		if down:
			if _fingers.is_empty():
				_moved = 0.0
			else:
				_moved = INF                # 雙指操作不算點一下
			_fingers[finger] = at
			_speed = 0.0
			view.spin = 0.0
			return
		_fingers.erase(finger)
		if not _fingers.is_empty():
			return
		var now := Time.get_ticks_usec()
		if _moved < 12.0:
			if now - _tap_usec < DOUBLE * 1e6:
				view.look_at_part("body")
				now = -1000000
			_tap_usec = now
		elif now - _drag_usec < 60000:       # 還在動的時候放手，順勢多轉一點
			view.spin = clampf(_speed, -9.0, 9.0)

	func _drag(finger: int, at: Vector2) -> void:
		if not _fingers.has(finger):
			return
		var by: Vector2 = at - _fingers[finger]
		if _fingers.size() == 1:
			_moved += by.length()
			var angle := by * TURN / size.y
			view.orbit(angle)
			var now := Time.get_ticks_usec()
			_speed = lerpf(_speed, angle.x / maxf((now - _drag_usec) * 1e-6, 0.004), 0.4)
			_drag_usec = now
			_fingers[finger] = at
			return
		var old := _pair()
		_fingers[finger] = at
		var new := _pair()
		view.zoom(new[1] / maxf(old[1], 1.0), _level(new[0]))
		view.pan((new[0].y - old[0].y) / (size.y * 0.5))

	## 前兩根手指的 [中點, 距離]。
	func _pair() -> Array:
		var p := _fingers.values()
		return [(p[0] + p[1]) * 0.5, (p[0] as Vector2).distance_to(p[1])]


func _ready() -> void:
	super()
	layer = 12                         # 蓋在組隊畫面和養成頁上
	_view = ModelView.new()
	add_child(_view)
	closed.connect(_view.rest)


## ids：可以用 ◀ ▶ 換的球員，要包含 id。
func open(id: String, ids: Array) -> void:
	_id = id
	_ids = ids
	_view.restart()
	_view.show_card(CardRules.card(id))
	open_page()


func _step(dir: int) -> void:
	_id = _ids[posmod(_ids.find(_id) + dir, _ids.size())]
	_view.show_card(CardRules.card(_id))
	rebuild()


func _build(page: VBoxContainer) -> void:
	var c := CardRules.card(_id)
	var rarity := CardRules.rarity_of(c)
	var head := hbox(10)
	var back := button("← 返回", _back)
	back.name = "Back"
	head.add_child(back)
	var who := vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(label(c["name"], 24 if _portrait else 28))
	who.add_child(label("#%d　%s　%s" % [c["no"], rarity, CardRules.Data.LEAGUES[c["league"]]["name"]], 16, CardRules.RARITY_COLORS[rarity].lightened(0.35)))
	head.add_child(who)
	if _ids.size() > 1:
		for dir: int in [-1, 1]:
			var b := button("◀" if dir < 0 else "▶", _step.bind(dir))
			b.name = "Prev" if dir < 0 else "Next"
			b.custom_minimum_size.x = 56
			head.add_child(b)
	page.add_child(head)
	var stage := Stage.new()
	stage.name = "Stage"
	stage.view = _view
	stage.texture = _view.get_texture()
	stage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage.stretch_mode = TextureRect.STRETCH_SCALE
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.resized.connect(_fit.bind(stage))
	page.add_child(stage)
	var touch := DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	var hint := label("拖曳轉圈，雙指縮放，點兩下還原" if touch else "拖曳轉圈，滾輪縮放，右鍵拖曳上下移動，點兩下還原", 15, DIM, false, true)
	page.add_child(hint)
	var poses := hbox(6)
	for a: String in ModelView.actions(c):
		var b := button(ModelView.NAMES[a], func() -> void:
			_view.play(a)
			rebuild(), a == _view.action, 18)
		b.name = "Pose_" + a
		poses.add_child(b)
	var shots := hbox(6)
	for s: Array in [["body", "全身"], ["head", "臉部"]]:
		var b := button(s[1], _view.look_at_part.bind(s[0]), false, 18)
		b.name = "Look_" + s[0]
		shots.add_child(b)
	var spin := button("自動轉", func() -> void:
		_view.auto_turn = not _view.auto_turn
		rebuild(), _view.auto_turn, 18)
	spin.name = "Spin"
	shots.add_child(spin)
	for row: HBoxContainer in [poses, shots]:
		for b: Button in row.get_children():
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _portrait:
		page.add_child(poses)
		page.add_child(shots)
	else:                              # 橫式：排成一列，留多一點高度給人物
		var row := hbox(28)
		poses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		poses.size_flags_stretch_ratio = 1.8
		shots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(poses)
		row.add_child(shots)
		page.add_child(row)


## 3D 畫面的解析度跟著它在螢幕上的大小。
func _fit(stage: Control) -> void:
	var px := stage.size * get_viewport().get_stretch_transform().get_scale()
	px *= minf(1.0, sqrt(MAX_PIXELS / maxf(px.x * px.y, 1.0)))
	if px.x >= 16.0 and px.y >= 16.0:
		_view.size = Vector2i(px)
