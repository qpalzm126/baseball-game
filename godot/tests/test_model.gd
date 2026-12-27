extends SceneTree
## 看球員 3D 模型的頁面：手勢、鏡頭範圍、每張卡的每個動作。執行：godot --headless --path godot -s res://tests/test_model.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const ModelScreen := preload("res://scripts/game/model_screen.gd")
const ModelView := preload("res://scripts/game/model_view.gd")

var failures := 0
var page: ModelScreen
var view: ModelView


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1080, 608)
	page = ModelScreen.new()
	root.add_child(page)
	view = page._view
	var ids: Array = Rules.Data.CARDS.map(func(c: Dictionary) -> String: return c["id"])
	page.open(ids[0], ids)
	await _frames(3)
	await _test_mouse()
	await _test_fingers()
	await _test_limits()
	await _test_cards(ids)
	page.close()
	await _frames(2)
	expect(view._who == null and view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "關掉頁面後不再畫 3D")
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _middle() -> Vector2:
	return (page.find_child("Stage", true, false) as Control).get_global_rect().get_center()


func _mouse(at: Vector2, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.global_position = at
	e.pressed = down
	root.push_input(e, true)


func _finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func _slide(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = at
	root.push_input(e, true)


func _test_mouse() -> void:
	var at := _middle()
	var turn := view._turn
	var pitch := view.pitch
	_mouse(at, MOUSE_BUTTON_LEFT, true)
	var move := InputEventMouseMotion.new()
	move.position = at + Vector2(80, 40)
	move.global_position = move.position
	move.relative = Vector2(80, 40)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	expect(view._turn > turn and view.pitch > pitch, "滑鼠拖曳會轉身，也會抬高鏡頭")
	_mouse(at + Vector2(80, 40), MOUSE_BUTTON_LEFT, false)
	var far := view.dist
	_mouse(at, MOUSE_BUTTON_WHEEL_UP, true)
	expect(view.dist < far, "滾輪往前是拉近")
	for i in 2:
		_mouse(at, MOUSE_BUTTON_LEFT, true)
		_mouse(at, MOUSE_BUTTON_LEFT, false)
	await _frames(2)
	expect(is_equal_approx(view.dist, far), "點兩下回到全身")


func _test_fingers() -> void:
	var at := _middle()
	var turn := view._turn
	view.spin = 0.0
	var far := view.dist
	_finger(0, at + Vector2(0, -40), true)
	_finger(1, at + Vector2(0, 40), true)
	_slide(0, at + Vector2(0, -80))
	_slide(1, at + Vector2(0, 80))
	expect(is_equal_approx(view.dist, far / 2.0), "兩指張開一倍就放大一倍（%.2f → %.2f）" % [far, view.dist])
	expect(is_equal_approx(view._turn, turn), "兩指縮放不會轉身")
	_finger(1, at + Vector2(0, 80), false)
	_slide(0, at + Vector2(60, -80))
	expect(view._turn > turn, "放開一指之後，剩下那指可以繼續轉")
	_finger(0, at + Vector2(60, -80), false)
	await _frames(1)


func _test_limits() -> void:
	for i in 60:
		view.zoom(1.2, 1.0)
	expect(is_equal_approx(view.dist, ModelView.NEAR) and view.height < 2.1, "拉到最近，不會飛過頭頂（%.2f）" % view.height)
	for i in 60:
		view.pan(-1.0)
	expect(view.height > 0.0 and view.height < 0.3, "往下移最多看到鞋子（%.2f）" % view.height)
	view.orbit(Vector2(0, -9))
	await _frames(40)
	expect(view._cam.position.y >= ModelView.FLOOR - 0.001, "鏡頭不會鑽到地下")
	for i in 60:
		view.zoom(0.8)
	expect(is_equal_approx(view.dist, ModelView.FAR) and is_equal_approx(view.height, 1.0), "拉到最遠會回到人物中間")
	view.look_at_part("head")
	await _frames(2)
	expect(absf(view.height - view._who.head_at().y) < 0.1, "臉部對著頭")
	view.look_at_part("body")


func _test_cards(ids: Array) -> void:
	var bad := []
	var seen := {}
	for id: String in ids:
		for a: String in ModelView.actions(Rules.card(id)):
			seen[a] = true
			page._id = id
			view.show_card(Rules.card(id))
			view.play(a)
			for t: float in [0.0, 1.35, 1.6, 2.1, 2.9, 3.2]:       # 揮棒、出手、傳球、收尾
				view._t = t
				view._process(0.016)
				var head := view._who.head_at()
				if not head.is_finite() or head.y < 0.5 or head.y > 2.6 or view.action != a:
					bad.append([id, a, t, head])
	expect(bad.is_empty() and seen.size() == ModelView.NAMES.size(), "%d 張卡的每個動作都擺得出來 %s" % [ids.size(), bad.slice(0, 3)])
	view.show_card(Rules.card(ids[0]))
	view.play("stand")
	page._id = ids[0]
	page._step(-1)
	expect(page._id == ids[-1], "◀ 從第一位繞到最後一位")
	await _frames(2)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1
