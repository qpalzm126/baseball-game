extends "res://scripts/game/overlay_screen.gd"
## 修煉場的畫面：首頁（境界與小遊戲清單）→ 挑弟子與難度 → 玩小遊戲 → 結果。規則在 scripts/dojo/dojo.gd。

const Dojo := preload("res://scripts/dojo/dojo.gd")
const DojoSfx := preload("res://scripts/dojo/dojo_sfx.gd")
const Drill := preload("res://scripts/dojo/drill.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Rules := Dojo.Roster.Rules

enum Page { HOME, PICK, PLAY, RESULT, SKILLS }

var dojo: Dojo
var sound: DojoSfx
var drill: Drill
var _page := Page.HOME
var _game := {}                # 正在看的小遊戲（Dojo.DRILLS 其中一個或 TRIBULATION）
var _who := []                 # [卡片 id, "bat" / "pit"]
var _level := 0
var _trial := false            # 正在玩師父的考驗
var _last := {}                # 上一次的結算
var _strip_x := 0
var _strip: ScrollContainer


func setup(p_dojo: Dojo) -> void:
	dojo = p_dojo


func _ready() -> void:
	super()
	sound = DojoSfx.new()
	add_child(sound)


func open() -> void:
	_page = Page.HOME
	_who = dojo.last_disciple()
	get_viewport().disable_3d = true      # 後面的球場看不到，不用畫，手機比較順
	open_page()
	sound.prepare.call_deferred()


func close() -> void:
	_drop_drill()
	get_viewport().disable_3d = false
	super()


## 小遊戲進行中轉向時不重建畫面，小遊戲自己會跟著大小重排。
func apply_layout(portrait: bool) -> void:
	if _page == Page.PLAY:
		_portrait = portrait
		return
	super(portrait)


func _back() -> void:
	match _page:
		Page.HOME:
			close()
		Page.PLAY:
			_go(Page.HOME if _game["id"] == "tribulation" else Page.PICK)
		_:
			_go(Page.HOME)


func _go(page: Page) -> void:
	_drop_drill()
	_page = page
	rebuild()


func _drop_drill() -> void:
	if is_instance_valid(drill):
		drill.queue_free()
	drill = null


func _build(page: VBoxContainer) -> void:
	match _page:
		Page.HOME:
			_build_home(page)
		Page.PICK:
			_build_pick(page)
		Page.RESULT:
			_build_result(page)
		Page.SKILLS:
			_build_skills(page)


func _header(page: VBoxContainer, title: String, back: String) -> void:
	var head := hbox(14)
	head.add_child(button("← " + back, _back))
	head.add_child(label(title, 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("球探幣 %d" % dojo.career.coins(), 20 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)


static func _bar(value: float, color: Color, height := 12.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.001
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for st: Array in [["background", Color(1, 1, 1, 0.13)], ["fill", color]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = st[1]
		sb.set_corner_radius_all(int(height / 2))
		b.add_theme_stylebox_override(st[0], sb)
	return b


# ---------------------------------------------------------------- 首頁

func _build_home(page: VBoxContainer) -> void:
	_header(page, "修煉場", "主選單")
	page.add_child(_realm_panel())
	var scroll := scroller()
	page.add_child(scroll)
	var list := vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	list.add_child(_trial_tile())
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	list.add_child(grid)
	for d: Dictionary in Dojo.DRILLS:
		var color: Color = d["color"]
		var t := tile(func() -> void:
			_game = d
			_trial = false
			while not dojo.level_open(_level):
				_level -= 1
			_strip_x = 0
			_go(Page.PICK), Color(color.darkened(0.35), 0.9), color)
		(t[0] as Button).name = "Drill_" + str(d["id"])
		var top := hbox(10)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(label(d["name"], 25))
		var gap := spacer()
		gap.size_flags_vertical = Control.SIZE_FILL
		top.add_child(gap)
		if dojo.fresh_today(d["id"]):
			top.add_child(label("今日首次 ×2", 17, Color("fde047")))
		if dojo.best(d["id"]) > 0.0:
			top.add_child(label("最佳 %s" % Dojo.grade(dojo.best(d["id"])), 19, ACCENT.lightened(0.3)))
		t[1].add_child(top)
		t[1].add_child(label("練最弱的一項" if d["bat"] < 0 else "打者練%s　投手練%s" % [Rules.Data.BAT_STATS[d["bat"]], Rules.Data.PIT_STATS[d["pit"]]], 17, GOOD))
		t[1].add_child(label(d["text"], 16, Color(1, 1, 1, 0.8), true))
		grid.add_child(t[0])


## 師父的考驗：今天的小遊戲和特殊規則。
func _trial_tile() -> Control:
	var today := dojo.trial()
	var done := dojo.trial_done()
	var t := tile(func() -> void:
		_game = today["drill"]
		_trial = true
		_level = 0
		_strip_x = 0
		_go(Page.PICK), Color("1e3a5f") if not done else Color("1f2937"), Color("fde047") if not done else Color.TRANSPARENT)
	(t[0] as Button).name = "Trial"
	t[1].add_child(label("師父的考驗：%s・%s" % [today["drill"]["name"], today["twist"]["name"]], 23, Color("fde047") if not done else DIM))
	t[1].add_child(label("%s。拿到 B 就過關。" % today["twist"]["text"], 16, Color(1, 1, 1, 0.8), true))
	t[1].add_child(label("✓ 今天已經通過，明天再來" if done else "獎勵：球探幣 %d、修為 %d" % [Dojo.TRIAL_COINS, Dojo.TRIAL_POWER], 17, GOOD))
	return t[0]


func _realm_panel() -> Control:
	var v := vbox(8)
	var r := dojo.realm()
	var info: Dictionary = Dojo.REALMS[r]
	var row := hbox(12)
	row.add_child(label("境界", 18, DIM))
	row.add_child(label(info["name"], 30, Color("fde047")))
	if r > 0:
		row.add_child(label("修煉點 +%d%%" % roundi(r * Dojo.REALM_BONUS * 100), 17, GOOD))
	v.add_child(row)
	if r > 0:
		var now := dojo.skill()
		var sk := button("功法：%s" % (now["name"] if not now.is_empty() else "沒有帶"), func() -> void: _go(Page.SKILLS), false, 18)
		sk.name = "Skills"
		sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sk.custom_minimum_size.y = 44
		v.add_child(sk)
	if dojo.top_realm():
		v.add_child(label("已經沒有人能教你了。", 17, DIM, true))
		return panel(v, Color(1, 1, 1, 0.06), 14)
	v.add_child(_bar(float(dojo.power()) / info["need"], Color("fde047")))
	if dojo.ready_to_break():
		var b := button("渡劫：突破到「%s」" % Dojo.REALMS[r + 1]["name"], func() -> void: _play(Dojo.TRIBULATION), true, 22)
		b.name = "Tribulation"
		v.add_child(b)
		v.add_child(label(Dojo.TRIBULATION["text"], 16, DIM, true))
	else:
		v.add_child(label("修為 %d / %d，滿了就能渡劫突破到「%s」" % [dojo.power(), info["need"], Dojo.REALMS[r + 1]["name"]], 16, DIM, true))
	return panel(v, Color(1, 1, 1, 0.06), 14, Color("fde047") if dojo.ready_to_break() else Color.TRANSPARENT)


# ---------------------------------------------------------------- 功法

func _build_skills(page: VBoxContainer) -> void:
	_header(page, "功法", "修煉場")
	page.add_child(label("每突破一個境界學會一招，一次帶一招進一般比賽和球季。挑戰和闖關不能用。", 18, DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var list := vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var now := dojo.skill()
	for i in Dojo.SKILLS.size():
		var s: Dictionary = Dojo.SKILLS[i]
		var known := dojo.skill_open(i)
		var on: bool = now.get("id", "") == s["id"]
		var t := tile(func() -> void:
			dojo.equip(-1 if on else i)
			sound.play("pluck", 1.0 if on else 1.5)
			rebuild(), Color(ACCENT, 0.22) if on else Color(1, 1, 1, 0.07), ACCENT if on else Color.TRANSPARENT)
		(t[0] as Button).disabled = not known
		(t[0] as Button).name = "Skill%d" % i
		t[1].add_child(label(s["name"] + ("　✓ 帶著" if on else ""), 23, Color.WHITE if known else DIM))
		t[1].add_child(label(s["desc"] if known else "突破到「%s」學會" % Dojo.REALMS[i + 1]["name"], 17, GOOD if known else DIM, true))
		list.add_child(t[0])


# ---------------------------------------------------------------- 挑弟子與難度

func _build_pick(page: VBoxContainer) -> void:
	_header(page, _game["name"], "修煉場")
	page.add_child(label(_game["text"], 18, DIM, true))
	if _trial:
		page.add_child(label("考驗「%s」：%s" % [dojo.trial()["twist"]["name"], dojo.trial()["twist"]["text"]], 18, Color("fde047"), true))
	page.add_child(label("誰要修煉？", 22, ACCENT))
	_strip = ScrollContainer.new()
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.custom_minimum_size = Vector2(0, 178)
	page.add_child(_strip)
	var cards := hbox(10)
	_strip.add_child(cards)
	for who: Array in dojo.disciples():
		var c := CardView.new(Rules.card(who[0]))
		c.level = dojo.roster.level(who[0])
		c.selected = who == _who
		c.slot = "SP" if who[1] == "pit" else ""
		c.pressed.connect(func() -> void:
			_who = who
			_strip_x = _strip.scroll_horizontal
			dojo.remember(who)
			rebuild())
		cards.add_child(c)
	page.add_child(_stat_panel())
	var row := hbox(10)
	row.visible = not _trial      # 考驗固定用入門難度
	for i in Dojo.LEVELS.size():
		var lv: Dictionary = Dojo.LEVELS[i]
		var open_now := dojo.level_open(i)
		var b := button("%s ×%s" % [lv["name"], str(lv["bonus"])] if open_now else "%s：%s開放" % [lv["name"], Dojo.REALMS[lv["realm"]]["name"]], func() -> void:
			_level = i
			_strip_x = _strip.scroll_horizontal
			rebuild(), i == _level, 18)
		b.disabled = not open_now
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	page.add_child(row)
	page.add_child(spacer())
	var go := button("▶  開始修煉" + ("（今日首次 ×2）" if dojo.fresh_today(_game["id"]) else ""), func() -> void: _play(_game), true, 24)
	go.name = "Go"
	go.custom_minimum_size.y = 64
	page.add_child(go)
	var strip := _strip
	var x := _strip_x
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(strip):
		strip.scroll_horizontal = x


## 這位弟子這一項能力現在多少、離下一點還差多少。
func _stat_panel() -> Control:
	var id: String = _who[0]
	var key: String = _who[1]
	var c := Rules.card(id)
	var i := dojo.stat_for(_game, id, key)
	var names: Array = Rules.Data.PIT_STATS if key == "pit" else Rules.Data.BAT_STATS
	var s: Dictionary = dojo.roster.growth.stat(id, key, i)
	var v := vbox(8)
	var row := hbox(12)
	row.add_child(label("%s（%s）" % [c["name"], "投球" if key == "pit" else "打擊"], 22))
	row.add_child(label("%s %d" % [names[i], roundi(dojo.roster.trained(c, key)[i])], 24, Color("fde047")))
	if s["up"] > 0:
		row.add_child(label("修煉 +%d" % s["up"], 17, GOOD))
	v.add_child(row)
	if s["max"]:
		v.add_child(label("這一項已經練到潛力上限，再練會多拿球探幣。", 16, DIM, true))
	else:
		v.add_child(_bar(float(s["have"]) / s["need"], GOOD))
		v.add_child(label("修煉點 %d / %d，滿了%s +1" % [s["have"], s["need"], names[i]], 16, DIM, true))
	return panel(v, Color(1, 1, 1, 0.06), 14)


# ---------------------------------------------------------------- 玩

func _play(game: Dictionary) -> void:
	_drop_drill()
	_game = game
	_page = Page.PLAY
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	drill = (load(game["script"]) as GDScript).new()
	drill.level = dojo.realm() if game["id"] == "tribulation" else _level
	drill.twist = dojo.trial()["twist"]["id"] if _trial and game["id"] != "tribulation" else ""
	drill.rng.randomize()
	drill.cue.connect(sound.play)
	drill.finished.connect(_finish)
	_root.add_child(drill)
	var quit := button("×", _back, false, 24)
	quit.name = "Quit"
	quit.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0.45)))
	quit.position = Vector2(8, 8)
	quit.scale = Vector2.ONE * (1.0 if _portrait else 1.55)
	quit.custom_minimum_size = Vector2(56, 52)
	_root.add_child(quit)


func _finish(r: Dictionary) -> void:
	_last = r
	if _game["id"] == "tribulation":
		_last["outcome"] = dojo.finish_tribulation(r["passed"])
		sound.play("gong", 1.2 if r["passed"] else 0.6)
	else:
		_last["outcome"] = dojo.finish(_game, _level, _who[0], _who[1], r["score"])
		if _trial:
			_last["trial"] = dojo.finish_trial(r["score"])
		if _last["outcome"]["growth"]["ups"] > 0:
			sound.play("gong", 1.5)
	_go(Page.RESULT)


# ---------------------------------------------------------------- 結果

func _build_result(page: VBoxContainer) -> void:
	var col := centered(page, 720.0)
	var o: Dictionary = _last["outcome"]
	if _game["id"] == "tribulation":
		_tribulation_result(col, o)
		return
	var grade: String = o["grade"]
	col.add_child(label(_game["name"], 24, DIM, false, true))
	var g := label(grade, 110, {"S": Color("fde047"), "A": Color("fb923c"), "B": Color("60a5fa")}.get(grade, DIM), false, true)
	g.name = "Grade"
	col.add_child(g)
	col.add_child(label("%d 分　最高連擊 %d%s" % [_last["points"], _last["combo"], "　新紀錄！" if o["record"] else ""], 20, Color.WHITE, true, true))
	var growth: Dictionary = o["growth"]
	var c := Rules.card(_who[0])
	var pit: bool = _who[1] == "pit"
	var stat: String = (Rules.Data.PIT_STATS if pit else Rules.Data.BAT_STATS)[o["stat"]]
	var v := vbox(8)
	if growth["ups"] > 0:
		var up := label("%s 的%s +%d！" % [c["name"], stat, growth["ups"]], 28, GOOD, true, true)
		v.add_child(up)
	v.add_child(label("%s　%s修煉點 +%d%s" % [c["name"], stat, growth["gained"], "（今日首次加倍）" if o["daily"] else ""], 19, Color.WHITE, true, true))
	if growth["max"]:
		v.add_child(label("這一項已經到潛力上限", 17, DIM, true, true))
	else:
		v.add_child(_bar(float(growth["have"]) / growth["need"], GOOD))
		v.add_child(label("%d / %d" % [growth["have"], growth["need"]], 16, DIM, false, true))
	v.add_child(label("修為 +%d　球探幣 +%d" % [o["power"], o["coins"]], 19, ACCENT.lightened(0.25), true, true))
	col.add_child(panel(v))
	if _last.has("trial"):
		var tr: Dictionary = _last["trial"]
		var text := "還差一點，拿到 B 才算通過考驗"
		if tr["coins"] > 0:
			text = "通過師父的考驗！球探幣 +%d　修為 +%d" % [tr["coins"], tr["power"]]
		elif tr["passed"]:
			text = "又通過了一次，今天的獎勵已經領過"
		col.add_child(label(text, 20, GOOD if tr["passed"] else BAD, true, true))
	if dojo.ready_to_break():
		col.add_child(button("修為滿了，去渡劫！", func() -> void: _play(Dojo.TRIBULATION), true, 22))
	var again := button("▶  再練一次", func() -> void: _play(_game), not dojo.ready_to_break(), 22)
	again.name = "Again"
	col.add_child(again)
	var row := hbox(10)
	for b: Button in [button("換人或換難度", func() -> void: _go(Page.PICK)), button("回修煉場", func() -> void: _go(Page.HOME))]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	col.add_child(row)


func _tribulation_result(col: VBoxContainer, o: Dictionary) -> void:
	var realm_name: String = Dojo.REALMS[o["realm"]]["name"]
	if o["passed"]:
		col.add_child(label("突破成功！", 30, GOOD, false, true))
		col.add_child(label(realm_name, 84, Color("fde047"), false, true))
		col.add_child(label("修煉點 +%d%%　球探幣 +%d" % [roundi(o["realm"] * Dojo.REALM_BONUS * 100), o["coins"]], 21, Color.WHITE, true, true))
		var learned: Dictionary = Dojo.SKILLS[o["realm"] - 1]
		col.add_child(panel(label("學會功法「%s」\n%s" % [learned["name"], learned["desc"]], 21, GOOD, true, true)))
		for lv: Dictionary in Dojo.LEVELS:
			if lv["realm"] == o["realm"]:
				col.add_child(label("開放新難度「%s」：修煉點 ×%s" % [lv["name"], str(lv["bonus"])], 20, ACCENT.lightened(0.25), true, true))
	else:
		col.add_child(label("渡劫失敗", 54, BAD, false, true))
		col.add_child(label("修為散掉 %d。再修煉一下就能重新挑戰，師父說頭髮會長回來的。" % o["lost"], 20, DIM, true, true))
	var b := button("回修煉場", func() -> void: _go(Page.HOME), true, 22)
	b.name = "Home"
	col.add_child(b)
