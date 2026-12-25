extends "res://scripts/game/overlay_screen.gd"
## 休息室的畫面：紀念品、球員交情、約人出去，以及一則一則的球員故事。規則在 cards/clubhouse.gd。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Clubhouse := preload("res://scripts/cards/clubhouse.gd")
const Career := preload("res://scripts/modes/career.gd")
const CardView := preload("res://scripts/game/card_view.gd")

signal staff_requested

const GOLD := Color("fbbf24")
const HEART := Color("fb7185")
const GRADES := {"great": ["說到心坎裡了！", GOLD], "ok": ["還不錯", GOOD], "bad": ["踩到地雷了……", BAD]}

var roster: Roster
var career: Career
var rng := RandomNumberGenerator.new()
var _result := {}               # 剛選完的結果，非空就顯示結果頁
var _single := false            # 比賽後自己跳出來的故事：看完直接關掉，不回休息室


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career
	rng.randomize()


func _ready() -> void:
	super()
	_cover = 0.985
	layer = 12                  # 蓋在組隊畫面和各模式的結果畫面上


func open() -> void:
	_single = false
	_result = {}
	open_page()


## 比賽後：有故事在等就直接打開它。
func open_story() -> void:
	if not roster.clubhouse.story.is_empty():
		_single = true
		_result = {}
		open_page()


func refresh() -> void:
	if visible:
		rebuild()


func _back() -> void:
	if not _result.is_empty():
		_next()
	else:
		close()


func _next() -> void:
	_result = {}
	if _single:
		close()
	else:
		rebuild()


func _build(page: VBoxContainer) -> void:
	if not _result.is_empty():
		_build_result(page)
	elif not roster.clubhouse.story.is_empty():
		_build_story(page)
	else:
		_build_home(page)


# ---------------------------------------------------------------- 休息室

func _build_home(page: VBoxContainer) -> void:
	var club := roster.clubhouse
	var head := hbox(12)
	head.add_child(button("← 返回", close))
	head.add_child(label("休息室", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("邀約 %d / %d" % [club.invites, Clubhouse.MAX_INVITES], 20 if _portrait else 24, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label("約一位球員出去，聊聊天，摸清楚他的個性。" if club.invites > 0 else "打完一場完整的比賽，就能約一位球員出去。", 17, DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var body: BoxContainer = vbox(14) if _portrait else hbox(24)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var shelf := vbox(12)
	shelf.add_child(_build_staff())
	shelf.add_child(_build_shelf())
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf.size_flags_stretch_ratio = 0.7
	var people := vbox(8)
	people.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids := roster.members()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(club.trust.get(a, 0)) > int(club.trust.get(b, 0)))
	for id: String in ids:
		people.add_child(_person(id))
	if ids.is_empty():
		people.add_child(label("陣容裡還沒有人。", 18, DIM))
	for part: Control in [shelf, people] if _portrait else [people, shelf]:
		body.add_child(part)


func _person(id: String) -> Control:
	var club := roster.clubhouse
	var c := CardRules.card(id)
	var row := hbox(12)
	var who := vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := hbox(10)
	name.add_child(label(c["name"], 21))
	name.add_child(_personality(id, 16))
	who.add_child(name)
	who.add_child(_trust_line(id))
	row.add_child(who)
	var m := roster.growth.mood(id)
	var mood := label(Roster.Growth.MOODS[m + 2], 16, Roster.Growth.MOOD_COLORS[m + 2])
	mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mood)
	var go := button("約出去", func() -> void:
		if roster.clubhouse.invite(id, roster.members(), rng):
			roster.save()
			rebuild(), club.invites > 0, 18)
	go.name = "Invite_" + id
	go.disabled = club.invites <= 0
	go.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(go)
	return panel(row, Color(HEART, 0.12) if club.level(id) > 0 else Color(1, 1, 1, 0.05), 12)


func _personality(id: String, font_size: int) -> Label:
	if not roster.clubhouse.met.has(id):
		return label("個性？", font_size, DIM)
	var p: Dictionary = Clubhouse.Data.PERSONALITIES[Clubhouse.personality(id)]
	return label(p["name"], font_size, p["color"])


## 「♥♥♡ 麻吉　還差 3」。
func _trust_line(id: String) -> Label:
	var club := roster.clubhouse
	var lv := club.level(id)
	var top := Clubhouse.LEVELS.size()
	var hearts := "♥".repeat(lv) + "♡".repeat(top - lv)
	var next := "" if lv >= top else "　再 %d 點升級" % (int(Clubhouse.LEVELS[lv]["need"]) - int(club.trust.get(id, 0)))
	return label("%s %s%s" % [hearts, Clubhouse.level_name(lv), next], 16, HEART if lv > 0 else DIM)


func _build_staff() -> Control:
	var names: Array = roster.staff.active.map(func(id: String) -> String: return roster.staff.coach(id)["name"])
	var b := button("教練團　%s　▶" % ("、".join(names) if not names.is_empty() else "還沒有人，去聘請"), func() -> void: staff_requested.emit(), false, 18)
	b.name = "Staff"
	b.visible = roster.unlocked("staff")
	return b


func _build_shelf() -> Control:
	var club := roster.clubhouse
	var col := vbox(8)
	col.add_child(label("紀念品架　%d / %d" % [club.keepsakes.size(), Clubhouse.Data.KEEPSAKES.size()], 22, ACCENT))
	col.add_child(label("每一件讓贏球多拿 %d 球探幣，現在 +%d。" % [Clubhouse.KEEP_COINS, club.win_coins()], 16, DIM, true))
	for k: String in Clubhouse.Data.KEEPSAKES:
		var d: Dictionary = Clubhouse.Data.KEEPSAKES[k]
		var on: bool = k in club.keepsakes
		if _portrait and not on:        # 直式放在最上面，只列拿到的，球員名單才不會被擠下去
			continue
		var item := vbox(0)
		item.add_child(label("★ " + d["name"] if on else "？？？", 19, GOLD if on else DIM))
		if on:
			item.add_child(label(d["story"], 15, DIM, true))
		col.add_child(item)
	return panel(col, Color(1, 1, 1, 0.06), 16)


# ---------------------------------------------------------------- 故事

func _build_story(page: VBoxContainer) -> void:
	var club := roster.clubhouse
	var s := Clubhouse.story_of(club.story["id"])
	var col := centered(page, 860)
	col.add_child(label(club.text(s["title"]), 30 if _portrait else 38, ACCENT, true, true))
	var cast := hbox(18)
	cast.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in [club.story["a"], club.story["b"]]:
		if id != "":
			cast.add_child(_actor(id, id == club.story["a"]))
	col.add_child(cast)
	col.add_child(label(club.text(s["text"]), 21, Color.WHITE, true, true))
	if club.met.has(club.story["a"]):
		col.add_child(label("%s：%s" % [CardRules.card(club.story["a"])["name"], Clubhouse.Data.PERSONALITIES[Clubhouse.personality(club.story["a"])]["hint"]], 17, DIM, true, true))
	for i in s["options"].size():
		var o: Dictionary = s["options"][i]
		var cost := int(o.get("cost", 0))
		var b := button(club.text(o["name"]) + ("（%d 幣）" % cost if cost > 0 else ""), _choose.bind(i, cost), false, 21)
		b.name = "Option%d" % i
		b.custom_minimum_size.y = 58
		b.disabled = career.coins() < cost
		col.add_child(b)


func _actor(id: String, lead: bool) -> Control:
	var col := vbox(2)
	var w := 118.0 if lead else 96.0
	var v := CardView.new(CardRules.card(id), Vector2(w, w * CardView.BASE.y / CardView.BASE.x))
	v.show_growth(roster)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(v)
	var p := _personality(id, 17)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(p)
	return col


func _choose(i: int, cost: int) -> void:
	if cost > 0 and not career.pay(cost):
		return
	_result = roster.clubhouse.choose(i, roster.members(), rng)
	if int(_result["coins"]) > 0:
		career.earn(_result["coins"])
	roster.save()
	rebuild()


func _build_result(page: VBoxContainer) -> void:
	var r := _result
	var id: String = r["a"]
	var who: String = CardRules.card(id)["name"]
	var col := centered(page, 760)
	var g: Array = GRADES[r["grade"]]
	var title := label(g[0], 32 if _portrait else 42, g[1], false, true)
	col.add_child(title)
	var cast := hbox(0)
	cast.alignment = BoxContainer.ALIGNMENT_CENTER
	cast.add_child(_actor(id, true))
	col.add_child(cast)
	col.add_child(label(r["text"], 22, Color.WHITE, true, true))
	var rows := vbox(6)
	if r["learned"]:
		var p: Dictionary = Clubhouse.Data.PERSONALITIES[Clubhouse.personality(id)]
		rows.add_child(label("原來%s的個性是「%s」：%s" % [who, p["name"], p["hint"]], 18, p["color"], true))
	if int(r["trust"][1]) > int(r["trust"][0]):
		rows.add_child(label("♥ 和%s的交情 +%d" % [who, int(r["trust"][1]) - int(r["trust"][0])], 18, HEART, true))
	for up: Array in [[id, r["level"]], [r["b"], r["level_b"]]]:
		if int(up[1]) > 0:
			rows.add_child(label("♥ 你和%s成為「%s」了！%s" % [CardRules.card(up[0])["name"], Clubhouse.level_name(up[1]), "從此他的調子不會低於普通。" if int(up[1]) == Clubhouse.LEVELS.size() else ""], 20, HEART, true))
	for m: String in r["moods"]:
		var step: Array = r["moods"][m]
		var up := int(step[1]) > int(step[0])
		rows.add_child(label("%s　調子%s：%s" % [CardRules.card(m)["name"], "上升" if up else "下滑", Roster.Growth.MOODS[int(step[1]) + 2]], 18, GOOD if up else BAD, true))
	for p: Dictionary in r["points"]:
		if int(p["gained"]) > 0:
			rows.add_child(label("%s　%s修煉點 +%d%s" % [CardRules.card(p["id"])["name"], p["name"], p["gained"], "，能力 +%d" % p["ups"] if int(p["ups"]) > 0 else ""], 18, GOLD, true))
	if int(r["coins"]) > 0:
		rows.add_child(label("球探幣 +%d" % r["coins"], 18, GOLD, true))
	if r["keep"] != "":
		var k: Dictionary = Clubhouse.Data.KEEPSAKES[r["keep"]]
		rows.add_child(label("★ 獲得紀念品「%s」" % k["name"], 21, GOLD, true))
		rows.add_child(label(k["story"], 16, DIM, true))
	if r["more"]:
		rows.add_child(label("這件事好像還沒結束……", 18, DIM, true))
	if rows.get_child_count() > 0:
		col.add_child(panel(rows, Color(g[1], 0.1), 16))
	var ok := button("繼續", _next, true, 24)
	ok.name = "Ok"
	col.add_child(ok)
	title.modulate.a = 0.0
	create_tween().tween_property(title, "modulate:a", 1.0, 0.25)
