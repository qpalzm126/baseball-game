extends "res://scripts/game/overlay_screen.gd"
## 草根傳奇的畫面：入口（自創球員名單）、創角、選學長、每週行動、事件、考驗、畢業。規則都在 modes/legend.gd。

signal graduated(id: String)        # 新的自創球員卡加入球隊

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Career := preload("res://scripts/modes/career.gd")
const Legend := preload("res://scripts/modes/legend.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Radar := preload("res://scripts/game/radar.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

const GOLD := Color("fbbf24")
const GRADUATE_COINS := 150
const MOODS := ["低潮", "煩悶", "平常心", "開心", "鬥志滿滿"]
const START_PITCHES := ["SL", "CU", "CH", "FS", "KN"]

var roster: Roster
var career: Career
var legend := Legend.new()
var _page := "home"                 # home、create、mentors、run
var _def := {}
var _mentors: Array = []
var _last := {}                     # 上一個動作的結果，顯示在下一頁上方
var _trait := ""                    # 畢業時選的特殊能力
var _retiring := ""                 # 正在確認要不要退休的卡


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career
	legend.rng.randomize()
	legend.load_from()


func _ready() -> void:
	super()


func open() -> void:
	_page = "home"
	_last = {}
	_retiring = ""
	open_page()


func _go(page: String) -> void:
	_page = page
	rebuild()


func _back() -> void:
	match _page:
		"home":
			close()
		"mentors":
			_go("create")
		_:
			_last = {}
			_go("home")


func _build(page: VBoxContainer) -> void:
	match _page:
		"home":
			_build_home(page)
		"create":
			_build_create(page)
		"mentors":
			_build_mentors(page)
		"run":
			match legend.run["phase"]:
				"week":
					_build_week(page)
				"event":
					_build_event(page)
				"exam":
					_build_exam(page)
				"done":
					_build_done(page)


func _head(page: VBoxContainer, back: String, title: String) -> HBoxContainer:
	var head := hbox(14)
	head.add_child(button(back, _back))
	head.add_child(label(title, 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	page.add_child(head)
	return head


## 可以捲動的內容欄。
func _body(page: VBoxContainer, separation := 12) -> VBoxContainer:
	var s := scroller()
	page.add_child(s)
	var col := vbox(separation)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(col)
	return col


# ---------------------------------------------------------------- 入口

func _build_home(page: VBoxContainer) -> void:
	_head(page, "← 主選單", "草根傳奇")
	var col := _body(page)
	col.add_child(label("從搬水的第十八號球員開始，花 24 週把一個無名小卒練成你自己的球員卡。一趟大約五分鐘，隨時可以離開，下次接著練。", 18, DIM, true))
	if legend.active():
		var r := legend.run
		var go := button("繼續：%s　%s　第 %d 週" % [r["name"], Legend.Data.CHAPTERS[legend.chapter()]["name"], r["week"]], _go.bind("run"), true, 24)
		go.name = "Continue"
		go.custom_minimum_size.y = 64
		col.add_child(go)
	else:
		var full := roster.my_cards().size() >= Legend.MAX_CARDS
		var b := button("名額滿了，先讓一位退休" if full else "開始新的生涯", func() -> void:
			_new_def()
			_go("create"), not full, 24)
		b.name = "New"
		b.disabled = full
		b.custom_minimum_size.y = 64
		col.add_child(b)
	var mine := roster.my_cards()
	col.add_child(label("我的自創球員　%d / %d" % [mine.size(), Legend.MAX_CARDS], 22, ACCENT))
	if mine.is_empty():
		col.add_child(label("還沒有人畢業。自創球員的 cost 比同樣能力的卡少 %d。" % Legend.DISCOUNT, 17, DIM, true))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	col.add_child(flow)
	for c: Dictionary in mine:
		var id: String = c["id"]
		var box := vbox(6)
		var v := CardView.new(c, CardView.BASE * 1.3)
		v.show_growth(roster)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(v)
		var out := button("真的要退休？" if _retiring == id else "退休", func() -> void:
			if _retiring == id:
				roster.retire(id)
				roster.save()
				_retiring = ""
			else:
				_retiring = id
			rebuild(), false, 16)
		out.name = "Retire_" + id
		out.custom_minimum_size.y = 40
		if _retiring == id:
			out.add_theme_color_override("font_color", BAD)
		box.add_child(out)
		flow.add_child(box)


# ---------------------------------------------------------------- 創角

func _new_def() -> void:
	_def = {"name": Legend.random_name(legend.rng), "no": legend.rng.randi_range(1, 99), "key": "bat", "origin": "market", "gender": ["M", "F"][legend.rng.randi() % 2], "side": 1, "pos": "CF", "pitch": "SL"}
	_mentors = []


func _pick(key: String, value: Variant) -> void:
	_def[key] = value
	if key == "key":
		_mentors = []
	rebuild()


## 一排選項，options：[[值, 文字], …]。
func _choices(key: String, options: Array) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for o: Array in options:
		var b := button(o[1], _pick.bind(key, o[0]), _def[key] == o[0], 18)
		b.name = "%s_%s" % [key, o[0]]
		b.custom_minimum_size = Vector2(76, 46)
		row.add_child(b)
	return row


func _build_create(page: VBoxContainer) -> void:
	_head(page, "← 返回", "創造球員")
	var col := _body(page)
	var who := hbox(12)
	who.add_child(label("#%d　%s" % [_def["no"], _def["name"]], 34, GOLD))
	var roll := button("換名字和背號", func() -> void:
		_def["name"] = Legend.random_name(legend.rng)
		_def["no"] = legend.rng.randi_range(1, 99)
		rebuild(), false, 18)
	roll.name = "Reroll"
	who.add_child(roll)
	col.add_child(who)
	var bat: bool = _def["key"] == "bat"
	col.add_child(_choices("gender", [["M", "男生"], ["F", "女生"]]))
	col.add_child(_choices("key", [["bat", "野手"], ["pit", "投手"]]))
	col.add_child(_choices("side", [[1, "右打" if bat else "右投"], [-1, "左打" if bat else "左投"]]))
	if bat:
		col.add_child(_choices("pos", CardRules.FIELD_SLOTS.map(func(s: String) -> Array: return [s, CardRules.SLOT_NAMES[s]])))
	else:
		col.add_child(label("決勝球（過關之後會再學新球種）", 17, DIM))
		col.add_child(_choices("pitch", START_PITCHES.map(func(k: String) -> Array: return [k, PitchLibrary.PITCHES[k]["name"]])))
	col.add_child(label("出身", 22, ACCENT))
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	var names: Array = CardRules.Data.BAT_STATS if bat else CardRules.Data.PIT_STATS
	for o: Dictionary in Legend.Data.ORIGINS:
		var on: bool = _def["origin"] == o["id"]
		var made := tile(_pick.bind("origin", o["id"]), Color(ACCENT, 0.2) if on else Color(1, 1, 1, 0.06), ACCENT if on else Color.TRANSPARENT)
		(made[0] as Button).name = "Origin_" + str(o["id"])
		made[1].add_child(label(o["name"], 22, GOLD if on else Color.WHITE))
		made[1].add_child(label(o["desc"], 16, DIM, true))
		made[1].add_child(label("　".join(range(5).map(func(i: int) -> String: return "%s %d" % [names[i], o[_def["key"]][i]])), 16))
		grid.add_child(made[0])
	var next := button("下一步：找三位學長帶你", _go.bind("mentors"), true, 22)
	next.name = "Next"
	page.add_child(next)


# ---------------------------------------------------------------- 選學長

func _build_mentors(page: VBoxContainer) -> void:
	_head(page, "← 返回", "選三位學長　%d / %d" % [_mentors.size(), Legend.MENTORS])
	var key: String = _def["key"]
	page.add_child(label("從你收藏的球員裡挑。學長在場時訓練效果更好，在他的專長上最明顯；一起練 %d 次，他會把自己的特殊能力教給你。" % Legend.TEACH_AT, 17, DIM, true))
	var s := scroller()
	page.add_child(s)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	s.add_child(flow)
	var names: Array = CardRules.Data.BAT_STATS if key == "bat" else CardRules.Data.PIT_STATS
	var pool := CardRules.all_cards().filter(func(c: Dictionary) -> bool: return c.has(key) and roster.usable(c["id"]))
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return CardRules.cost_of(a) > CardRules.cost_of(b))
	for c: Dictionary in pool:
		var id: String = c["id"]
		var box := vbox(2)
		box.custom_minimum_size.x = 120
		var v := CardView.new(c, CardView.BASE)
		v.name = "Mentor_" + id
		v.selected = id in _mentors
		v.pressed.connect(func() -> void:
			if id in _mentors:
				_mentors.erase(id)
			elif _mentors.size() < Legend.MENTORS:
				_mentors.append(id)
			rebuild())
		box.add_child(v)
		box.add_child(label("專長 " + names[Legend.specialty(id, key)], 15, DIM, false, true))
		var t: String = c.get("trait", "")
		box.add_child(label("★ " + CardRules.Data.TRAITS[t]["name"] if Legend._fits_trait(t) else "—", 15, GOLD if t != "" else DIM, false, true))
		flow.add_child(box)
	var ready := _mentors.size() == Legend.MENTORS
	var go := button("踏上傳奇之路！" if ready else "還要選 %d 位" % (Legend.MENTORS - _mentors.size()), func() -> void:
		legend.start(_def, _mentors)
		legend.save()
		_last = {}
		_go("run"), ready, 22)
	go.name = "Begin"
	go.disabled = not ready
	page.add_child(go)


# ---------------------------------------------------------------- 每週行動

func _names() -> Array:
	return CardRules.Data.BAT_STATS if legend.run["key"] == "bat" else CardRules.Data.PIT_STATS


func _do(result: Dictionary) -> void:
	_last = result
	legend.save()
	rebuild()


static func _bar(value: float, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 100
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 14)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("background", flat(Color(1, 1, 1, 0.12), 7, 0))
	b.add_theme_stylebox_override("fill", flat(color, 7, 0))
	return b


## 精力、心情與五項能力。
func _status() -> Control:
	var r := legend.run
	var col := vbox(8)
	var top := hbox(10)
	var e := float(r["energy"])
	top.add_child(label("精力", 18))
	top.add_child(_bar(e, GOOD if e >= Legend.FAIL_FROM else (ACCENT if e >= 20.0 else BAD)))
	top.add_child(label(str(int(e)), 18))
	var m := int(r["mood"])
	top.add_child(label("　心情 " + MOODS[m + 2], 18, [BAD, BAD, DIM, GOOD, GOLD][m + 2]))
	col.add_child(top)
	var stats := hbox(6)
	for i in 5:
		var v: float = r["stats"][i]
		var g := CardRules.grade(v)
		var box := vbox(0)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(label(_names()[i], 16, DIM, false, true))
		box.add_child(label("%s %d" % [g, roundi(v)], 22, CardRules.GRADE_COLORS[g], false, true))
		stats.add_child(box)
	col.add_child(stats)
	if not r["traits"].is_empty():
		col.add_child(label("學到的能力：" + "、".join(r["traits"].map(func(t: String) -> String: return CardRules.Data.TRAITS[t]["name"])), 16, GOLD, true))
	return panel(col, Color(1, 1, 1, 0.07), 14)


## 上一個動作的結果。
func _news() -> Control:
	var col := vbox(4)
	col.add_child(label(_last["text"], 19, Color.WHITE if _last["good"] else BAD, true))
	var parts := []
	for i in 5:
		if int(_last["stats"][i]) != 0:
			parts.append("%s %+d" % [_names()[i], _last["stats"][i]])
	if int(_last["energy"]) != 0:
		parts.append("精力 %+d" % _last["energy"])
	if int(_last["mood"]) != 0:
		parts.append("心情" + ("變好" if int(_last["mood"]) > 0 else "變差"))
	if not parts.is_empty():
		col.add_child(label("　".join(parts), 17, GOLD, true))
	if _last["trait"] != "":
		var t: Dictionary = CardRules.Data.TRAITS[_last["trait"]]
		col.add_child(label("★ 學會「%s」：%s" % [t["name"], t["desc"]], 17, GOLD, true))
	if _last.has("pitch"):
		col.add_child(label("★ 學會新球種「%s」" % PitchLibrary.PITCHES[_last["pitch"]]["name"], 17, GOLD, true))
	if _last.get("over", false):
		col.add_child(label("考驗過關！" if _last["passed"] else "考驗沒過，但傳奇還沒結束。", 19, GOOD if _last["passed"] else ACCENT, true))
	return panel(col, Color(GOOD, 0.13) if _last["good"] else Color(BAD, 0.13), 14)


func _run_head(page: VBoxContainer) -> void:
	var r := legend.run
	var head := _head(page, "← 先休息", r["name"])
	head.add_child(label("%s　第 %d / %d 週" % [Legend.Data.CHAPTERS[legend.chapter()]["name"], r["week"], Legend.WEEKS], 18 if _portrait else 22, ACCENT))


func _build_week(page: VBoxContainer) -> void:
	_run_head(page)
	var r := legend.run
	var ch: Dictionary = Legend.Data.CHAPTERS[legend.chapter()]
	var col := _body(page, 10)
	if not _last.is_empty():
		col.add_child(_news())
	if (int(r["week"]) - 1) % Legend.CHAPTER_WEEKS == 0:
		col.add_child(label(ch["intro"], 18, Color.WHITE, true))
	col.add_child(_status())
	var left := legend.weeks_to_exam()
	col.add_child(label("這週結束就是%s！" % ch["exam"] if left == 1 else "離%s還有 %d 週，建議能力 %d 以上" % [ch["exam"], left, ch["need"]], 17, ACCENT if left <= 2 else DIM, true))
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	col.add_child(grid)
	var ds := legend.drills()
	for i in 5:
		grid.add_child(_drill_tile(i, ds[i]))
	var rest := hbox(10)
	for a: Array in [["Rest", "休息　精力 +%d" % (Legend.REST_ENERGY + int(Legend.origin(r["origin"])["rest"])), legend.rest], ["Play", "出去玩　心情變好", legend.hang_out]]:
		var act: Callable = a[2]
		var b := button(a[1], func() -> void: _do(act.call()), a[0] == "Rest" and float(r["energy"]) < 35.0, 19)
		b.name = a[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 58
		rest.add_child(b)
	page.add_child(rest)


func _drill_tile(i: int, d: Dictionary) -> Button:
	var hot: bool = d["hot"]
	var made := tile(func() -> void: _do(legend.train(i)), Color(GOLD, 0.2) if hot else Color(1, 1, 1, 0.07), GOLD if hot else Color.TRANSPARENT)
	(made[0] as Button).name = "Drill%d" % i
	var row := hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := label("%s　Lv %d" % [d["name"], d["level"]], 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	if float(d["fail"]) > 0.0:
		row.add_child(label("受傷 %d%%" % roundi(float(d["fail"]) * 100), 16, BAD))
	row.add_child(label("精力 -%d" % d["energy"], 16, DIM))
	made[1].add_child(row)
	var gains := []
	for k in 5:
		if int(d["gains"][k]) > 0:
			gains.append("%s +%d" % [_names()[k], d["gains"][k]])
	var line := hbox(12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(label("　".join(gains), 18, GOLD))
	if not d["mentors"].is_empty():
		var who: Array = d["mentors"].map(func(id: String) -> String:
			return "%s %s" % [CardRules.card(id)["name"], "♥".repeat(mini(Legend.TEACH_AT, int(legend.run["friends"].get(id, 0))))])
		line.add_child(label(("默契！" if hot else "") + "、".join(who), 16, Color("f9a8d4"), true))
	made[1].add_child(line)
	return made[0]


# ---------------------------------------------------------------- 事件與考驗

func _build_event(page: VBoxContainer) -> void:
	_run_head(page)
	var col := centered(page, 760)
	if not _last.is_empty():
		col.add_child(_news())
	var e := legend.event()
	col.add_child(label(e["title"], 32, GOLD, false, true))
	col.add_child(label(e["text"], 21, Color.WHITE, true, true))
	for i: int in e["options"].size():
		var o: Dictionary = e["options"][i]
		var sure := float(o.get("chance", 1.0)) >= 1.0
		var b := button(o["name"] + ("" if sure else "（賭一把 %d%%）" % roundi(float(o["chance"]) * 100)), func() -> void: _do(legend.choose(i)), false, 21)
		b.name = "Option%d" % i
		b.custom_minimum_size.y = 62
		col.add_child(b)


func _build_exam(page: VBoxContainer) -> void:
	_run_head(page)
	var col := centered(page, 760)
	var e: Dictionary = legend.run["exam"]
	if not _last.is_empty():
		col.add_child(_news())
	col.add_child(label(Legend.Data.CHAPTERS[legend.chapter()]["exam"], 38, GOLD, false, true))
	col.add_child(label("關鍵時刻 %d / %d　已經成功 %d 次，成功 %d 次就過關" % [int(e["round"]) + 1, Legend.ROUNDS, e["wins"], Legend.PASS], 19, DIM, true, true))
	var ps := legend.plays()
	for i in 3:
		var p: Dictionary = ps[i]
		var chance := float(p["chance"])
		var made := tile(func() -> void: _do(legend.play(i)), Color(1, 1, 1, 0.08))
		(made[0] as Button).name = "Play%d" % i
		var row := hbox(10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := label(p["name"], 23)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		row.add_child(label("%d%%" % roundi(chance * 100), 24, GOOD if chance >= 0.6 else (ACCENT if chance >= 0.4 else BAD)))
		made[1].add_child(row)
		made[1].add_child(label("看%s%s" % [_names()[p["stat"]], "，用過了會被看穿" if int(p["repeat"]) > 0 else ""], 16, DIM))
		col.add_child(made[0])
	if not _portrait:
		col.add_child(label("同一招連續用，成功率會下降", 16, DIM, false, true))


# ---------------------------------------------------------------- 畢業

func _build_done(page: VBoxContainer) -> void:
	_run_head(page)
	var r := legend.run
	var s := scroller()
	page.add_child(s)
	var col := vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(col)
	if not _last.is_empty():
		col.add_child(_news())
	var c := legend.card(roster.next_custom_id(), _trait)
	var rarity := CardRules.rarity_of(c)
	col.add_child(label("%s 畢業了！　%s　cost %d" % [r["name"], rarity, CardRules.cost_of(c)], 28 if _portrait else 36, CardRules.RARITY_COLORS[rarity].lightened(0.35), true, true))
	var row := hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var v := CardView.new(c, CardView.BASE * 1.6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var radar := Radar.new()
	radar.custom_minimum_size = Vector2(280, 250)
	radar.color = CardRules.RARITY_COLORS[rarity].lightened(0.2)
	radar.show_stats(_names(), c[r["key"]])
	row.add_child(radar)
	col.add_child(row)
	col.add_child(label("「%s」" % c["note"], 18, DIM, true, true))
	if r["traits"].is_empty():
		col.add_child(label("這一趟沒有學到特殊能力，之後可以靠覺醒補上。", 17, DIM, true, true))
	else:
		col.add_child(label("帶走一個特殊能力", 21, ACCENT, false, true))
		for t: String in r["traits"]:
			var d: Dictionary = CardRules.Data.TRAITS[t]
			var made := tile(func() -> void:
				_trait = t
				rebuild(), Color(GOLD, 0.22) if _trait == t else Color(1, 1, 1, 0.07), GOLD if _trait == t else Color.TRANSPARENT)
			(made[0] as Button).name = "Trait_" + t
			made[1].add_child(label("★ " + d["name"], 20, GOLD))
			made[1].add_child(label(d["desc"], 16, Color.WHITE, true))
			col.add_child(made[0])
	var need: bool = _trait == "" and not r["traits"].is_empty()
	var take := button("先選一個特殊能力" if need else "加入我的球隊（球探幣 +%d）" % GRADUATE_COINS, func() -> void:
		roster.add_custom(c)
		roster.save()
		legend.finish()
		legend.save()
		career.earn(GRADUATE_COINS)
		_trait = ""
		_last = {}
		_page = "home"
		graduated.emit(c["id"])
		rebuild(), not need, 24)
	take.name = "Join"
	take.disabled = need
	page.add_child(take)
