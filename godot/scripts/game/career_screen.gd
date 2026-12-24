extends "res://scripts/game/overlay_screen.gd"
## 任務與成就的畫面：每日任務、球探（用球探幣找新球員）、成就。

signal scout_requested        # 去挑一張新的球員卡，挑完才扣球探幣

const Career := preload("res://scripts/modes/career.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const SCOUT_COST := 250

var career: Career
var roster: Roster
var _message := ""
var _scroll: ScrollContainer
var _scroll_y := 0


func setup(p_career: Career, p_roster: Roster) -> void:
	career = p_career
	roster = p_roster


func open() -> void:
	_message = ""
	_scroll_y = 0
	open_page()


func _refresh(message: String) -> void:
	_message = message
	if is_instance_valid(_scroll):
		_scroll_y = _scroll.scroll_vertical
	rebuild()


static func _bar(have: int, need: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = need
	b.value = mini(have, need)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", _thin(Color(1, 1, 1, 0.12)))
	b.add_theme_stylebox_override("fill", _thin(GOOD if have >= need else ACCENT))
	return b


static func _thin(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(5)
	return sb


func _row(title: String, sub: String, have: int, need: int, state: String, reward: int, claim: Callable) -> Control:
	var row := hbox(14)
	var v := vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(label(title, 19, DIM if state == "claimed" else Color.WHITE, true))
	if sub != "":
		v.add_child(label(sub, 15, DIM, true))
	v.add_child(_bar(have, need))
	row.add_child(v)
	var right: Control
	if state == "ready":
		right = button("領 %d 幣" % reward, claim, true, 18)
	else:
		right = label("✓ 已領取" if state == "claimed" else "%d / %d" % [mini(have, need), need], 18, GOOD if state == "claimed" else DIM, false, true)
	right.custom_minimum_size = Vector2(118, 0)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right)
	var p := panel(row, Color(ACCENT, 0.16) if state == "ready" else Color(1, 1, 1, 0.05), 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


func _build(page: VBoxContainer) -> void:
	var head := hbox(14)
	head.add_child(button("← 主選單", close))
	head.add_child(label("任務與成就", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("球探幣 %d" % career.coins(), 22 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label(_message if _message != "" else "完成任務拿球探幣，用來找新球員，或在「我的球隊」特訓球員。", 17, GOOD if _message != "" else DIM, true))
	_scroll = scroller()
	page.add_child(_scroll)
	var body: BoxContainer = vbox(14) if _portrait else hbox(24)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)
	var left := vbox(10)
	var right := vbox(10)
	for col: VBoxContainer in [left, right]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(col)
	left.add_child(label("今天的任務", 24, ACCENT))
	for m: Dictionary in career.daily():
		var state := "claimed" if m["claimed"] else ("ready" if m["have"] >= m["need"] else "")
		left.add_child(_row(m["text"], "", m["have"], m["need"], state, Career.DAILY_REWARD, func() -> void:
			_refresh("拿到 %d 球探幣！" % career.claim_daily(m["index"]))))
	left.add_child(label("三個都領完再多拿 %d 幣，每天換新任務。" % Career.DAILY_ALL, 15, DIM, true))
	left.add_child(label("球探", 24, ACCENT))
	var left_cards := roster.locked_ids().size()
	if left_cards == 0:
		left.add_child(label("所有球員卡都收藏到了！", 18, GOOD, true))
	else:
		var b := button("派球探出去：三張新卡挑一張（%d 幣）" % SCOUT_COST, func() -> void: scout_requested.emit(), career.coins() >= SCOUT_COST, 19)
		b.disabled = career.coins() < SCOUT_COST
		b.name = "Scout"
		left.add_child(b)
		left.add_child(label("還有 %d 張沒收藏到，不會重複。" % left_cards, 15, DIM, true))
	right.add_child(label("成就", 24, ACCENT))
	for a: Dictionary in Career.ACHIEVEMENTS:
		var s := career.achievement(a)
		var pips := "★".repeat(s["tier"]) + "☆".repeat(a["tiers"].size() - int(s["tier"]))
		right.add_child(_row("%s　%s" % [a["name"], pips], a["text"], s["have"], s["need"], "claimed" if s["max"] else ("ready" if s["done"] else ""), s["reward"], func() -> void:
			_refresh("%s：拿到 %d 球探幣！" % [a["name"], career.claim_achievement(a)])))
	var sc := _scroll
	var y := _scroll_y
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = y
