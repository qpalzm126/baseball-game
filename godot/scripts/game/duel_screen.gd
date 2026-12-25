extends "res://scripts/game/overlay_screen.gd"
## 牌桌的畫面：挑一位教練、出牌、看結果。規則在 modes/duel.gd，戰績和獎金在 modes/duel_log.gd。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Staff := preload("res://scripts/cards/staff.gd")
const Career := preload("res://scripts/modes/career.gd")
const Duel := preload("res://scripts/modes/duel.gd")
const DuelLog := preload("res://scripts/modes/duel_log.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Face := preload("res://scripts/game/staff_screen.gd").Face

signal card_revealed
signal round_done(winner: int, last: bool)     # 1 我贏這一題、-1 對手、0 平手

const GOLD := Color("fbbf24")
const MVP_TRUST := 1
const MVP_POINTS := 10
const RATIO := 1.3                             # 卡片的高是寬的幾倍

var roster: Roster
var career: Career
var rng := RandomNumberGenerator.new()
var duel: Duel                  # 正在玩的這一局，沒有就是挑對手的頁面
var _pick := -1                 # 選了第幾張手牌
var _cheer := false
var _clash := {}                # 剛比完的那一題，看完按「下一題」才清掉
var _fresh := false             # 這一題還沒播過翻牌動畫
var _deal := false              # 剛發牌
var _prize := {}                # 打完之後的獎勵，非空就顯示結果頁


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career
	rng.randomize()


func _ready() -> void:
	super()
	layer = 12


func open() -> void:
	_leave()
	open_page()


func _leave() -> void:
	duel = null
	_prize = {}
	_clash = {}


func _back() -> void:
	if duel == null:
		close()
	else:
		_leave()
		rebuild()


## 我能用的牌：收藏的都可以，能力是養成過的數字。
func _pool() -> Array:
	return CardRules.all_cards().filter(func(c: Dictionary) -> bool: return roster.usable(c["id"])).map(func(c: Dictionary) -> Dictionary: return Duel.hold(c, roster.trained(c, "bat" if CardRules.is_batter(c) else "pit")))


func start(id: String) -> void:
	_leave()
	duel = Duel.new(id, _pool(), rng)
	_deal = true
	_new_round()
	rebuild()
	_deal = false


func _new_round() -> void:
	_pick = -1
	_cheer = false
	_clash = {}


func _choose(i: int) -> void:
	if not _clash.is_empty():
		return
	if _pick == i:                  # 再點一次就出牌
		_play()
		return
	_pick = i
	rebuild()


func _play() -> void:
	if _pick < 0 or not _clash.is_empty():
		return
	_clash = duel.play(_pick, _cheer)
	_pick = -1
	_fresh = true
	rebuild()
	_fresh = false


func _next() -> void:
	_new_round()
	if duel.over():
		_finish()
	rebuild()


func _finish() -> void:
	_prize = roster.duels.settle(duel.rival, duel.result(), Career.today())
	if int(_prize["coins"]) > 0:
		career.earn(_prize["coins"])
	var star := duel.mvp()
	_prize["mvp"] = star
	if _prize["paid"] and not star.is_empty():
		_prize["gift"] = roster.clubhouse.gift(star["id"], MVP_TRUST, MVP_POINTS)
	roster.save()


func _build(page: VBoxContainer) -> void:
	if duel == null:
		_build_lobby(page)
	elif not _prize.is_empty():
		_build_result(page)
	else:
		_build_table(page)


func _face(id: String, side: float, dim := false) -> Control:
	var c := Staff.coach(id)
	var f := Face.new()
	f.text = c["face"]
	f.tint = c["color"]
	f.dim = dim
	f.custom_minimum_size = Vector2(side, side)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


# ---------------------------------------------------------------- 挑對手

func _build_lobby(page: VBoxContainer) -> void:
	var record := roster.duels
	var head := hbox(12)
	head.add_child(button("← 返回", close))
	head.add_child(label("牌桌", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	var left := record.paid_left(Career.today())
	head.add_child(label("今天還有 %d 勝有獎金" % left if left > 0 else "今天的獎金領完了", 18 if _portrait else 22, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label("五張牌、五道題目，每題各出一張，數字大的得分。每位教練都有自己的規矩，贏過他，聘請打七折。", 17, DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for id: String in Duel.ladder():
		grid.add_child(_rival(id))


func _rival(id: String) -> Control:
	var record := roster.duels
	var c := Staff.coach(id)
	var on := record.open(id)
	var row := hbox(12)
	row.add_child(_face(id, 60, not on))
	var text := vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(label(c["name"] + ("　★" if record.beaten(id) else ""), 20, c["color"] if on else DIM))
	text.add_child(label(Duel.TABLES[id]["rule"] if on else "再贏過一位新的對手，他就會坐下來", 16, Color.WHITE if on else DIM, true))
	if record.wins.has(id) or record.losses.has(id):
		text.add_child(label("%d 勝 %d 敗" % [int(record.wins.get(id, 0)), int(record.losses.get(id, 0))], 15, DIM))
	row.add_child(text)
	var b := button("挑戰", start.bind(id), on and not record.beaten(id), 18)
	b.name = "Duel_" + id
	b.disabled = not on
	b.custom_minimum_size = Vector2(84, 54)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(b)
	var p := panel(row, Color(c["color"], 0.13) if record.beaten(id) else Color(1, 1, 1, 0.05), 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


# ---------------------------------------------------------------- 牌桌

## 正在看的是第幾題：比完還沒按下一題時，還停在剛剛那一題。
func _at() -> int:
	return duel.round_no - (0 if _clash.is_empty() else 1)


func _build_table(page: VBoxContainer) -> void:
	page.add_child(_build_head())
	page.add_child(_build_topics())
	var middle := CenterContainer.new()
	middle.add_child(_build_clash())
	var felt := PanelContainer.new()            # 綠色絨布桌面
	felt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	felt.add_theme_stylebox_override("panel", Look.panel(Color(0.06, 0.27, 0.20, 0.92), 26, 8, Color(0.55, 0.36, 0.19)))
	felt.add_child(middle)
	page.add_child(felt)
	page.add_child(_build_hand())
	page.add_child(_build_actions())


func _build_head() -> Control:
	var c := Staff.coach(duel.rival)
	var head := hbox(12)
	head.add_child(button("← 離開", _back))
	head.add_child(_face(duel.rival, 50))
	var who := vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_child(label(c["name"], 18 if _portrait else 21, c["color"]))
	who.add_child(label(duel.table["rule"], 14 if _portrait else 16, DIM, true))
	head.add_child(who)
	for side in 2:
		var n := vbox(-4)
		n.custom_minimum_size.x = 48
		n.add_child(label(["你", "對手"][side], 14, DIM, false, true))
		n.add_child(label(str(duel.score[side]), 32, GOLD if duel.score[side] > duel.score[1 - side] else Color.WHITE, false, true))
		head.add_child(n)
	return head


## 五道題目排成一排：比完的顯示誰贏，現在這題亮起來。
func _build_topics() -> Control:
	var row := hbox(6)
	for i in Duel.ROUNDS:
		var box := vbox(-2)
		var now := i == _at()
		var name: String = Duel.topic_name(duel.topics[i])
		var ink := Color.WHITE if now else DIM
		for part: String in name.split("／") if _portrait else [name]:
			box.add_child(label(part, 16 if _portrait else 18, ink, false, true))
		var gap := "\n" if _portrait else "・"
		var note := "%d 分" % duel.points_of(i)
		var color := GOLD if duel.points_of(i) > 1 else DIM
		if duel.reverse(i):
			note += gap + "比小"
			color = Color("60a5fa")
		if duel.luck[i] != 0:
			note += gap + ("你" if duel.luck[i] > 0 else "他") + " +%d" % duel.table["luck"]
		var tint := Color(1, 1, 1, 0.05)
		if i < duel.played.size():
			var w: int = duel.played[i]["winner"]
			note = ["對手贏", "平手", "你贏了"][w + 1]
			color = [BAD, DIM, GOOD][w + 1]
			tint = Color(color, 0.14)
		box.add_child(label(note, 14, color, false, true))
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", Look.panel(Color(ACCENT, 0.22) if now else tint, 10, 4, ACCENT if now else Color.TRANSPARENT))
		p.add_child(box)
		row.add_child(p)
	return row


## 中間：左邊是我的牌，右邊是對手的牌。
func _build_clash() -> Control:
	var w := 150.0 if _portrait else 146.0
	var out := vbox(6)
	var row := hbox(18 if _portrait else 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	out.add_child(row)
	var me := {}
	var foe := duel.shown
	if not _clash.is_empty():
		me = _clash["me"]
		foe = _clash["foe"]
	elif _pick >= 0:
		me = duel.mine[_pick]
	var led := duel.i_lead(_at())           # 我先出：對手的牌要翻
	var mine := _slot(me, w, "點一張手牌")
	var middle := vbox(2)
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.custom_minimum_size.x = 120 if _portrait else 190
	var theirs := _slot(foe, w, "等你出牌" if led else "")
	row.add_child(mine[0])
	row.add_child(middle)
	row.add_child(theirs[0])
	if _clash.is_empty():
		middle.add_child(label("你先出" if led else "他先出了", 20 if _portrait else 24, Color.WHITE, false, true))
		middle.add_child(label("這題 %d 分" % duel.stake(), 17, GOLD, false, true))
		if duel.carry > 0:
			middle.add_child(label("上一題平手，分數留到這題", 14, DIM, true, true))
		if not me.is_empty():
			mine[1].text = str(duel.compare(me, me, _cheer)[0])
		if not foe.is_empty():
			theirs[1].text = str(duel.compare(me if not me.is_empty() else foe, foe, false)[1])
		if duel.played.is_empty() and _pick < 0:
			middle.add_child(label("「%s」" % duel.table["hi"], 15, DIM, true, true))
		return out
	var won: int = _clash["winner"]
	var verdict := label(["對手得 %d 分", "平手！%d 分留到下一題", "你得 %d 分！"][won + 1] % _clash["points"], 21 if _portrait else 27, [BAD, DIM, GOOD][won + 1], true, true)
	middle.add_child(verdict)
	if _clash["cheer"]:
		middle.add_child(label("加油 +%d" % Duel.CHEER, 15, GOLD, false, true))
	mine[1].text = str(_clash["my_value"])
	theirs[1].text = str(_clash["foe_value"])
	mine[1].add_theme_color_override("font_color", GOOD if won > 0 else Color.WHITE)
	theirs[1].add_theme_color_override("font_color", BAD if won < 0 else Color.WHITE)
	if _fresh:
		_animate(mine, theirs, verdict, led, won)
	return out


## 一個出牌位置：[整欄, 數字, 卡片]。
func _slot(h: Dictionary, w: float, hint: String) -> Array:
	var col := vbox(0)
	var number := label("", 34, Color.WHITE, false, true)
	number.custom_minimum_size.y = 42
	var card: Control
	if h.is_empty():
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", Look.panel(Color(1, 1, 1, 0.04), 12, 8, Color(1, 1, 1, 0.18)))
		var l := label(hint, 17, DIM, false, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
		box.custom_minimum_size = Vector2(w, w * RATIO)
		card = box
	else:
		var v := CardView.new(h["card"], Vector2(w, w * RATIO))
		v.show_growth(roster)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card = v
	col.add_child(card)
	col.add_child(number)
	return [col, number, card]


## 翻牌，然後亮出數字和輸贏。輸的那張暗下去，贏的那張跳一下。
func _animate(mine: Array, theirs: Array, verdict: Label, led: bool, won: int) -> void:
	var last := duel.over()
	var show := func() -> void:
		round_done.emit(won, last)
		for part: Array in [[mine, won], [theirs, -won]]:
			var card: Control = part[0][2]
			card.pivot_offset = card.size * 0.5
			var t := card.create_tween()
			if int(part[1]) > 0:
				t.tween_property(card, "scale", Vector2(1.12, 1.12), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				t.tween_property(card, "scale", Vector2.ONE, 0.2)
			elif int(part[1]) < 0:
				t.tween_property(card, "modulate", Color(0.45, 0.45, 0.5), 0.25)
		verdict.pivot_offset = verdict.size * 0.5
		var v := verdict.create_tween()
		v.tween_property(verdict, "modulate:a", 1.0, 0.1)
		v.parallel().tween_property(verdict, "scale", Vector2.ONE, 0.25).from(Vector2(1.6, 1.6)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	verdict.modulate.a = 0.0
	mine[1].modulate.a = 0.0
	theirs[1].modulate.a = 0.0 if led else 1.0
	var wait := 0.3
	if led:
		var v: CardView = theirs[2]
		v.revealed.connect(func() -> void: card_revealed.emit())
		v.flip(0.2)
		wait = 0.9 if CardRules.rarity_of(v.card) in ["SSR", "SR"] else 0.65
	else:
		card_revealed.emit()
	var t := create_tween().bind_node(verdict)       # 換頁就跟著停
	t.tween_property(mine[1], "modulate:a", 1.0, 0.15)
	t.tween_interval(wait)
	t.tween_property(theirs[1], "modulate:a", 1.0, 0.1)
	t.tween_callback(show)


func _build_hand() -> Control:
	var out := vbox(4)
	var tip := hbox(10)
	tip.add_child(label("你的手牌", 16, DIM))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	tip.add_child(gap)
	if not duel.peeked.is_empty() and duel.peeked in duel.theirs:
		tip.add_child(label("他手上最強的是 %s" % duel.peeked["card"]["name"], 16, GOLD))
	else:
		tip.add_child(label("對手剩 %d 張" % (duel.theirs.size() - (0 if duel.shown.is_empty() else 1)), 16, DIM))
	out.add_child(tip)
	var row := hbox(6 if _portrait else 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	out.add_child(row)
	var w := 96.0 if _portrait else 112.0
	for i in duel.mine.size():
		var h: Dictionary = duel.mine[i]
		var col := vbox(0)
		var v := CardView.new(h["card"], Vector2(w, w * RATIO))
		v.name = "Hand%d" % i
		v.show_growth(roster)
		v.selected = i == _pick
		v.pressed.connect(_choose.bind(i))
		v.disabled = not _clash.is_empty()
		col.add_child(v)
		# 這一題這張牌的數字；默契和籤的加分直接算進去，用顏色提醒
		var text := ""
		var color := Color.WHITE
		if not duel.over() and _clash.is_empty():
			var p := duel.parts(h, 1)
			text = "%s %d" % [Duel.stat_name(h, duel.topic()), duel.value(h, 1)]
			if int(p["bond"]) > 0:
				color = GOOD
		col.add_child(label(text, 16 if _portrait else 18, color, false, true))
		row.add_child(col)
		if _deal:
			v.flip(0.1 + 0.1 * i)
	if duel.mine.is_empty():
		var blank := Control.new()
		blank.custom_minimum_size.y = w * RATIO + 24
		row.add_child(blank)
	return out


func _build_actions() -> Control:
	var row := hbox(12)
	if not _clash.is_empty():
		var go := button("看結果" if duel.over() else "下一題", _next, true, 22)
		go.name = "Next"
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
		return row
	var cheer := button("加油 %s%d　剩 %d 次" % ["-" if duel.reverse() else "+", Duel.CHEER, duel.cheers], func() -> void:
		_cheer = not _cheer
		rebuild(), _cheer, 19)
	cheer.name = "Cheer"
	cheer.disabled = duel.cheers <= 0
	cheer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cheer)
	var go := button("出牌" if _pick >= 0 else "選一張牌", _play, _pick >= 0, 22)
	go.name = "Play"
	go.disabled = _pick < 0
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.size_flags_stretch_ratio = 1.4
	row.add_child(go)
	return row


# ---------------------------------------------------------------- 結果

func _build_result(page: VBoxContainer) -> void:
	var res := duel.result()
	var c := Staff.coach(duel.rival)
	var col := centered(page, 620)
	var color: Color = [BAD, DIM, GOLD][res + 1]
	var top := hbox(14)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(_face(duel.rival, 72))
	var words := vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(label(c["name"], 19, c["color"]))
	words.add_child(label("「%s」" % ("平手，再來一局？" if res == 0 else duel.table["lost" if res > 0 else "won"]), 19, Color.WHITE, true))
	top.add_child(words)
	col.add_child(label(["這局輸了", "平手", "你贏了！"][res + 1], 44, color, false, true))
	col.add_child(label("%d 比 %d" % [duel.score[0], duel.score[1]], 28, Color.WHITE, false, true))
	col.add_child(panel(top, Color(c["color"], 0.13), 14))
	var star: Dictionary = _prize["mvp"]
	if res > 0:
		var row := hbox(16)
		if not star.is_empty():
			var v := CardView.new(star, Vector2(110, 110 * RATIO))
			v.show_growth(roster)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(v)
		var gains := vbox(6)
		gains.alignment = BoxContainer.ALIGNMENT_CENTER
		gains.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not star.is_empty():
			gains.add_child(label("立功的牌：%s" % star["name"], 20, GOLD, true))
		if int(_prize["coins"]) > 0:
			gains.add_child(label("球探幣 +%d" % _prize["coins"], 19, GOLD, true))
		if _prize["first"]:
			gains.add_child(label("第一次贏過%s：聘請打七折" % c["name"], 18, GOOD, true))
		if _prize.has("gift"):
			gains.add_child(label("♥ 和%s的交情 +%d" % [star["name"], MVP_TRUST], 18, Color("fb7185"), true))
			for p: Dictionary in _prize["gift"]["points"]:
				if int(p["gained"]) > 0:
					gains.add_child(label("%s修煉點 +%d%s" % [p["name"], p["gained"], "，能力 +%d" % p["ups"] if int(p["ups"]) > 0 else ""], 18, GOLD, true))
		elif not _prize["paid"]:
			gains.add_child(label("今天的獎金領完了，明天再來。", 17, DIM, true))
		row.add_child(gains)
		col.add_child(panel(row, Color(GOLD, 0.08), 14))
	var again := button("再來一局", start.bind(duel.rival), true, 22)
	again.name = "Again"
	var other := button("換對手", _back, false, 22)
	other.name = "Other"
	var row := hbox(12)
	for b: Button in [other, again]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	col.add_child(row)
