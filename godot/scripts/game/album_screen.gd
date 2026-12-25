extends "res://scripts/game/overlay_screen.gd"
## 球員圖鑑的畫面：圖鑑等級、主題組合、每張卡的三個印章。規則在 cards/album.gd。

signal growth_requested(id: String)

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Album := preload("res://scripts/cards/album.gd")
const Career := preload("res://scripts/modes/career.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const CareerScreen := preload("res://scripts/game/career_screen.gd")

const GOLD := Color("fbbf24")

var roster: Roster
var career: Career
var _message := ""
var _filter := ""               # 正在看哪一組，空字串 = 全部


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career


func _ready() -> void:
	super()
	_cover = 0.985


func open() -> void:
	_message = ""
	_filter = ""
	open_page()


func _back() -> void:
	if _filter != "":
		_filter = ""
		rebuild()
	else:
		close()


func _claim(key: String) -> void:
	var n := Album.claim(roster, key)
	if n > 0:
		career.earn(n)
		roster.save()
		_message = "拿到 %d 球探幣！" % n
	rebuild()


func _build(page: VBoxContainer) -> void:
	var head := hbox(12)
	head.add_child(button("← 返回", _back))
	head.add_child(label("球員圖鑑", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("印章 %d / %d" % [Album.total(roster), CardRules.Data.CARDS.size() * Album.STAMPS.size()], 20 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label(_message if _message != "" else "每位球員三個印章：收藏到、一起出賽 %d 場、在休息室成為麻吉。" % Album.STAMP_GAMES, 17, GOOD if _message != "" else DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var body: BoxContainer = vbox(14) if _portrait else hbox(24)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var left := vbox(8)
	var right := vbox(10)
	for col: VBoxContainer in [left, right]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(col)
	left.add_child(_build_rank())
	if _filter == "" or not _portrait:
		left.add_child(label("主題組合", 22, ACCENT))
		for s: Dictionary in Album.SETS:
			left.add_child(_set_row(s))
	_build_cards(right)


func _build_rank() -> Control:
	var n := Album.total(roster)
	var rank := Album.rank(roster)
	var ready := Album.claimable(roster).filter(func(k: String) -> bool: return k.begins_with("rank"))
	var col := vbox(6)
	col.add_child(label("圖鑑 Lv %d　上場的修煉點 +%d%%" % [rank, roundi(Album.RANK_BONUS * rank * 100)], 22, GOLD, true))
	if rank < Album.RANKS.size():
		var need := int(Album.RANKS[rank][0])
		col.add_child(CareerScreen._bar(n, need))
		col.add_child(label("再 %d 個印章升級，獎金 %d 幣" % [need - n, Album.RANKS[rank][1]], 16, DIM, true))
	else:
		col.add_child(label("所有印章都蓋滿了，你是真正的總教練！", 17, GOOD, true))
	for k: String in ready:
		var b := button("領 Lv %s 獎金 %d 幣" % [k.trim_prefix("rank"), Album.reward(k)], _claim.bind(k), true, 18)
		b.name = "Claim_" + k
		col.add_child(b)
	return panel(col, Color(GOLD, 0.1), 14)


func _set_row(s: Dictionary) -> Control:
	var key := "set_" + str(s["id"])
	var ids := Album.set_cards(s)
	var have := ids.filter(func(id: String) -> bool: return roster.owned.has(id)).size()
	var row := hbox(8)
	var see := button("%s　%d / %d" % [s["name"], have, ids.size()], func() -> void:
		_filter = "" if _filter == s["id"] else str(s["id"])
		rebuild(), _filter == s["id"], 18)
	see.name = "Set_" + str(s["id"])
	see.alignment = HORIZONTAL_ALIGNMENT_LEFT
	see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	see.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(see)
	var side: Control
	if key in Album.claimable(roster):
		side = button("領 %d 幣" % s["coins"], _claim.bind(key), true, 18)
		side.name = "Claim_" + key
	else:
		side = label("✓ 已領取" if key in roster.album_claimed else "%d 幣" % s["coins"], 17, GOOD if key in roster.album_claimed else DIM, false, true)
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.custom_minimum_size.x = 112
	row.add_child(side)
	return row


func _build_cards(col: VBoxContainer) -> void:
	var ids: Array = CardRules.Data.CARDS.map(func(c: Dictionary) -> String: return c["id"])
	var title := "全部球員"
	for s: Dictionary in Album.SETS:
		if s["id"] == _filter:
			ids = Album.set_cards(s)
			title = s["name"]
	col.add_child(label(title, 22, ACCENT))
	# 橫式佔右半邊，寬度跟著畫面走（橫拿手機的版面比較窄）
	var width := 500.0 if _portrait else _root.size.x * 0.5 - 60.0
	var columns := 4 if _portrait or width < 600.0 else 5
	var w := (width - 10.0 * (columns - 1)) / columns
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for id: String in ids:
		var cell := vbox(2)
		var v := CardView.new(CardRules.card(id), Vector2(w, w * CardView.BASE.y / CardView.BASE.x))
		v.name = "Card_" + id
		v.locked = not roster.owned.has(id)
		v.show_growth(roster)
		if v.locked:
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			v.pressed.connect(func() -> void: growth_requested.emit(id))
		cell.add_child(v)
		var got := Album.stamps(roster, id)
		var row := hbox(5)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in 3:
			row.add_child(label(Album.STAMPS[i], 14, GOLD if got[i] else Color(1, 1, 1, 0.22)))
		cell.add_child(row)
		grid.add_child(cell)
