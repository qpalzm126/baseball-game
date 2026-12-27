extends "res://scripts/game/overlay_screen.gd"
## 球員養成頁：一位球員的能力與潛力、調子、特訓、覺醒、羈絆。也負責賽後的成長報告。
## 資料都在 Roster 和它的 growth，這裡只負責顯示和操作，每次改動就存檔並發出 changed。

signal changed
signal model_requested(id: String, ids: Array)     # 看 3D 模型；ids 是可以接著換的球員

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Growth := preload("res://scripts/cards/growth.gd")
const Career := preload("res://scripts/modes/career.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const TeamScreen := preload("res://scripts/game/team_screen.gd")
const PlayerBadge := preload("res://scripts/game/player_badge.gd")

const GROWN := Color("fbbf24")
const REPORT_ROWS := 6          # 成長報告先列幾位，其餘只給人數

var roster: Roster
var career: Career
var _id := ""
var _key := "bat"               # 二刀流：看打擊還是投球
var _awaking := false           # 正在挑覺醒能力
var _message := ""
var _report := {}


## 能力條：原本的能力、特訓與修煉加上去的部分，以及潛力上限。
class StatBar:
	extends Control
	var base := 0.0
	var now := 0.0
	var limit := 0.0

	func _draw() -> void:
		var h := size.y
		var w := func(v: float) -> float: return size.x * clampf(v / CardRules.STAT_MAX, 0.0, 1.0)
		draw_rect(Rect2(0, 0, size.x, h), Color(1, 1, 1, 0.08))
		draw_rect(Rect2(0, 0, w.call(limit), h), Color(GROWN, 0.22))
		draw_rect(Rect2(0, 0, w.call(now), h), GROWN)
		draw_rect(Rect2(0, 0, w.call(base), h), CardRules.GRADE_COLORS[CardRules.grade(now)])


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career


func _ready() -> void:
	super()
	layer = 12                  # 蓋在組隊畫面和各模式的結果畫面上


func open(id: String) -> void:
	_id = id
	_key = "bat" if CardRules.is_batter(CardRules.card(id)) else "pit"
	_awaking = false
	_message = ""
	_report = {}
	open_page()


## 賽後成長報告（Growth.after_match 的回傳值）。沒有人上場就不顯示。
func show_report(report: Dictionary) -> void:
	if report["players"].is_empty():
		return
	_report = report
	open_page()


func _back() -> void:
	if _awaking:
		_awaking = false
		rebuild()
	else:
		close()


func _done(message: String) -> void:
	_message = message
	roster.save()
	changed.emit()
	rebuild()


func _build(page: VBoxContainer) -> void:
	if not _report.is_empty():
		_build_report(page)
	elif _awaking:
		_build_awaken(page)
	else:
		_build_player(page)


# ---------------------------------------------------------------- 球員頁

## 可以用的球員，陣容裡的排前面，用左右鍵切換。
func _others() -> Array:
	var ids: Array = CardRules.all_cards().map(func(c: Dictionary) -> String: return c["id"]).filter(roster.usable)
	var used := roster.slots.values()
	return ids.filter(func(id: String) -> bool: return id in used) + ids.filter(func(id: String) -> bool: return not id in used)


func _step(dir: int) -> void:
	var ids := _others()
	open(ids[posmod(ids.find(_id) + dir, ids.size())])


func _build_player(page: VBoxContainer) -> void:
	var c := CardRules.card(_id)
	var head := hbox(10)
	head.add_child(button("← 返回", close))
	head.add_child(label("球員養成", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("球探幣 %d" % career.coins(), 20 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label(_message if _message != "" else "上場比賽就會成長：打安打練接觸、長打練力量、三振練球速和變化。平民球員的潛力最大。", 17, GOOD if _message != "" else DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var body: BoxContainer = vbox(14) if _portrait else hbox(24)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	body.add_child(_build_profile(c))
	var right := vbox(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(_build_stats(c))
	right.add_child(_build_awake_panel(c))
	right.add_child(_build_bond_panel())
	right.add_child(_build_career_panel(c))


## 左欄：卡片、換人、調子、特訓。
func _build_profile(c: Dictionary) -> Control:
	var col := vbox(10)
	col.custom_minimum_size = Vector2(0 if _portrait else 330, 0)
	var row := hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var w := 170.0 if _portrait else 210.0
	var card := CardView.new(c, Vector2(w, w * CardView.BASE.y / CardView.BASE.x))
	card.show_growth(roster)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for dir: int in [-1, 1]:
		var b := button("◀" if dir < 0 else "▶", _step.bind(dir))
		b.name = "Prev" if dir < 0 else "Next"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		if dir < 0:
			row.add_child(card)
	col.add_child(row)
	var model := button("3D 模型", func() -> void: model_requested.emit(_id, _others()), false, 17)
	model.name = "Model"
	col.add_child(model)
	var g := roster.growth
	var m := g.mood(_id)
	var mood := hbox(10)
	var text := label("調子　%s" % Growth.MOODS[m + 2], 20, Growth.MOOD_COLORS[m + 2])
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mood.add_child(text)
	mood.add_child(label("能力 %+d" % g.mood_bonus(_id) if m != 0 else "能力不變", 17, DIM))
	var mood_col := vbox(6)
	mood_col.add_child(mood)
	var treat := button("請吃雞排　調子上升（%d 幣）" % roster.treat_cost() if m < 2 else "吃飽了，狀態好得不得了", func() -> void:
		if career.pay(roster.treat_cost()) and g.treat(_id):
			_done("%s啃完雞排，調子變成「%s」！" % [c["name"], Growth.MOODS[g.mood(_id) + 2]]), false, 17)
	treat.name = "Treat"
	treat.disabled = m >= 2 or career.coins() < roster.treat_cost()
	mood_col.add_child(treat)
	var club := roster.clubhouse
	if club.met.has(_id):
		var p: Dictionary = Roster.Clubhouse.Data.PERSONALITIES[Roster.Clubhouse.personality(_id)]
		mood_col.add_child(label("個性　%s　♥ %s" % [p["name"], Roster.Clubhouse.level_name(club.level(_id))], 17, p["color"], true))
	col.add_child(panel(mood_col, Color(1, 1, 1, 0.06), 12))
	var lv := roster.level(_id)
	var train: Button
	if lv >= Roster.TRAIN_COSTS.size():
		train = button("特訓滿級 Lv %d" % lv, func() -> void: pass, false, 17)
		train.disabled = true
	else:
		var cost: int = Roster.TRAIN_COSTS[lv]
		train = button("特訓 Lv %d → %d　全能力 +%d（%d 幣）" % [lv, lv + 1, Roster.TRAIN_POINTS, cost], func() -> void:
			if career.pay(cost) and roster.train(_id):
				_done("%s 特訓完成，升到 Lv %d！" % [c["name"], lv + 1]), career.coins() >= cost, 17)
		train.disabled = career.coins() < cost
	train.name = "Train"
	col.add_child(train)
	return col


func _build_stats(c: Dictionary) -> Control:
	var col := vbox(8)
	var head := hbox()
	var title := label("能力與潛力", 22, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if CardRules.is_batter(c) and CardRules.is_pitcher(c):
		var flip := button("看投球" if _key == "bat" else "看打擊", func() -> void:
			_key = "pit" if _key == "bat" else "bat"
			rebuild(), false, 16)
		flip.name = "Flip"
		flip.custom_minimum_size.y = 38
		head.add_child(flip)
	head.add_child(label("每項最多練到 +%d" % roster.growth.potential(_id), 17, DIM))
	col.add_child(head)
	var names: Array = CardRules.Data.BAT_STATS if _key == "bat" else CardRules.Data.PIT_STATS
	var now := roster.trained(c, _key)
	for i in 5:
		var s := roster.growth.stat(_id, _key, i)
		var row := hbox(10)
		var name := label(names[i], 19)
		name.custom_minimum_size = Vector2(44, 0)
		row.add_child(name)
		var grade := CardRules.grade(now[i])
		var value := label("%s %d" % [grade, roundi(now[i])], 19, CardRules.GRADE_COLORS[grade])
		value.custom_minimum_size = Vector2(56, 0)
		row.add_child(value)
		var bar := StatBar.new()
		bar.base = c[_key][i]
		bar.now = now[i]
		bar.limit = minf(now[i] + roster.growth.potential(_id) - int(s["up"]), CardRules.STAT_MAX)
		bar.custom_minimum_size = Vector2(0, 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var note := label("練滿了 +%d" % s["up"] if s["max"] else ("+%d　" % s["up"] if int(s["up"]) > 0 else "") + "再 %d 點 +1" % (int(s["need"]) - int(s["have"])), 16, GROWN if int(s["up"]) > 0 else DIM)
		note.custom_minimum_size = Vector2(136, 0)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(note)
		col.add_child(row)
	return panel(col, Color(1, 1, 1, 0.06), 14)


func _build_awake_panel(c: Dictionary) -> Control:
	var g := roster.growth
	var col := vbox(6)
	var on: bool = g.awake.has(_id)
	col.add_child(label("覺醒" if not on else "★ 已覺醒", 22, ACCENT))
	for t: String in g.traits(_id):
		var d: Dictionary = CardRules.Data.TRAITS[t]
		col.add_child(label("★ %s：%s" % [d["name"], d["desc"]], 17, GROWN if t == g.awake.get(_id, "") else Color.WHITE, true))
	if not on:
		var p := g.awake_progress(_id)
		if g.can_awake(_id):
			var b := button("覺醒！　挑一個新的特殊能力（%d 幣）" % Growth.AWAKE_COST, show_awaken, career.coins() >= Growth.AWAKE_COST, 18)
			b.name = "Awaken"
			b.disabled = career.coins() < Growth.AWAKE_COST
			col.add_child(b)
		else:
			col.add_child(label("修煉把能力加到 +%d 就能覺醒：%s學會第二個特殊能力，修煉上限再 +%d。" % [p["need"], c["name"], Growth.AWAKE_POTENTIAL], 16, DIM, true))
			var bar := ProgressBar.new()
			bar.max_value = p["need"]
			bar.value = p["have"]
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 10)
			bar.add_theme_stylebox_override("background", flat(Color(1, 1, 1, 0.12), 5, 0))
			bar.add_theme_stylebox_override("fill", flat(ACCENT, 5, 0))
			col.add_child(bar)
			col.add_child(label("%d / %d" % [p["have"], p["need"]], 15, DIM))
	return panel(col, Color(GROWN, 0.12) if on or g.can_awake(_id) else Color(1, 1, 1, 0.06), 14)


func _build_bond_panel() -> Control:
	var col := vbox(6)
	col.add_child(label("羈絆", 22, ACCENT))
	var mine := roster.growth.bond_list(roster.slots).filter(func(b: Dictionary) -> bool: return _id in b["bond"]["members"])
	if mine.is_empty():
		col.add_child(label("獨來獨往，還沒有羈絆。", 16, DIM))
	for b: Dictionary in mine:
		var on: bool = b["on"] and _id in b["have"]
		var mates: Array = b["bond"]["members"].filter(func(id: String) -> bool: return id != _id).map(func(id: String) -> String: return CardRules.card(id)["name"])
		col.add_child(label("%s　%s" % [b["bond"]["name"], "生效中" if on else "湊 %d 人生效" % b["need"]], 18, GOOD if on else Color.WHITE, true))
		col.add_child(label("和%s　%s" % ["、".join(mates), TeamScreen.bond_effect(b["bond"], b["bonus"])], 15, DIM, true))
	return panel(col, Color(1, 1, 1, 0.06), 14)


## 在你的球隊打出來的成績和稱號。
func _build_career_panel(c: Dictionary) -> Control:
	var g := roster.growth
	var col := vbox(6)
	col.add_child(label("在你的球隊", 22, ACCENT))
	var titles := g.titles(_id)
	if not titles.is_empty():
		col.add_child(label("稱號　" + "、".join(titles), 18, GROWN, true))
	for k: String in ["bat", "pit"]:
		if not c.has(k):
			continue
		var s := g.career_of(_id, k)
		if int(s.get("game", 0)) == 0:
			col.add_child(label("還沒%s過，派他上場吧。" % ("出賽打擊" if k == "bat" else "上場投球"), 16, DIM))
			continue
		var ab := int(s.get("ab", 0))
		var text := "出賽 %d　安打 %d　全壘打 %d　盜壘 %d　打擊率 %s" % [s["game"], s.get("hits", 0), s.get("hr", 0), s.get("sb", 0),
			("%.3f" % (float(s.get("hits", 0)) / ab)) if ab > 0 else "—"] if k == "bat" else "登板 %d　面對打者 %d　三振 %d" % [s["game"], s.get("pa", 0), s.get("k", 0)]
		col.add_child(label(text, 17, Color.WHITE, true))
		for m: Dictionary in Growth.MILESTONES[k]:
			var have := int(s.get(m["key"], 0))
			for step: Array in m["steps"]:
				if have < int(step[0]):
					col.add_child(label("%s %d / %d　拿到「%s」" % [m["text"], have, step[0], step[1]], 15, DIM))
					break
	return panel(col, Color(1, 1, 1, 0.06), 14)


# ---------------------------------------------------------------- 覺醒

func show_awaken() -> void:
	_awaking = true
	_message = ""
	rebuild()


func _build_awaken(page: VBoxContainer) -> void:
	var c := CardRules.card(_id)
	var col := centered(page, 760)
	col.add_child(label("%s 要覺醒了！" % c["name"], 30 if _portrait else 40, GROWN, false, true))
	col.add_child(label("選一個新的特殊能力，選了就不能換", 18, DIM, false, true))
	for t: String in roster.growth.awake_choices(_id):
		var d: Dictionary = CardRules.Data.TRAITS[t]
		var made := tile(func() -> void:
			if career.pay(Growth.AWAKE_COST) and roster.growth.awaken(_id, t):
				_awaking = false
				_done("%s覺醒了！學會「%s」，修煉上限 +%d" % [c["name"], d["name"], Growth.AWAKE_POTENTIAL]), Color(GROWN, 0.12), Color(GROWN, 0.6))
		(made[0] as Button).name = "Pick_" + t
		made[1].add_child(label("★ " + d["name"], 24, GROWN))
		made[1].add_child(label(d["desc"], 17, Color.WHITE, true))
		col.add_child(made[0])
	col.add_child(button("再想想", _back))


# ---------------------------------------------------------------- 賽後成長報告

func _build_report(page: VBoxContainer) -> void:
	var col := centered(page, 820)
	col.add_child(label("賽後成長", 30 if _portrait else 40, ACCENT, false, true))
	var players: Array = _report["players"].duplicate()
	var weight := func(l: Dictionary) -> int:
		var n := 0
		for i in 5:
			n += int(l["ups"][i]) * 1000 + int(l["points"][i])
		return n + (5000 if l["ready"] else 0)
	players.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return weight.call(a) > weight.call(b))
	var rows := []
	for b: Dictionary in _report["bonds"]:
		rows.append(panel(label("♥ 羈絆「%s」升到 %d 級！　%s" % [b["bond"]["name"], b["level"], TeamScreen.bond_effect(b["bond"], Growth.BOND_BONUS[int(b["level"]) - 1])], 18, GOOD, true), Color(GOOD, 0.16), 12))
	for m: Dictionary in _report["milestones"].slice(0, 3):
		rows.append(panel(label("★ %s　%s，獲得稱號「%s」" % [CardRules.card(m["id"])["name"], m["text"], m["name"]], 18, GROWN, true), Color(GROWN, 0.18), 12))
	if _report.has("wish"):
		rows.append(_wish_row(_report["wish"]))
	var shown := maxi(2, REPORT_ROWS - rows.size())     # 有大消息時少列幾位，一頁放得下
	for l: Dictionary in players.slice(0, shown):
		rows.append(_report_row(l))
	for r: Control in rows:
		col.add_child(r)
	if players.size() > shown:
		col.add_child(label("其他 %d 位也累積了修煉點" % (players.size() - shown), 16, DIM, false, true))
	if _report.has("coach"):
		var coach: Dictionary = _report["coach"]
		col.add_child(label("%s：「%s」" % [coach["name"], coach["text"]], 18, coach["color"], true, true))
	var ok := button("繼續", close, true, 24)
	ok.name = "Ok"
	ok.custom_minimum_size.x = col.custom_minimum_size.x
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(ok)               # 放在捲動區外面，列再多也按得到
	for i in rows.size():            # 一列一列亮起來
		rows[i].modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.08 * i)
		t.tween_property(rows[i], "modulate:a", 1.0, 0.2)


## 賽前約定的結果。
func _wish_row(w: Dictionary) -> Control:
	var name: String = CardRules.card(w["id"])["name"]
	if not w["done"]:
		return panel(label("約定　%s想%s，這次還差一點，下次再來。" % [name, w["name"]], 17, DIM, true), Color(1, 1, 1, 0.05), 12)
	var got := ["交情 +%d" % w["trust"], "調子上升"]
	for p: Dictionary in w["points"]:
		if int(p["gained"]) > 0:
			got.append("%s %s" % [p["name"], "+%d" % p["ups"] if int(p["ups"]) > 0 else "修煉點 +%d" % p["gained"]])
	if int(w["level"]) > 0:
		got.append("成為「%s」" % Roster.Clubhouse.level_name(w["level"]))
	return panel(label("♥ 約定達成！%s說要%s，真的做到了　%s" % [name, w["name"], "、".join(got)], 18, Color("fb7185"), true), Color(Color("fb7185"), 0.16), 12)


func _report_row(l: Dictionary) -> Control:
	var c := CardRules.card(l["id"])
	var names: Array = CardRules.Data.BAT_STATS if l["key"] == "bat" else CardRules.Data.PIT_STATS
	var up := false
	var row := hbox(12)
	row.add_child(PlayerBadge.new(c, 46))
	var who := vbox(0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.custom_minimum_size = Vector2(118 if _portrait else 170, 0)
	who.add_child(label(c["name"], 20))
	var m: Array = l["mood"]
	if int(m[1]) != int(m[0]):          # 調子有變才寫
		who.add_child(label("%s　%s" % [Growth.MOODS[int(m[1]) + 2], "↑" if int(m[1]) > int(m[0]) else "↓"], 15, Growth.MOOD_COLORS[int(m[1]) + 2]))
	row.add_child(who)
	var chips := HFlowContainer.new()
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chips.add_theme_constant_override("h_separation", 14)
	if l["ready"]:
		chips.add_child(label("★ 可以覺醒了！", 20, GROWN))
	var near := {}                      # 沒有升的人：只寫最接近升級的那一項
	for i in 5:
		if int(l["ups"][i]) > 0:
			up = true
			chips.add_child(label("%s +%d" % [names[i], l["ups"][i]], 20, GROWN))
		elif int(l["points"][i]) > 0:
			var s := roster.growth.stat(l["id"], l["key"], i)
			var left := int(s["need"]) - int(s["have"])
			if near.is_empty() or left < int(near["left"]):
				near = {"left": left, "name": names[i]}
	if chips.get_child_count() == 0 and not near.is_empty():
		chips.add_child(label("%s 再 %d 點就 +1" % [near["name"], near["left"]], 17, DIM))
	row.add_child(chips)
	return panel(row, Color(GROWN, 0.14) if up or l["ready"] else Color(1, 1, 1, 0.05), 12)
