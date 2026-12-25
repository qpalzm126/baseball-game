extends SceneTree
## 亂點測試：從主選單開始，把真的點擊事件送進畫面，優先點還沒點過的按鈕，印出超出畫面的字；看輸出裡有沒有 SCRIPT ERROR。
## 會寫存檔，用 XDG_DATA_HOME 指到別的資料夾。參數：--p 直拿、--seed=、--steps=、--log 印出每一下、--finish 比賽開始就快轉到打完、--screen=dojo 之類的起始頁。
var seen := {}
var trail: Array[String] = []
var rng := RandomNumberGenerator.new()
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var portrait := "--p" in a
	var steps := 1500
	for s in a:
		if s.begins_with("--seed="): rng.seed = int(s.substr(7))
		if s.begins_with("--steps="): steps = int(s.substr(8))
	await process_frame
	root.size = Vector2i(412, 732) if portrait else Vector2i(844, 390)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	var clicks := {}
	for n in steps:
		# --finish：比賽開始後常常直接打完，專門測賽後的報告、故事、選卡
		if "--finish" in a and n % 25 == 24 and main.game != null and main.mode == main.Mode.PLAY and main.state == main.State.WAIT and not menu_up(main):
			main.game.score[0] = rng.randi_range(0, 5); main.game.score[1] = rng.randi_range(0, 9)
			for q in 9: main.today[main.GameState.HOME * 9 + q] = {"pa": 4, "ab": 4, "hits": rng.randi_range(0, 4), "hr": rng.randi_range(0, 1)}
			print("FINISH ", main.game.score)
			main._game_over(false)
		if "--finish" in a and n % 25 == 5 and main.menu.visible:
			for k in ["Start", "Again"]:
				var go = main.menu.find_child(k, true, false)
				if go and go.is_visible_in_tree() and not go.disabled:
					await _click(go.get_global_rect().get_center()); break
		var bs := _buttons(root)
		for q in bs:
			if q is Button and q.text == "離開遊戲": q.disabled = true
		if n % 3 == 0: _check(bs)
		var view := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var on: Array = bs.filter(func(b): return not (b is Button and ("離開遊戲" in b.text or "結束遊戲" in b.text)) and not b.disabled and view.has_point(b.get_global_rect().get_center()) and _shown(b))
		if not on.is_empty() and rng.randf() < 0.75:
			# 少按過的優先
			on.sort_custom(func(x, y): return clicks.get(_key(x), 0) < clicks.get(_key(y), 0))
			var b = on[mini(on.size() - 1, int(absf(rng.randfn(0, 2.0))))]
			clicks[_key(b)] = clicks.get(_key(b), 0) + 1
			trail.append(_key(b)); if "--log" in OS.get_cmdline_user_args(): print("> ", _key(b).replace("\n","/"))
			if trail.size() > 12: trail.pop_front()
			await _click(b.get_global_rect().get_center())
		else:
			await _click(Vector2(rng.randf(), rng.randf()) * view.size)
		if rng.randf() < 0.1:
			for sc in root.find_children("*", "ScrollContainer", true, false):
				if sc.is_visible_in_tree(): sc.scroll_vertical = rng.randi_range(0, 1500); sc.scroll_horizontal = rng.randi_range(0, 1500)
		if n % 50 == 0: print("STEP %d buttons=%d trail=%s" % [n, on.size(), trail.slice(-3)])
		for i in rng.randi_range(2, 14): await process_frame
	print("DONE kinds=%d" % clicks.size())
	var ks := clicks.keys(); ks.sort(); print("PRESSED ", " | ".join(ks))
	quit()
func _key(b) -> String:
	var t: String = b.text if b is Button and b.text != "" else String(b.name)
	var r := RegEx.new(); r.compile("[0-9]+"); return r.sub(t, "#", true)
func _shown(b: Control) -> bool:
	var p := b.get_parent()
	while p is Control:
		if p is ScrollContainer and not p.get_global_rect().has_point(b.get_global_rect().get_center()): return false
		p = p.get_parent()
	return true
func _buttons(at: Node) -> Array:
	var out := []
	for c in at.find_children("*", "BaseButton", true, false):
		if c.is_visible_in_tree() and _layer_ok(c): out.append(c)
	return out
func _layer(c: Node) -> int:
	while c != null:
		if c is CanvasLayer: return c.layer if c.visible else -99
		c = c.get_parent()
	return 0
func _layer_ok(c) -> bool: return _layer(c) > -99
func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new(); var x := root.get_final_transform() * at
	m.position = x; root.push_input(m)
	for down in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = x
		root.push_input(e); await process_frame
func _in_scroll(c: Node) -> bool:
	while c != null:
		if c is ScrollContainer: return true
		c = c.get_parent()
	return false
func _check(_bs) -> void:
	var view := root.get_visible_rect().size
	for c in root.find_children("*", "Control", true, false):
		if not (c is Label or c is BaseButton) or not c.is_visible_in_tree() or not _layer_ok(c): continue
		if c is Label and c.text == "": continue
		var r: Rect2 = c.get_global_rect()
		var txt: String = c.text if c is Label or c is Button else String(c.name)
		var bad := ""
		if _in_scroll(c):
			continue
		if r.position.x < -2 or r.end.x > view.x + 2: bad = "OUT-X"
		elif r.position.y < -2 or r.end.y > view.y + 2: bad = "OUT-Y"
		if bad != "":
			var k := bad + _key(c)
			if not seen.has(k):
				seen[k] = true
				print("%s %s %s view=%s trail=%s" % [bad, txt.left(30).replace("\n", "/"), r, view, trail.slice(-3)])
func menu_up(main) -> bool: return main.menu.visible
