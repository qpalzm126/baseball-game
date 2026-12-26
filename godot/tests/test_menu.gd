extends SceneTree
## 選單設定的選項清單。執行：godot --headless --path godot -s res://tests/test_menu.gd

const Menu := preload("res://scripts/game/menu.gd")

var failures := 0
var menu: Menu
var changes: Array = []


func _init() -> void:
	menu = Menu.new()
	root.add_child(menu)
	menu.setting_changed.connect(func(key: String, value: Variant) -> void: changes.append([key, value]))
	_run.call_deferred()


func _run() -> void:
	await process_frame
	await process_frame
	menu.show_pause()
	await process_frame
	await process_frame
	var button: Button = menu._value_buttons["difficulty"][-1]
	var at := button.get_global_rect().get_center()
	_check(int(menu.settings["difficulty"]) == 1, "starts on standard")

	_mouse(at, true)
	_check(menu._picker.is_open(), "press opens the list")
	_move(_row(2))
	_mouse(_row(2), false)
	await process_frame
	_check(not menu._picker.is_open(), "release closes the list")
	_check(changes == [["difficulty", 2]], "drag down one row picks the next option: %s" % [changes])

	changes.clear()
	_mouse(at, true)
	_mouse(at, false)
	await process_frame
	_check(menu._picker.is_open(), "a tap leaves the list open")
	_check(changes.is_empty(), "a tap changes nothing")
	_mouse(_row(0), true)
	_mouse(_row(0), false)
	await process_frame
	_check(changes == [["difficulty", 0]], "then tapping a row picks it: %s" % [changes])

	changes.clear()
	_mouse(at, true)
	_mouse(at, false)
	await process_frame
	_mouse(Vector2(8, 8), true)
	_mouse(Vector2(8, 8), false)
	await process_frame
	_check(not menu._picker.is_open() and changes.is_empty(), "tapping outside closes without a change")

	changes.clear()
	menu.settings["difficulty"] = 2
	menu._refresh_values()
	var aids: Button = menu._value_buttons["aids"][-1]
	_check(aids.text == "職業不提供", "pro shows aids as unavailable")
	menu._cycle("aids", 1)
	_check(changes.is_empty(), "aids cannot change on pro")
	menu._cycle("tempo", 1)
	menu._cycle("tempo", 1)
	menu._cycle("tempo", 1)
	_check(changes == [["tempo", 1], ["tempo", 2], ["tempo", 0]], "tempo cycles through its options: %s" % [changes])
	menu.settings["mode"] = 1
	menu.settings["batter_side"] = 0
	changes.clear()
	menu._cycle("batter_side", 1)
	_check(changes == [["batter_side", -1]], "practice has only left and right: %s" % [changes])

	print("ALL PASSED (0 failures)" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)


## 清單第 i 列的中心。
func _row(i: int) -> Vector2:
	var box: Rect2 = menu._picker._box
	return menu._picker.get_global_transform() * (box.position + Vector2(box.size.x * 0.5, menu._picker.PAD + (i + 0.5) * menu._picker.ROW))


func _mouse(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(e, true)


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
