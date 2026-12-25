extends "res://scripts/game/overlay_screen.gd"
## 結拜：挑兩位麻吉和一種約定，結成自己的羈絆。規則在 cards/growth.gd 的 swear()。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Growth := preload("res://scripts/cards/growth.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const TeamScreen := preload("res://scripts/game/team_screen.gd")

const GOLD := Color("fbbf24")

var roster: Roster
var rng := RandomNumberGenerator.new()
var _picked: Array = []         # 挑好的球員，最多兩位
var _style := "iron"
var _made := {}                 # 剛結成的羈絆，非空就顯示結果
var _parting := ""              # 正在確認要不要解散的那一組（其中一位的 id）


func setup(p_roster: Roster) -> void:
	roster = p_roster
	rng.randomize()


func _ready() -> void:
	super()
	layer = 12


func open() -> void:
	_picked = []
	_made = {}
	_parting = ""
	open_page()


func _back() -> void:
	if _made.is_empty():
		close()
	else:
		open()


func _build(page: VBoxContainer) -> void:
	if not _made.is_empty():
		_build_made(page)
		return
	var g := roster.growth
	var head := hbox(12)
	head.add_child(button("← 返回", close))
	head.add_child(label("結拜", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("%d / %d 組" % [g.pacts.size(), Growth.MAX_PACTS], 20 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label("交情到「%s」的球員可以兩兩結拜，變成你自己的羈絆。每個人只能有一位結拜的對象。" % Roster.Clubhouse.level_name(Roster.PACT_TRUST), 17, DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var col := vbox(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	for p: Dictionary in g.pacts:
		col.add_child(_pact_row(p))
	if g.pacts.size() < Growth.MAX_PACTS:
		_build_pick(page, col)


func _pact_row(p: Dictionary) -> Control:
	var bond := Growth.pact_bond(p)
	var row := hbox(12)
	var text := vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var games := int(roster.growth.bonds.get(bond["id"], 0))
	var lv := Growth.bond_level_of(games)
	text.add_child(label("%s　%s" % [bond["name"], "♥".repeat(lv)], 21, GOLD))
	text.add_child(label("%s和%s　%s" % [CardRules.card(p["a"])["name"], CardRules.card(p["b"])["name"], TeamScreen.bond_effect(bond, Growth.BOND_BONUS[lv - 1])], 16, Color.WHITE, true))
	text.add_child(label("一起出賽 %d 場" % games, 15, DIM))
	row.add_child(text)
	var sure: bool = _parting == p["a"]
	var out := button("真的要解散？" if sure else "解散", func() -> void:
		if sure:
			roster.growth.part(p["a"])
			roster.save()
			_parting = ""
		else:
			_parting = p["a"]
		rebuild(), false, 16)
	out.name = "Part_" + str(p["a"])
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_PASS
	if sure:
		out.add_theme_color_override("font_color", BAD)
	row.add_child(out)
	return panel(row, Color(GOLD, 0.12), 14)


func _build_pick(page: VBoxContainer, col: VBoxContainer) -> void:
	var ids := roster.pact_ready()
	if ids.size() < 2:
		col.add_child(label("再有 %d 位球員成為「%s」就能結拜。多到休息室約他們出去吧。" % [2 - ids.size(), Roster.Clubhouse.level_name(Roster.PACT_TRUST)], 20, Color.WHITE, true))
		return
	col.add_child(label("挑兩位　%d / 2" % _picked.size(), 22, ACCENT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	col.add_child(flow)
	for id: String in ids:
		var v := CardView.new(CardRules.card(id), CardView.BASE * 0.95)
		v.name = "Pick_" + id
		v.selected = id in _picked
		v.show_growth(roster)
		v.pressed.connect(func() -> void:
			if id in _picked:
				_picked.erase(id)
			else:
				if _picked.size() >= 2:
					_picked.pop_front()
				_picked.append(id)
			rebuild())
		flow.add_child(v)
	col.add_child(label("約定", 22, ACCENT))
	var styles: BoxContainer = vbox(8) if _portrait else hbox(12)
	col.add_child(styles)
	for s: String in Growth.Bonds.PACTS:
		var d: Dictionary = Growth.Bonds.PACTS[s]
		var on: bool = s == _style
		var made := tile(func() -> void:
			_style = s
			rebuild(), Color(GOLD, 0.2) if on else Color(1, 1, 1, 0.06), GOLD if on else Color.TRANSPARENT)
		(made[0] as Button).name = "Style_" + s
		made[1].add_child(label(d["name"], 20, GOLD if on else Color.WHITE))
		made[1].add_child(label(TeamScreen.bond_effect(d.merged({"members": _picked}), Growth.BOND_BONUS[0]), 15, DIM, true))
		styles.add_child(made[0])
	var ready := _picked.size() == 2
	var go := button("結拜！" if ready else "還要挑 %d 位" % (2 - _picked.size()), func() -> void:
		_made = roster.swear(_picked[0], _picked[1], _style, rng)
		_picked = []
		roster.save()
		rebuild(), ready, 24)
	go.name = "Swear"
	go.disabled = not ready
	page.add_child(go)


func _build_made(page: VBoxContainer) -> void:
	var col := centered(page, 700)
	col.add_child(label("不求同年同月同日生", 20, DIM, true, true))
	col.add_child(label("「%s」成立！" % _made["name"], 34 if _portrait else 44, GOLD, true, true))
	var cast := hbox(18)
	cast.alignment = BoxContainer.ALIGNMENT_CENTER
	for id: String in _made["members"]:
		var v := CardView.new(CardRules.card(id), CardView.BASE * 1.2)
		v.show_growth(roster)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cast.add_child(v)
	col.add_child(cast)
	col.add_child(label(_made["story"], 21, Color.WHITE, true, true))
	col.add_child(label("兩個人都在陣容裡時，%s" % TeamScreen.bond_effect(_made, Growth.BOND_BONUS[0]), 18, GOOD, true, true))
	var ok := button("繼續", open, true, 24)
	ok.name = "Ok"
	col.add_child(ok)
