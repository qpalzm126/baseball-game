extends CanvasLayer
## 組隊畫面：左邊是陣容（守備位置、打序、球隊加成），右邊是球員卡清單和詳細資料；直式時一次顯示一邊。
## 也負責比賽後「挑一張卡」的獎勵畫面。資料都在 Roster，這裡只負責顯示和操作，每次改動就存檔並重畫。

signal opened
signal closed
signal growth_requested(id: String)     # 打開這位球員的養成頁
signal model_requested(id: String, ids: Array)   # 看 3D 模型；ids 是可以接著換的球員
signal album_requested                  # 打開球員圖鑑
signal pact_requested                   # 打開結拜
signal card_revealed(rarity: String)    # 獎勵卡翻開了一張，main.gd 配音效
signal clubhouse_requested              # 打開休息室
signal import_requested(id: String)     # 匯入人物；id 是要修改的那位，空字串是清單

const Roster := preload("res://scripts/cards/roster.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Radar := preload("res://scripts/game/radar.gd")
const UiFont := preload("res://scripts/game/ui_font.gd")
const Look := preload("res://scripts/game/ui_look.gd")
const SpecialPitch := preload("res://scripts/modes/special_pitch.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

const Career := preload("res://scripts/modes/career.gd")

const SMALL_HEIGHT := 608.0
const ACCENT := Color("f59e0b")
const DIM := Color(0.72, 0.78, 0.87)
const BAD := Color("f87171")
const GOOD := Color("4ade80")
const TABS := {"field": "守備陣容", "order": "打序", "boost": "加成"}
## 各守備位置在球場圖上的位置（卡片中心，佔寬高的比例）。
const SPOTS := {"LF": Vector2(0.14, 0.17), "CF": Vector2(0.5, 0.15), "RF": Vector2(0.86, 0.17), "SS": Vector2(0.33, 0.44), "2B": Vector2(0.67, 0.44),
	"3B": Vector2(0.11, 0.56), "1B": Vector2(0.89, 0.56), "C": Vector2(0.5, 0.82), "DH": Vector2(0.86, 0.87)}

var roster: Roster
var career: Career             # 特訓要花球探幣
var _portrait := false
var _small := false                # 橫拿手機：整頁放大，跟直式一樣一次顯示一邊
var _single := false               # 一次只顯示陣容或卡片清單其中一邊
var _root: Control
var _tab := "field"
var _picking := false              # 直式：正在看卡片清單
var _slot := ""                    # 選中的位置
var _card := ""                    # 選中的卡片 id
var _all_boosts := false           # 加成分頁：連還差很遠的也列出來
var _flipped := false              # 二刀流：看另一面的能力
var _league := ""                  # 清單篩選，"" = 全部
var _message := ""
var _reward: Array = []
var _reward_title := ""
var _revealing := false            # 獎勵剛打開：卡片從背面一張一張翻開
var _scroll: ScrollContainer
var _scroll_y := 0


## 球場示意圖。
class FieldMap:
	extends Control

	func _fan(home: Vector2, r: float, n := 40) -> PackedVector2Array:
		var pts := PackedVector2Array([home])
		for i in n + 1:
			pts.append(home + Vector2.from_angle(-PI * 0.75 + PI * 0.5 * i / float(n)) * r)
		return pts

	func _draw() -> void:
		var home := Vector2(size.x * 0.5, size.y * 0.9)
		var r := minf(size.y * 0.86, size.x * 0.72)
		var dirt := Color(0.56, 0.38, 0.24)
		draw_colored_polygon(_fan(home, r * 1.03), Color(0.09, 0.15, 0.24))      # 全壘打牆
		draw_colored_polygon(_fan(home, r), dirt.darkened(0.25))                 # 警戒區
		for i in 9:                          # 割草的深淺條紋，外圈亮、內圈暗
			var t := 1.0 - i / 9.0
			var c := Color(0.15, 0.42, 0.24) if i % 2 == 0 else Color(0.12, 0.36, 0.20)
			draw_colored_polygon(_fan(home, r * 0.95 * t), c.darkened(0.18 * (1.0 - t)))
		var b := r * 0.38
		var infield := PackedVector2Array([home])
		for i in 25:                         # 內野紅土的弧線
			var a := -PI * 0.75 + PI * 0.5 * i / 24.0
			infield.append(home + Vector2.from_angle(a) * b * (1.08 + 0.52 * sin(PI * i / 24.0)))
		draw_colored_polygon(infield, dirt)
		var bases := [home, home + Vector2(b, -b) * 0.72, home + Vector2(0, -b * 1.44), home + Vector2(-b, -b) * 0.72]
		var mid := home + Vector2(0, -b * 0.72)
		var grass := PackedVector2Array(bases.map(func(p: Vector2) -> Vector2: return mid + (p - mid) * 0.80))
		draw_colored_polygon(grass, Color(0.15, 0.42, 0.24))
		draw_circle(mid, b * 0.13, dirt, true, -1.0, true)
		draw_rect(Rect2(mid - Vector2(b * 0.05, 1.5), Vector2(b * 0.10, 3)), Color.WHITE)
		draw_circle(home, b * 0.20, dirt, true, -1.0, true)
		for side: float in [-1.0, 1.0]:      # 邊線和標竿
			var pole := home + Vector2(side, -1).normalized() * r
			draw_line(home, pole, Color(1, 1, 1, 0.85), 2.0, true)
			draw_line(pole, pole - Vector2(0, r * 0.07), Color("facc15"), 3.0, true)
		draw_arc(home, r * 1.0, -PI * 0.75, -PI * 0.25, 48, Color("facc15", 0.75), 2.0, true)
		for i in range(1, 4):
			var q: Vector2 = bases[i]
			var s := b * 0.05
			draw_colored_polygon(PackedVector2Array([q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0)]), Color.WHITE)


## cost 量表：超過上限變紅。
class CostBar:
	extends Control
	var cost := 0
	var cap := 75

	func _draw() -> void:
		var font := get_theme_default_font()
		var over := cost > cap
		var c := BAD if over else ACCENT
		var h := 14.0
		var y := size.y - h - 2.0
		Look.panel(Color(0.02, 0.04, 0.08, 0.6), h * 0.5, 0).draw(get_canvas_item(), Rect2(0, y, size.x, h))
		Look.button(c, "hover", h * 0.5, 0).draw(get_canvas_item(), Rect2(1, y + 1, maxf(h, (size.x - 2) * minf(1.0, float(cost) / cap)), h - 1))
		draw_string(font, Vector2(0, y - 8), "COST %d / %d" % [cost, cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, c.lightened(0.25))
		var note := "超過 %d" % (cost - cap) if over else "剩 %d" % (cap - cost)
		draw_string(font, Vector2(0, y - 8), note, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 19, BAD if over else DIM)


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career


func _ready() -> void:
	layer = 11
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Look.theme(UiFont.make(700))
	add_child(_root)
	get_viewport().size_changed.connect(_on_resized)


## 橫拿手機時畫面高度只有幾公分，把整層放大到 SMALL_HEIGHT 高的版面，字才看得清楚。
func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	_small = not _portrait and view.y > SMALL_HEIGHT and (DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args())
	_single = _portrait or _small
	var k := view.y / SMALL_HEIGHT if _small else 1.0
	scale = Vector2.ONE * k
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.position = Vector2.ZERO
	_root.size = view / k


func _on_resized() -> void:
	if visible:
		_rebuild()


func apply_layout(portrait: bool) -> void:
	if portrait == _portrait:
		return
	_portrait = portrait
	if visible:
		_rebuild()


func open(message := "") -> void:
	_message = message
	_reward = []
	_picking = false
	_slot = ""
	_card = ""
	_scroll_y = 0
	visible = true
	opened.emit()
	_rebuild()
	Look.enter(_root.get_child(1))


## 直接看某張卡的詳細資料。
func show_card(id: String) -> void:
	_card = id
	_picking = true
	_rebuild()


## 養成頁改了資料之後重畫。
func refresh() -> void:
	if visible:
		_rebuild()


func show_tab(tab: String) -> void:
	_tab = tab
	_rebuild()


func close() -> void:
	visible = false
	for c in _root.get_children():
		c.queue_free()
	closed.emit()


func show_reward(ids: Array, title: String) -> void:
	_reward = ids
	_reward_title = title
	_card = ""
	_revealing = true
	visible = true
	opened.emit()
	_rebuild()
	_revealing = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _reward.is_empty():
			_back()


## 直式從卡片清單回陣容，其他情況離開組隊畫面。
func _back() -> void:
	if _single and _picking:
		_picking = false
		_rebuild()
	else:
		close()


# ---------------------------------------------------------------- 小元件

func _label(text: String, font_size := 20, color := Color.WHITE, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _button(text: String, cb: Callable, on := false, font_size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", font_size)
	if on:
		Look.dress(b, ACCENT, Look.INK)
	b.pressed.connect(cb)
	return b


func _hbox(separation := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


func _vbox(separation := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


func _scroller(id: String) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.name = id
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	return s


# ---------------------------------------------------------------- 畫面

func _changed() -> void:
	_message = ""
	roster.save()
	_rebuild()


func _rebuild() -> void:
	_fit()
	if is_instance_valid(_scroll):
		_scroll_y = _scroll.scroll_vertical
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	_root.add_child(Look.backdrop())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14 if _single else 24)
	_root.add_child(margin)
	if not _reward.is_empty():
		margin.add_child(_build_reward())
		if _revealing:
			for i in _reward.size():
				var v := _root.find_child("Reward_" + str(_reward[i]), true, false) as CardView
				v.revealed.connect(func() -> void: card_revealed.emit(CardRules.rarity_of(v.card)))
				v.flip(0.35 + 0.28 * i)
		return
	var page := _vbox(12)
	margin.add_child(page)
	_build_header(page)
	if _single:
		page.add_child(_build_pool() if _picking else _build_team())
	else:
		var body := _hbox(24)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page.add_child(body)
		var team := _build_team()
		team.size_flags_stretch_ratio = 1.1
		body.add_child(team)
		body.add_child(_build_pool())
	if is_instance_valid(_scroll):
		var sc := _scroll
		var y := _scroll_y
		await get_tree().process_frame     # 內容排好之後才能捲到原本的位置
		if is_instance_valid(sc):
			sc.scroll_vertical = y


func _build_header(page: VBoxContainer) -> void:
	var bar := CostBar.new()
	bar.cost = roster.cost()
	bar.cap = CardRules.COST_CAP
	bar.custom_minimum_size = Vector2(0, 50)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button("← 回陣容" if _single and _picking else "✓ 完成", _back, not (_single and _picking))
	var auto := _button("自動編隊", func() -> void:
		roster.auto_build()
		_card = ""
		_changed())
	var free := _button("自由模式：開" if roster.all_open else "收藏 %d / %d" % [roster.collected(), CardRules.Data.CARDS.size()], func() -> void:
		roster.all_open = not roster.all_open
		_changed()
		_message = "自由模式：所有球員卡都能用" if roster.all_open else "收藏模式：只能用收藏到的球員卡，每場比賽後可以挑一張新卡"
		_rebuild())
	var waiting := roster.clubhouse.invites + int(not roster.clubhouse.story.is_empty())
	var club := _button("休息室" + (" ●%d" % waiting if waiting > 0 else ""), func() -> void: clubhouse_requested.emit())
	club.name = "Clubhouse"
	club.visible = roster.unlocked("clubhouse")
	if _portrait:
		var row := _hbox(8)
		for b: Button in [back, auto, club, free]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 17)
			row.add_child(b)
		page.add_child(row)
		page.add_child(bar)
	else:
		var row := _hbox(16)
		row.add_child(back)
		if not _small:
			row.add_child(_label("我的球隊", 34))
		row.add_child(bar)
		row.add_child(club)
		row.add_child(auto)
		row.add_child(free)
		page.add_child(row)
	var problem := roster.problem()
	var note := _message if _message != "" else ("⚠ " + problem if problem != "" else "可以出賽。點一個位置換人，或點右邊的球員卡看能力" if not _single else "點一個位置換人")
	if problem != "" and _message == "":
		page.add_child(_label(note, 18, BAD, true))
	elif not _small or _message != "":        # 橫拿手機高度不夠，沒有要緊的事就不佔一行
		page.add_child(_label(note, 18, ACCENT if _message != "" else DIM, true))
	var tips := roster.tips(career.coins())
	if problem == "" and not tips.is_empty() and not (_single and _picking):
		var tip: Dictionary = tips[0]
		var go := _button("下一步：%s　▶" % tip["text"], _follow.bind(tip), false, 17)
		go.name = "Tip"
		go.add_theme_color_override("font_color", ACCENT.lightened(0.25))
		page.add_child(go)


## 打開提示說的那一頁。
func _follow(tip: Dictionary) -> void:
	match tip["kind"]:
		"story", "invite":
			clubhouse_requested.emit()
		"album":
			album_requested.emit()
		"pact":
			pact_requested.emit()
		_:
			growth_requested.emit(tip["id"])


func _build_team() -> Control:
	var col := _vbox(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tabs := _hbox(8)
	for t: String in TABS:
		var text: String = TABS[t]
		if t == "boost":
			text += " %d" % _boosts().filter(func(b: Dictionary) -> bool: return b["on"]).size()
		var b := _button(text, func() -> void:
			_tab = t
			_rebuild(), t == _tab, 18 if _portrait else 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	col.add_child(tabs)
	match _tab:
		"field":
			_build_field(col)
		"order":
			_build_order(col)
		"boost":
			_build_boosts(col)
	return col


func _slot_view(slot: String, card_size: Vector2) -> CardView:
	var v := CardView.new(CardRules.card(roster.slots[slot]), card_size)
	v.slot = slot
	v.show_growth(roster)
	v.name = "Slot" + slot
	v.selected = _slot == slot
	v.locked = roster.slots[slot] != "" and not roster.usable(roster.slots[slot])
	v.pressed.connect(func() -> void:
		_slot = slot
		_card = roster.slots[slot]
		_picking = true
		_scroll_y = 0
		_scroll = null
		_rebuild())
	return v


func _build_field(col: VBoxContainer) -> void:
	var map := FieldMap.new()
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side := _hbox(16)                 # 橫拿手機：投手排在球場右邊
	if _small:
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_child(map)
		col.add_child(side)
	else:
		col.add_child(map)
	var views := {}
	for s: String in SPOTS:
		views[s] = _slot_view(s, CardView.BASE)
		map.add_child(views[s])
	# 卡片大小跟著球場圖的高度走，三排（外野、內野、捕手）剛好放得下
	var arrange := func() -> void:
		var h := minf(map.size.y * 0.29, map.size.x * 0.2 * CardView.BASE.y / CardView.BASE.x)
		var sz := Vector2(h * CardView.BASE.x / CardView.BASE.y, h)
		for s: String in views:
			var v: CardView = views[s]
			v.custom_minimum_size = sz
			v.size = sz
			v.position = (map.size * SPOTS[s] - sz * 0.5).clamp(Vector2.ZERO, (map.size - sz).max(Vector2.ZERO))
	map.resized.connect(arrange)
	arrange.call()
	if _small:
		var arms := GridContainer.new()
		arms.columns = 2
		arms.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arms.add_theme_constant_override("h_separation", 10)
		arms.add_theme_constant_override("v_separation", 10)
		for s: String in CardRules.PIT_SLOTS:
			arms.add_child(_slot_view(s, Vector2(118, 153)))
		side.add_child(arms)
		return
	var row := _hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var pit_size := Vector2(100, 130) if _portrait else Vector2(112, 146)
	for s: String in CardRules.PIT_SLOTS:
		row.add_child(_slot_view(s, pit_size))
	col.add_child(row)


func _build_order(col: VBoxContainer) -> void:
	var head := _hbox()
	head.add_child(_label("腳快、會上壘的放前面，重砲放三四棒。", 17, DIM, true))
	head.add_child(_button("自動排", func() -> void:
		roster.auto_order()
		_changed(), false, 17))
	col.add_child(head)
	var scroll := _scroller("Order")
	col.add_child(scroll)
	var list := _vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var hitters := {}
	for i in 9:
		if roster.slots[roster.order[i]] != "":
			hitters[i] = true
	var bonus: Array = CardRules.combo_bonus(roster.slots)["bat"]
	for i in 9:
		var slot: String = roster.order[i]
		var c := CardRules.card(roster.slots[slot])
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", Look.panel(Color(1, 1, 1, 0.06), 8, 12))
		var row := _hbox(10)
		panel.add_child(row)
		var no := _label(str(i + 1), 26, ACCENT)
		no.custom_minimum_size = Vector2(24, 0)
		row.add_child(no)
		var info := _vbox(0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(_label("%s　%s" % [c["name"] if hitters.has(i) else "（空）", CardRules.SLOT_NAMES[slot]], 19))
		if hitters.has(i):
			var st := CardRules.stats_with(roster.trained(c, "bat"), bonus, slot, c)
			info.add_child(_label("%s　力量 %s　接觸 %s　腳程 %s" % [_side_text(c), CardRules.grade(st[0]), CardRules.grade(st[1]), CardRules.grade(st[2])], 15, DIM))
		for dir: int in [-1, 1]:
			var b := _button("▲" if dir < 0 else "▼", func() -> void:
				roster.move_in_order(i, dir)
				_changed())
			b.custom_minimum_size = Vector2(48, 48)
			b.disabled = i + dir < 0 or i + dir > 8
			row.add_child(b)
		list.add_child(panel)


## 球隊加成和羈絆放在一起：對玩家來說都是「誰跟誰排在一起會變強」。bond 是空的就是球隊加成。
## short 是還差幾位；「全隊都是便宜球員」這種沒有人數的條件算差很遠。
func _boosts() -> Array:
	var out: Array = CardRules.combos(roster.slots).map(func(c: Dictionary) -> Dictionary: return {"on": c["on"], "short": int(c["need"]) - int(c["have"]) if int(c["need"]) > 1 else 9, "combo": c, "bond": {}})
	if roster.unlocked("bond"):
		for b: Dictionary in roster.growth.bond_list(roster.slots):
			out.append({"on": b["on"], "short": int(b["need"]) - b["have"].size(), "combo": {}, "bond": b})
	return out


## 只先列生效中和差一位的，其他的按一下才展開。
func _build_boosts(col: VBoxContainer) -> void:
	var top := _hbox()
	top.add_child(_label("對的人排在一起就會變強，可以同時生效好幾個。", 17, DIM, true))
	if roster.unlocked("bond"):
		var pact := _button("結拜 %d / %d" % [roster.growth.pacts.size(), Roster.Growth.MAX_PACTS], func() -> void: pact_requested.emit(), roster.can_swear(), 18)
		pact.name = "Pact"
		top.add_child(pact)
	col.add_child(top)
	var scroll := _scroller("Boosts")
	col.add_child(scroll)
	var list := _vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var all := _boosts()
	var far := all.filter(func(b: Dictionary) -> bool: return not b["on"] and b["short"] > 1)
	far.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["short"] < b["short"])
	for part: Array in [["生效中", all.filter(func(b: Dictionary) -> bool: return b["on"])],
			["差一位就湊齊", all.filter(func(b: Dictionary) -> bool: return not b["on"] and b["short"] <= 1)],
			["還差比較多", far if _all_boosts else []]]:
		if part[1].is_empty():
			continue
		list.add_child(_label("%s　%d" % [part[0], part[1].size()], 19, ACCENT))
		for b: Dictionary in part[1]:
			list.add_child(_bond_panel(b["bond"]) if b["combo"].is_empty() else _combo_panel(b["combo"]))
	if not far.is_empty():
		var more := _button("收起來" if _all_boosts else "看其他 %d 組" % far.size(), func() -> void:
			_all_boosts = not _all_boosts
			_rebuild(), false, 18)
		more.name = "MoreBoosts"
		more.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(more)


func _combo_panel(c: Dictionary) -> Control:
	var on: bool = c["on"]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.panel(Color(GOOD, 0.2) if on else Color(1, 1, 1, 0.05), 8, 14))
	var row := _hbox(12)
	panel.add_child(row)
	var info := _vbox(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_label(("★ " if on else "") + c["name"], 20, GOOD if on else Color.WHITE))
	info.add_child(_label(c["desc"], 15, DIM, true))
	row.add_child(info)
	row.add_child(_label("%d / %d" % [c["have"], c["need"]], 20, GOOD if on else DIM))
	return panel


## 羈絆：點成員的名字可以直接找到那張卡。
func _bond_panel(b: Dictionary) -> Control:
	var on: bool = b["on"]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.panel(Color(GOOD, 0.2) if on else Color(1, 1, 1, 0.05), 8, 14))
	var info := _vbox(3)
	panel.add_child(info)
	var head := _hbox()
	var name := _label("%s　%s" % [b["bond"]["name"], "♥".repeat(b["level"]) if on or b["games"] > 0 else ""], 20, GOOD if on else Color.WHITE)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	head.add_child(_label("%d / %d" % [b["have"].size(), b["need"]], 20, GOOD if on else DIM))
	info.add_child(head)
	var more := "　再一起出賽 %d 場升級" % (int(b["next"]) - int(b["games"])) if b["next"] > 0 else "　羈絆滿級"
	info.add_child(_label("他們" + bond_effect(b["bond"], b["bonus"]) + (more if on else ""), 15, DIM, true))
	var who := HFlowContainer.new()
	who.add_theme_constant_override("h_separation", 6)
	who.add_theme_constant_override("v_separation", 6)
	for id: String in b["bond"]["members"]:
		var here: bool = id in b["have"]
		var chip := _button(("✓ " if here else "") + CardRules.card(id)["name"], func() -> void:
			_slot = ""
			_picking = true
			_card = id
			_flipped = false
			_rebuild(), false, 16)
		chip.custom_minimum_size = Vector2(0, 38)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.add_theme_color_override("font_color", GOOD if here else (Color.WHITE if roster.usable(id) else Color(1, 1, 1, 0.4)))
		who.add_child(chip)
	info.add_child(who)
	return panel


## 羈絆的效果說明，例如「力量、接觸 +3」。成員都是野手就不寫投球的能力，反過來也是。
static func bond_effect(bond: Dictionary, bonus: int) -> String:
	var names := []
	for k: Array in [["bat", CardRules.Data.BAT_STATS], ["pit", CardRules.Data.PIT_STATS]]:
		var who: Array = bond.get("members", [])
		if not who.is_empty() and not who.any(func(id: String) -> bool: return CardRules.card(id).has(k[0])):
			continue
		for i in 5:
			if bond[k[0]][i]:
				names.append(k[1][i])
	return "%s +%d" % ["、".join(names), bonus]


# ---------------------------------------------------------------- 卡片清單與詳細資料

func _build_pool() -> Control:
	var col := _vbox(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var detail := _build_detail()
	var outer: Control = col
	if _small:                            # 橫拿手機：左邊看能力，右邊挑卡
		outer = _hbox(14)
		outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		detail.custom_minimum_size = Vector2(470, 0)
		outer.add_child(detail)
		outer.add_child(col)
	else:
		col.add_child(detail)
	var filters := _hbox(6)
	filters.add_child(_button("全部", func() -> void:
		_league = ""
		_rebuild(), _league == "", 17))
	for l: String in CardRules.Data.LEAGUES:
		filters.add_child(_button(CardRules.Data.LEAGUES[l]["name"], func() -> void:
			_league = l
			_rebuild(), _league == l, 17))
	if _slot == "" and roster.unlocked("album"):
		var ready := Roster.Album.claimable(roster).size()
		var album := _button("圖鑑" + (" ●%d" % ready if ready > 0 else ""), func() -> void: album_requested.emit(), false, 17)
		album.name = "Album"
		filters.add_child(album)
	elif _slot != "":
		filters.add_child(_button("只看%s（取消）" % CardRules.SLOT_NAMES[_slot], func() -> void:
			_slot = ""
			_rebuild(), true, 17))
	if _slot == "":
		var add := _button("＋捏角色", func() -> void: import_requested.emit(""), false, 17)
		add.name = "Import"
		filters.add_child(add)
	col.add_child(filters)
	_scroll = _scroller("Pool")
	col.add_child(_scroll)
	var width := 510.0 if _portrait else (_root.size.x - 540.0 if _small else 700.0)
	var columns := 4 if _portrait else (maxi(4, int(width / 125.0)) if _small else 5)
	var w := (width - 10.0 * (columns - 1)) / columns
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(grid)
	for c: Dictionary in _pool():
		var v := CardView.new(c, Vector2(w, w * CardView.BASE.y / CardView.BASE.x))
		v.name = "Card_" + str(c["id"])
		v.selected = c["id"] == _card
		v.locked = not roster.usable(c["id"])
		v.show_growth(roster)
		v.in_team = not roster.slots_of(c["id"]).is_empty()
		v.pressed.connect(func() -> void:
			_card = c["id"]
			_flipped = false
			_rebuild())
		grid.add_child(v)
	return outer


## 清單的內容：選了位置就只列能放的，本職排前面；其餘依 cost 由高到低，還沒收藏到的在最後。
func _pool() -> Array:
	var out: Array = CardRules.all_cards().filter(func(c: Dictionary) -> bool:
		return (_league == "" or c["league"] == _league) and (_slot == "" or CardRules.fits(c, _slot)))
	var rank := func(c: Dictionary) -> float:
		var v := float(CardRules.cost_of(c))
		if _slot in CardRules.FIELD_SLOTS and not _slot in c["pos"]:
			v -= 100.0
		if not roster.usable(c["id"]):
			v -= 1000.0
		return v
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) > rank.call(b))
	return out


## 現在清單裡的球員 id。詳細資料那位可能被篩掉了，補在最前面。
func _pool_with(id: String) -> Array:
	var ids := _pool().map(func(c: Dictionary) -> String: return c["id"])
	return ids if id in ids else [id] + ids


static func _side_text(c: Dictionary) -> String:
	return ["左打", "左右開弓", "右打"][int(c["side"]) + 1]


## 看卡片的投手那一面還是打者那一面。二刀流依選中的位置決定，按雷達圖上的按鈕可以翻面。
func _pitcher_side(c: Dictionary) -> bool:
	if not CardRules.is_batter(c):
		return true
	return CardRules.is_pitcher(c) and (_slot in CardRules.PIT_SLOTS) != _flipped


## 能力雷達圖。other：疊上去比較的卡。
func _radar(c: Dictionary, radar_size: Vector2, other := {}) -> Control:
	var radar := Radar.new()
	radar.custom_minimum_size = radar_size
	radar.color = CardRules.RARITY_COLORS[CardRules.rarity_of(c)].lightened(0.2)
	var pit := _pitcher_side(c)
	var key := "pit" if pit else "bat"
	radar.show_stats(CardRules.Data.PIT_STATS if pit else CardRules.Data.BAT_STATS, roster.trained(c, key), roster.trained(other, key) if other.has(key) and other["id"] != c["id"] else [])
	if CardRules.is_batter(c) and CardRules.is_pitcher(c):
		var flip := _button("看打擊" if pit else "看投球", func() -> void:
			_flipped = not _flipped
			_rebuild(), false, 15)
		flip.name = "Flip"
		flip.custom_minimum_size = Vector2(0, 34)
		radar.add_child(flip)
	return radar


func _build_detail() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.panel(Color(1, 1, 1, 0.06), 12, 12))
	panel.custom_minimum_size = Vector2(0, 380 if _portrait else 356)
	var c := CardRules.card(_card)
	if c.is_empty():
		var hint := _label("點一張球員卡看能力" if _slot == "" else "挑一位%s" % CardRules.SLOT_NAMES[_slot], 22, DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(hint)
		return panel
	var col := _vbox(8)
	panel.add_child(col)
	var row := _hbox(10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	if not _single:
		var big := CardView.new(c, Vector2(126, 126 * CardView.BASE.y / CardView.BASE.x))
		big.show_growth(roster)
		big.mouse_filter = Control.MOUSE_FILTER_IGNORE
		big.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(big)
	var info := _info(c)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	row.add_child(_radar(c, Vector2(230, 200) if _single else Vector2(280, 220), CardRules.card(roster.slots.get(_slot, ""))))
	col.add_child(_actions(c))
	var more := _hbox(8)
	var model := _button("3D 模型", func() -> void: model_requested.emit(_card, _pool_with(_card)), false, 17)
	model.name = "Model"
	more.add_child(model)
	if roster.usable(_card) and roster.unlocked("growth"):
		var grow := _growth_button(c)
		grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.add_child(grow)
	else:
		model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(more)
	return panel


## 打開養成頁：特訓、修煉、調子、覺醒都在那裡。
func _growth_button(c: Dictionary) -> Button:
	var id: String = c["id"]
	var ready := roster.growth.can_awake(id)
	var b := _button("可以覺醒了！　進入養成" if ready else "養成　特訓 Lv %d　%s" % [roster.level(id), Roster.Growth.MOODS[roster.growth.mood(id) + 2]],
		func() -> void: growth_requested.emit(id), ready, 17)
	b.name = "Growth"
	return b


func _info(c: Dictionary) -> VBoxContainer:
	var info := _vbox(2)
	var rarity := CardRules.rarity_of(c)
	info.add_child(_label(c["name"], 26))
	info.add_child(_label("%s　cost %d　%s" % [rarity, CardRules.cost_of(c), CardRules.Data.LEAGUES[c["league"]]["name"]], 17, CardRules.RARITY_COLORS[rarity].lightened(0.35)))
	var lines: Array[String] = []
	if CardRules.is_batter(c):
		lines.append("%s　%s" % [_side_text(c), "、".join(c["pos"].map(func(p: String) -> String: return CardRules.SLOT_NAMES[p]))])
	if CardRules.is_pitcher(c):
		lines.append("%s　%s" % ["右投" if int(c["hand"]) > 0 else "左投", c["role"]])
		lines.append("必殺球：%s" % SpecialPitch.TYPES[SpecialPitch.type_of(c["pit"])]["name"])
		lines.append("、".join(c["pitches"].map(func(k: String) -> String: return PitchLibrary.PITCHES[k]["name"])))
	for l in lines:
		info.add_child(_label(l, 16, DIM, true))
	for id: String in roster.growth.traits(c["id"]):
		var t: Dictionary = CardRules.Data.TRAITS[id]
		info.add_child(_label("★ %s：%s" % [t["name"], t["desc"]], 16, ACCENT.lightened(0.3), true))
	info.add_child(_label("「%s」" % c["note"], 15, Color(1, 1, 1, 0.6), true))
	return info


## 這張卡現在的守備位置，不在陣中是空的。
func _slot_of(id: String) -> String:
	var at := roster.slots_of(id)
	return at[0] if not at.is_empty() else ""


## 可以放的位置，一個位置一顆按鈕。
func _actions(c: Dictionary) -> Control:
	var id: String = c["id"]
	if not roster.usable(id):
		return _label("還沒收藏到：比賽後的獎勵有機會拿到，或切到自由模式直接使用", 16, DIM, true)
	var targets: Array = []
	if CardRules.is_batter(c):
		targets.append_array(c["pos"])
		if not "DH" in targets:
			targets.append("DH")
	if CardRules.is_pitcher(c):
		targets.append_array(["SP"] if CardRules.is_batter(c) else CardRules.PIT_SLOTS)
	if _slot != "" and CardRules.fits(c, _slot):
		targets = [_slot]
	var row := _hbox(6)
	for s: String in targets:
		var here: bool = roster.slots[s] == id
		var text: String = CardRules.SLOT_NAMES[s]
		if _slot != "":
			text = "移出" + text if here else "放到%s%s" % [text, "（不熟，守備 -%d）" % int(CardRules.OUT_OF_POSITION) if s in CardRules.FIELD_SLOTS and not s in c["pos"] else ""]
		else:
			text = ("移出" if here else "換到" if _slot_of(id) != "" else "放到") + text
		var b := _button(text, func() -> void:
			if here:
				roster.remove(s)
			else:
				roster.place(s, id)
				if _single:
					_picking = false
			_changed(), not here, 17)
		b.name = "Place" + s
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	return row


# ---------------------------------------------------------------- 比賽後的獎勵

func _build_reward() -> Control:
	var center := CenterContainer.new()
	var col := _vbox(10 if _small else 18)
	center.add_child(col)
	var title := _label(_reward_title, 26 if _single else 38, ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var cards := _hbox(12 if _portrait else 28)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	var w := minf(160.0, (510.0 - 12.0 * (_reward.size() - 1)) / _reward.size()) if _portrait else (140.0 if _small else 200.0)
	for id: String in _reward:
		var v := CardView.new(CardRules.card(id), Vector2(w, w * CardView.BASE.y / CardView.BASE.x))
		v.name = "Reward_" + id
		v.selected = id == _card
		v.pressed.connect(func() -> void:
			_card = id
			_flipped = false
			_rebuild())
		cards.add_child(v)
	col.add_child(cards)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.panel(Color(1, 1, 1, 0.06), 12, 16))
	panel.custom_minimum_size = Vector2(510 if _portrait else 680, 200 if _small else 250)
	col.add_child(panel)
	var c := CardRules.card(_card)
	if c.is_empty():
		var hint := _label("點一張看能力，選一張加入收藏", 20, DIM)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(hint)
	else:
		var row := _hbox(12)
		panel.add_child(row)
		var info := _info(c)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		row.add_child(_radar(c, Vector2(230, 210)))
	var take := _button("收下%s" % c["name"] if not c.is_empty() else "先選一張", func() -> void:
		roster.unlock(_card)
		roster.save()
		_reward = []
		close(), not c.is_empty(), 24)
	take.name = "Take"
	take.disabled = c.is_empty()
	take.custom_minimum_size = Vector2(0, 58)
	col.add_child(take)
	return center
