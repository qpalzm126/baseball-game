extends "res://scripts/game/overlay_screen.gd"
## 闖關模式的畫面：開始／接續、關卡路線、挑強化、結束。

signal play_requested
signal card_requested

const Tour := preload("res://scripts/modes/tour.gd")
const Perks := preload("res://scripts/modes/perks.gd")
const Parks := preload("res://scripts/modes/parks.gd")

var tour: Tour
var opponents: Array = []
var _rng: RandomNumberGenerator
var _level := 0
var _notice := ""
var _notice_color := Color.WHITE
var _card := false                 # 有一張獎勵卡還沒挑
var _ended := {}                   # 這趟剛結束：{"cleared", "stage", "perks"}


func setup(p_tour: Tour, p_opponents: Array, rng: RandomNumberGenerator) -> void:
	tour = p_tour
	opponents = p_opponents
	_rng = rng
	_level = tour.unlocked_level()


func open() -> void:
	_notice = ""
	_ended = {}
	open_page()


## 挑完獎勵卡回來，畫面停在原本的地方。
func resume() -> void:
	open_page()


## before：這一場結算前的 tour.run（旅程結束時要列出這趟的強化）。
func show_result(result: int, report: Dictionary, before: Dictionary) -> void:
	_card = report["card"]
	_ended = {}
	if report["over"]:
		_ended = before
		_ended["cleared"] = report["cleared"]
		_level = tour.unlocked_level()
	elif result > 0:
		_notice = "過關！挑一個強化帶到下一關"
		_notice_color = GOOD
	elif result == 0:
		_notice = "平手，不扣命，再打一次！"
		_notice_color = ACCENT
	else:
		_notice = "輸了一場，剩下 %d 條命。再挑戰一次！" % int(tour.run["hearts"])
		_notice_color = BAD
	open_page()


func _build(page: VBoxContainer) -> void:
	if not _ended.is_empty():
		_build_ended(page)
	elif not tour.active():
		_build_start(page)
	elif not tour.run["offers"].is_empty():
		_build_pick(page)
	else:
		_build_map(page)


func _card_button(col: VBoxContainer) -> void:
	if _card:
		col.add_child(button("過關獎勵：挑一張新球員卡", func() -> void:
			_card = false
			card_requested.emit()
			if visible:            # 卡都收藏完了，沒有打開挑卡畫面
				rebuild(), true, 22))


func _build_start(page: VBoxContainer) -> void:
	var col := centered(page)
	col.add_child(label("闖關模式", 48 if _portrait else 60, Color.WHITE, false, true))
	col.add_child(label("連闖六關、兩條命。每贏一關挑一個強化，越疊越誇張，最後挑戰九位明星球員卡組成的銀河隊！", 21, Color(0.9, 0.93, 0.97), true, true))
	if tour.best() > 0:
		col.add_child(label("最佳紀錄：%s" % ("通關！" if tour.best() >= Tour.STAGES.size() else "打贏第 %d 關" % tour.best()), 20, ACCENT, false, true))
	if tour.unlocked_level() > 0:
		var row := hbox(12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(button("◀", func() -> void:
			_level = maxi(0, _level - 1)
			rebuild()))
		row.add_child(label("難度等級 %d" % _level, 24))
		row.add_child(button("▶", func() -> void:
			_level = mini(tour.unlocked_level(), _level + 1)
			rebuild()))
		col.add_child(row)
	col.add_child(button("▶  出發！", func() -> void:
		tour.start(_level, _rng, Parks.LIST.size())
		_notice = ""
		rebuild(), true, 26))
	col.add_child(button("← 主選單", close))


func _stage_name(i: int) -> String:
	return "銀河" if i == Tour.BOSS else str(opponents[int(tour.run["stages"][i]["opp"])]["name"])


func _build_map(page: VBoxContainer) -> void:
	var at := int(tour.run["stage"])
	_header(page)
	if _notice != "":
		page.add_child(label(_notice, 22, _notice_color, true, true))
	var path := GridContainer.new()
	path.columns = 3 if _portrait else 6
	path.add_theme_constant_override("h_separation", 10)
	path.add_theme_constant_override("v_separation", 10)
	for i in Tour.STAGES.size():
		var st: Dictionary = tour.run["stages"][i]
		var v := vbox(2)
		v.custom_minimum_size = Vector2(0, 78)
		v.add_child(label("✓ 過關" if i < at else ("魔王" if i == Tour.BOSS else "第 %d 關" % (i + 1)), 15, GOOD if i < at else DIM, false, true))
		v.add_child(label(_stage_name(i) if i <= at or i == Tour.BOSS else "？", 24, Color.WHITE if i >= at else DIM, false, true))
		v.add_child(label("%s・%d 局" % [Parks.LIST[int(st["park"])]["name"], Tour.STAGES[i]["innings"]] if i <= at else "%d 局" % Tour.STAGES[i]["innings"], 15, DIM, false, true))
		var p := panel(v, Color(ACCENT, 0.25) if i == at else Color(1, 1, 1, 0.05), 8, ACCENT if i == at else Color.TRANSPARENT)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		path.add_child(p)
	page.add_child(path)
	var info := vbox(8)
	var park: Dictionary = Parks.LIST[int(tour.stage()["park"])]
	info.add_child(label("下一場：對 %s　%d 局" % [_stage_name(at), tour.stage()["innings"]], 26))
	info.add_child(label("球場　%s：%s" % [park["name"], park["desc"]], 18, Color(0.85, 0.9, 0.96), true))
	var t := tour.twist()
	if tour.is_boss():
		info.add_child(label("魔王　雅輪假雞、大骨祥瓶、胡安鎖頭全部在打線裡，投手又快又準。", 18, Color("fca5a5"), true))
	elif not t.is_empty():
		info.add_child(label("花招　%s：%s" % [t["name"], t["desc"]], 18, Color("fca5a5"), true))
	page.add_child(panel(info))
	_card_button(page)
	page.add_child(button("▶  出戰", func() -> void: play_requested.emit(), not _card, 28))
	page.add_child(label("手上的強化", 18, DIM))
	var scroll := scroller()
	page.add_child(scroll)
	scroll.add_child(_perk_list(tour.run["perks"]))
	var row := hbox(10)
	for b: Button in [button("← 主選單（進度會保留）", close, false, 17), button("放棄這趟", func() -> void:
			tour.abandon()
			rebuild(), false, 17)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	page.add_child(row)


func _header(page: VBoxContainer) -> void:
	var head := hbox(14)
	head.add_child(label("闖關模式", 26 if _portrait else 34))
	if int(tour.run["level"]) > 0:
		head.add_child(label("難度等級 %d" % int(tour.run["level"]), 18, DIM))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("♥".repeat(int(tour.run["hearts"])), 34, Color("f87171")))
	page.add_child(head)


func _perk_list(owned: Dictionary) -> Control:
	if owned.is_empty():
		return label("還沒有。贏一場就能挑一個！", 17, DIM)
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for id: String in owned:
		var p := Perks.perk(id)
		var tint: Color = Perks.TIERS[p["tier"]]["color"]
		var row := hbox(10)
		row.add_child(label(p["icon"], 24, tint))
		var v := vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(label("%s%s" % [p["name"], " ×%d" % int(owned[id]) if int(owned[id]) > 1 else ""], 18))
		v.add_child(label(p["desc"], 14, DIM, true))
		row.add_child(v)
		var box := panel(row, Color(tint, 0.12), 10)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(box)
	return grid


func _build_pick(page: VBoxContainer) -> void:
	_header(page)
	var col := centered(page, 1180.0)
	col.add_child(label("挑一個強化", 40 if _portrait else 52, Color.WHITE, false, true))
	if _notice != "":
		col.add_child(label(_notice, 20, _notice_color, true, true))
	_card_button(col)
	var box: BoxContainer = vbox(12) if _portrait else hbox(18)
	col.add_child(box)
	for id: String in tour.run["offers"]:
		var p := Perks.perk(id)
		var tier: Dictionary = Perks.TIERS[p["tier"]]
		var tint: Color = tier["color"]
		var t := tile(func() -> void:
			tour.pick(id)
			_notice = "得到「%s」！" % p["name"]
			_notice_color = tint.lightened(0.2)
			rebuild(), Color(tint.darkened(0.55), 0.95), tint)
		var v: VBoxContainer = t[1]
		if _portrait:
			var row := hbox(14)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(label(p["icon"], 44, tint.lightened(0.3)))
			var w := vbox(2)
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			w.add_child(label("%s　%s" % [p["name"], tier["name"]], 22))
			w.add_child(label(p["desc"], 17, Color(0.88, 0.92, 0.97), true))
			row.add_child(w)
			v.add_child(row)
		else:
			v.add_theme_constant_override("separation", 12)
			v.add_child(label(tier["name"], 18, tint.lightened(0.3), false, true))
			v.add_child(label(p["icon"], 90, tint.lightened(0.3), false, true))
			v.add_child(label(p["name"], 28, Color.WHITE, false, true))
			var d := label(p["desc"], 19, Color(0.88, 0.92, 0.97), true, true)
			d.custom_minimum_size = Vector2(230, 90)
			v.add_child(d)
		if int(tour.run["perks"].get(id, 0)) > 0:
			v.add_child(label("已經有 %d 張" % int(tour.run["perks"][id]), 15, ACCENT, false, true))
		box.add_child(t[0])


func _build_ended(page: VBoxContainer) -> void:
	var cleared: bool = _ended["cleared"]
	var col := centered(page)
	col.add_child(label("闖關成功！" if cleared else "旅程結束", 52 if _portrait else 68, Color("fbbf24") if cleared else Color("93c5fd"), false, true))
	col.add_child(label("打敗了銀河明星隊！" + ("難度等級 %d 開放了。" % tour.unlocked_level() if int(_ended["level"]) < tour.unlocked_level() else "") if cleared else "倒在第 %d 關，下次換一套強化試試看。" % (int(_ended["stage"]) + 1), 21, Color(0.9, 0.93, 0.97), true, true))
	_card_button(col)
	if not _ended["perks"].is_empty():
		col.add_child(label("這趟的強化", 18, DIM, false, true))
		col.add_child(label("、".join(_ended["perks"].keys().map(func(id: String) -> String:
			return Perks.perk(id)["name"] + (" ×%d" % int(_ended["perks"][id]) if int(_ended["perks"][id]) > 1 else ""))), 18, Color.WHITE, true, true))
	col.add_child(button("▶  再闖一次", func() -> void:
		_ended = {}
		_card = false
		rebuild(), not _card, 24))
	col.add_child(button("← 主選單", close))
