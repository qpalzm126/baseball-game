extends "res://scripts/game/overlay_screen.gd"
## 挑戰模式的畫面：關卡清單 → 關卡說明 → 打完之後的結果。

signal play_requested(def: Dictionary)
signal card_requested              # 星星累積到了，去挑一張球員卡

const Data := preload("res://scripts/modes/challenge_data.gd")
const Challenge := preload("res://scripts/modes/challenge.gd")
const Progress := preload("res://scripts/modes/progress.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")

var progress: Progress
var opponent_names: Array = []
var _page := "list"
var _index := 0
var _result: Challenge
var _gained := 0
var _scroll: ScrollContainer
var _scroll_y := 0


func setup(p_progress: Progress, p_opponents: Array) -> void:
	progress = p_progress
	opponent_names = p_opponents


func open() -> void:
	_page = "list"
	open_page()


func show_result(session: Challenge, gained: int) -> void:
	_result = session
	_gained = gained
	_index = Data.find(session.def["id"])
	_page = "result"
	open_page()


func _back() -> void:
	if _page == "list":
		close()
	else:
		_go("list")


func _go(page: String, index := _index) -> void:
	if is_instance_valid(_scroll):
		_scroll_y = _scroll.scroll_vertical
	_page = page
	_index = index
	rebuild()


func _build(page: VBoxContainer) -> void:
	match _page:
		"detail":
			_build_detail(page)
		"result":
			_build_result(page)
		_:
			_build_list(page)


func _build_list(page: VBoxContainer) -> void:
	var head := hbox(14)
	head.add_child(button("← 主選單", close))
	head.add_child(label("挑戰模式", 26 if _portrait else 34))
	head.add_child(spacer())
	head.add_child(label("★ %d / %d" % [progress.total_stars(), Data.LIST.size() * 3], 24, ACCENT.lightened(0.2)))
	page.add_child(head)
	if progress.milestones_due() > 0:
		page.add_child(button("星星獎勵：挑一張新球員卡", func() -> void: card_requested.emit(), true, 22))
	else:
		var next := progress.next_milestone()
		page.add_child(label("一分鐘一關的關鍵時刻。" + ("再拿 %d 顆星可以挑一張強力球員卡。" % (next - progress.total_stars()) if next > 0 else "星星獎勵全部拿到了！"), 17, DIM, true))
	_scroll = scroller()
	page.add_child(_scroll)
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(grid)
	for i in Data.LIST.size():
		var c: Dictionary = Data.LIST[i]
		var got := progress.stars(c["id"])
		var done: bool = got[0]
		var tint := Color(0.13, 0.33, 0.6, 0.5) if c["bat"] else Color(0.55, 0.2, 0.2, 0.5)
		var t := tile(_go.bind("detail", i), tint, ACCENT if got.count(true) == 3 else Color.TRANSPARENT)
		var row := hbox(8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label("%d" % (i + 1), 20, DIM))
		row.add_child(label(c["name"], 22))
		var gap := spacer()
		gap.size_flags_vertical = Control.SIZE_FILL
		row.add_child(gap)
		row.add_child(label(star_text(got), 22, ACCENT if done else DIM))
		t[1].add_child(row)
		t[1].add_child(label(("打擊　" if c["bat"] else "投球　") + c["desc"], 16, DIM, true))
		grid.add_child(t[0])
	var sc := _scroll
	var y := _scroll_y
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = y


func _conditions(def: Dictionary, got: Array) -> VBoxContainer:
	var col := vbox(6)
	var texts: Array = ["過關"] + def["stars"].map(func(s: Array) -> String: return s[3])
	for i in 3:
		var row := hbox(12)
		row.add_child(label("★" if got[i] else "☆", 26, ACCENT if got[i] else DIM))
		row.add_child(label(texts[i], 20, Color.WHITE if got[i] else DIM, true))
		col.add_child(row)
	return col


func _guest_text(def: Dictionary) -> String:
	var ids: Array = def.get("guests", []).duplicate()
	for k: String in ["runner", "pit"]:
		if def.has(k):
			ids.append(def[k])
	return "、".join(ids.map(func(id: String) -> String: return CardRules.card(id)["name"]))


func _build_detail(page: VBoxContainer) -> void:
	var def: Dictionary = Data.LIST[_index]
	var col := centered(page)
	col.add_child(label("挑戰 %d　%s" % [_index + 1, "打擊" if def["bat"] else "投球"], 20, ACCENT, false, true))
	col.add_child(label(def["name"], 44 if _portrait else 56, Color.WHITE, false, true))
	col.add_child(label(def["desc"], 22, Color(0.9, 0.93, 0.97), true, true))
	var facts: Array[String] = ["對手：" + opponent_names[def["opp"]]]
	var guest := _guest_text(def)
	facts.append("借用球員：" + guest if guest != "" else "使用你的球隊")
	col.add_child(label("　".join(facts), 18, DIM, true, true))
	col.add_child(panel(_conditions(def, progress.stars(def["id"]))))
	col.add_child(button("▶  開始挑戰", _play, true, 26))
	col.add_child(button("← 關卡清單", _go.bind("list")))


func _play() -> void:
	play_requested.emit(Data.LIST[_index])


func _build_result(page: VBoxContainer) -> void:
	var def := _result.def
	var col := centered(page)
	var ok := _result.success
	var got := _result.stars()
	col.add_child(label(def["name"], 22, ACCENT, false, true))
	col.add_child(label("挑戰成功！" if ok else "挑戰失敗", 50 if _portrait else 64, Color("fbbf24") if ok else Color("93c5fd"), false, true))
	var big := label(star_text(got), 64, ACCENT if ok else DIM, false, true)
	col.add_child(big)
	big.modulate.a = 0.0
	create_tween().tween_property(big, "modulate:a", 1.0, 0.4)
	col.add_child(panel(_conditions(def, got)))
	if _gained > 0:
		col.add_child(label("拿到 %d 顆新的星星！　共 %d 顆" % [_gained, progress.total_stars()], 20, GOOD, true, true))
	if progress.milestones_due() > 0:
		col.add_child(button("星星獎勵：挑一張新球員卡", func() -> void: card_requested.emit(), true, 22))
	var has_next := _index + 1 < Data.LIST.size()
	if ok and has_next:
		col.add_child(button("▶  下一關：%s" % Data.LIST[_index + 1]["name"], _go.bind("detail", _index + 1), progress.milestones_due() == 0, 24))
	col.add_child(button("再試一次", _play, not ok, 22))
	col.add_child(button("← 關卡清單", _go.bind("list")))
