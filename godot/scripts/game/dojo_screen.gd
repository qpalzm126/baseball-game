extends "res://scripts/game/overlay_screen.gd"
## 修煉場的畫面：首頁（境界與小遊戲清單）→ 挑弟子與難度 → 玩小遊戲 → 結果。規則在 scripts/dojo/dojo.gd。

const Dojo := preload("res://scripts/dojo/dojo.gd")
const DojoSfx := preload("res://scripts/dojo/dojo_sfx.gd")
const DojoMusic := preload("res://scripts/dojo/dojo_music.gd")
const Art := preload("res://scripts/dojo/dojo_art.gd")
const RivalFace := preload("res://scripts/dojo/rival_face.gd")
const Drill := preload("res://scripts/dojo/drill.gd")
const InkScene := preload("res://scripts/dojo/ink_scene.gd")
const PictureShader := preload("res://shaders/picture_fade.gdshader")
const Tourney := Dojo.Tourney
const FishArt := preload("res://scripts/dojo/fish_art.gd")
const CardView := preload("res://scripts/game/card_view.gd")
const Rules := Dojo.Roster.Rules

enum Page { HOME, PICK, PLAY, RESULT, SKILLS, POND, TOURNEY, DUEL, CAVES, EVENT }

var dojo: Dojo
var sound: DojoSfx
var music: DojoMusic
var drill: Drill
var _page := Page.HOME
var _game := {}                # 正在看的小遊戲（Dojo.DRILLS 其中一個或 TRIBULATION）
var _who := []                 # [卡片 id, "bat" / "pit"]
var _level := 0
var _trial := false            # 正在玩師父的考驗
var _duel := {}                # 進行中的武林大會對戰，見 Tourney.start()
var _rng := RandomNumberGenerator.new()
var _last := {}                # 上一次的結算
var _event := {}               # 這次遇到的奇遇，見 encounter.gd
var _event_out := {}           # 選完之後的結果，還沒選是空的
var _strip_x := 0
var _fish_y := 0
var _message := ""             # 靈池頁剛做了什麼
var _strip: ScrollContainer
var _scene: InkScene            # 選單後面的夜色山水


func setup(p_dojo: Dojo) -> void:
	dojo = p_dojo


func _ready() -> void:
	super()
	sound = DojoSfx.new()
	add_child(sound)
	music = DojoMusic.new()
	add_child(music)
	_scene = InkScene.new()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_scene) and not _scene.is_inside_tree():
		_scene.free()


## 山水留著重複用，不用每次換頁都重畫；放在底色上面、內容下面。
func rebuild() -> void:
	_put_scene_away()
	super()
	_root.add_child(_scene)
	_root.move_child(_scene, 1)


func _put_scene_away() -> void:
	if _scene.get_parent():
		_scene.get_parent().remove_child(_scene)


func open() -> void:
	_page = Page.HOME
	_duel = {}
	_rng.randomize()
	_who = dojo.last_disciple()
	dojo.tidy_caves()
	open_page()
	music.play("calm")
	sound.prepare.call_deferred()


func close() -> void:
	_drop_drill()
	_put_scene_away()
	music.play("")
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
		Page.DUEL:
			_duel = {}
			_go(Page.TOURNEY)
		Page.PLAY:
			if not _duel.is_empty():      # 比到一半離開算認輸，沒有損失
				_duel = {}
				_go(Page.TOURNEY)
				return
			_go({"tribulation": Page.HOME, "fishing": Page.POND}.get(_game["id"], Page.PICK))
		_:
			_go(Page.HOME)


func _go(page: Page) -> void:
	_drop_drill()
	_page = page
	music.play("pond" if page == Page.POND else "calm")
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
		Page.POND:
			_build_pond(page)
		Page.TOURNEY:
			_build_tourney(page)
		Page.DUEL:
			_build_duel(page)
		Page.CAVES:
			_build_caves(page)
		Page.EVENT:
			_build_event(page)


## 橫拿時分成左右兩欄，直拿時兩邊都是同一欄。回傳 [左, 右]。
func _columns(page: VBoxContainer, left := 1.0, right := 1.0) -> Array[VBoxContainer]:
	if _portrait:
		return [page, page]
	var row := hbox(18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)
	var out: Array[VBoxContainer] = []
	for ratio: float in [left, right]:
		var col := vbox(12)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = ratio
		row.add_child(col)
		out.append(col)
	return out


func _header(page: VBoxContainer, title: String, back: String) -> void:
	var head := hbox(14)
	head.add_child(button("← " + back, _back))
	head.add_child(label(title, 26))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("球探幣 %d" % dojo.career.coins(), 20, ACCENT.lightened(0.25)))
	page.add_child(head)


## 在 tile() 的右邊放一張小插圖，文字讓開，左緣淡出融進底色。
static func _picture(t: Array, id: String) -> void:
	var b: Button = t[0]
	var pic := TextureRect.new()
	pic.texture = load("res://assets/dojo/%s.webp" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.anchor_left = 0.60
	pic.anchor_right = 1.0
	pic.anchor_bottom = 1.0
	for side: Array in [[SIDE_TOP, 2.0], [SIDE_RIGHT, -2.0], [SIDE_BOTTOM, -2.0]]:
		pic.set_offset(side[0], side[1])
	var mat := ShaderMaterial.new()
	mat.shader = PictureShader
	pic.material = mat
	pic.resized.connect(func() -> void: mat.set_shader_parameter("size", pic.size))
	b.add_child(pic)
	b.move_child(pic, 0)
	var words: MarginContainer = b.get_child(1)
	words.anchor_right = 0.66


## 一張圓角的插圖，寬度照欄位、高度照比例。
static func _framed(id: String, height: float) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = load("res://assets/dojo/%s.webp" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.custom_minimum_size = Vector2(height * pic.texture.get_width() / pic.texture.get_height(), height)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var mat := ShaderMaterial.new()
	mat.shader = PictureShader
	mat.set_shader_parameter("fade", 0.0)
	mat.set_shader_parameter("radius", 14.0)
	pic.material = mat
	pic.resized.connect(func() -> void: mat.set_shader_parameter("size", pic.size))
	return pic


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
	var cols := _columns(page, 1.0, 1.7)
	cols[0].add_child(_realm_panel())
	var scroll := scroller()
	cols[1].add_child(scroll)
	var list := vbox(12)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	(list if _portrait else cols[0]).add_child(_trial_tile())
	list.add_child(_caves_tile())
	list.add_child(_pond_tile())
	list.add_child(_tourney_tile())
	var grid := GridContainer.new()
	grid.columns = 1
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
		_picture(t, d["id"])
		var top := hbox(12)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(label(d["name"], 25))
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
	_picture(t, today["drill"]["id"])
	var ink := Color("fde047") if not done else DIM
	t[1].add_child(label("師父的考驗", 24, ink))
	t[1].add_child(label("%s・%s" % [today["drill"]["name"], today["twist"]["name"]], 19, ink, true))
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


# ---------------------------------------------------------------- 閉關

func _caves_tile() -> Control:
	var status := dojo.cave_status()
	var ready: bool = status[1] > 0
	var t := tile(func() -> void:
		_message = ""
		_strip_x = 0
		_go(Page.CAVES), Color("3f3f46"), Color("fde047") if ready else Color("a1a1aa"))
	(t[0] as Button).name = "Caves"
	_picture(t, "caves")
	t[1].add_child(label("閉關", 25))
	var text := "山洞空著，派球員進去吧"
	if ready:
		text = "%d 位練滿了，去接他們出關" % status[1]
	elif status[0] > 0:
		text = "%d 位球員閉關中" % status[0]
	t[1].add_child(label(text, 17, Color("fde047") if ready else GOOD))
	t[1].add_child(label("關掉遊戲也會繼續練，%d 小時練滿。" % int(Dojo.Retreat.FULL), 16, Color(1, 1, 1, 0.8), true))
	return t[0]


func _build_caves(page: VBoxContainer) -> void:
	_header(page, "閉關", "修煉場")
	var cols := _columns(page, 1.0, 1.25)
	cols[0].add_child(label("球員在山洞裡練最弱的一項，關掉遊戲也算，%d 小時練滿。閉關中一樣可以上場。" % int(Dojo.Retreat.FULL), 17, DIM, true))
	cols[0].add_child(label("派誰進去？　%s（%s）" % [Rules.card(_who[0])["name"], "投球" if _who[1] == "pit" else "打擊"], 20, ACCENT, true))
	_add_strip(cols[0])
	if _message != "":
		cols[0].add_child(label(_message, 18, GOOD, true))
	var scroll := scroller()
	cols[1].add_child(scroll)
	var list := vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in Dojo.Retreat.CAVES.size():
		list.add_child(_cave_row(i))


func _cave_row(i: int) -> Control:
	var who := dojo.retreat.inside(i)
	var open_now := dojo.cave_open(i)
	var full := dojo.retreat.filled(i)
	var row := hbox(12)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(96, 84)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(_paint_cave.bind(pic, not who.is_empty(), open_now, full))
	row.add_child(pic)
	var v := vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	if not open_now:
		v.add_child(label("第 %d 個山洞" % (i + 1), 20, DIM))
		v.add_child(label("突破到「%s」開放" % Dojo.REALMS[Dojo.Retreat.CAVES[i]]["name"], 16, DIM, true))
	elif who.is_empty():
		v.add_child(label("空的山洞", 20))
		var at := dojo.retreat.where(_who[0], _who[1])
		var go := button("派%s進去" % Rules.card(_who[0])["name"] if at < 0 else "已經在閉關了", func() -> void:
			dojo.retreat.enter(i, _who[0], _who[1])
			_message = "%s進山洞了，過幾個小時再來接。" % Rules.card(_who[0])["name"]
			sound.play("gong", 0.8)
			_strip_x = _strip.scroll_horizontal
			rebuild(), at < 0, 18)
		go.name = "Enter%d" % i
		go.disabled = at >= 0
		v.add_child(go)
	else:
		var c := Rules.card(who["id"])
		var stat := dojo.stat_for({"bat": -1, "pit": -1}, who["id"], who["key"])
		v.add_child(label("%s　練%s" % [c.get("name", "？"), (Rules.Data.PIT_STATS if who["key"] == "pit" else Rules.Data.BAT_STATS)[stat]], 20))
		v.add_child(_bar(full, Color("fde047") if full >= 1.0 else GOOD))
		var left := ceili((1.0 - full) * Dojo.Retreat.FULL * 60.0)
		v.add_child(label("練滿了！" if full >= 1.0 else "再 %d 小時 %d 分練滿" % [left / 60, left % 60], 16, Color("fde047") if full >= 1.0 else DIM, true))
		var ready := dojo.retreat.can_leave(i)
		var out := button("出關" if ready else "剛進去", func() -> void:
			var o := dojo.leave_cave(i)
			if not o.is_empty():
				var names: Array = Rules.Data.PIT_STATS if o["key"] == "pit" else Rules.Data.BAT_STATS
				_message = "%s出關！%s修煉點 +%d%s" % [Rules.card(o["id"])["name"], names[o["stat"]], o["growth"]["gained"], "，%s +%d！" % [names[o["stat"]], o["growth"]["ups"]] if o["growth"]["ups"] > 0 else ""]
				sound.play("gong", 1.4)
			_strip_x = _strip.scroll_horizontal
			rebuild(), full >= 1.0, 18)
		out.name = "Leave%d" % i
		out.disabled = not ready
		row.add_child(out)
	var p := panel(row, Color(1, 1, 1, 0.07 if open_now else 0.03), 10, Color("fde047") if full >= 1.0 else Color.TRANSPARENT)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


## 山洞的小圖：有人就畫打坐的球員，練得越滿光越亮；還沒開的洞口被石頭堵住。
static func _paint_cave(c: Control, busy: bool, open_now: bool, full: float) -> void:
	var mid := Vector2(c.size.x * 0.5, c.size.y)
	for i in 7:
		var a := PI + PI * i / 6.0
		Art.rock(c, mid + Vector2(0, -8) + Vector2(cos(a) * 41, sin(a) * 60), Vector2(15, 14), Color("77736c") if open_now else Color("57534e"), 10 + i, 0.8 if i % 3 == 1 else 0.0)
	Art.ellipse(c, mid + Vector2(0, -8), Vector2(34, 52), Color("14100e"))
	if not open_now:
		Art.rock(c, mid + Vector2(-9, -16), Vector2(28, 27), Color("6f6a64"), 31)
		Art.rock(c, mid + Vector2(19, -10), Vector2(18, 17), Color("8a857d"), 32)
	elif busy:
		for i in 3:
			c.draw_circle(mid + Vector2(0, -28), 32 - i * 8, Color(1.0, 0.8, 0.3, 0.05 + 0.13 * full))
		Art.hero(c, mid + Vector2(0, -4), 0.66, [Vector2(-22, -14), Vector2(22, -14)], [], 1.0, 0, 0.0, true)
	c.draw_rect(Rect2(0, c.size.y - 4, c.size.x, 4), Color("44403c"))


# ---------------------------------------------------------------- 靈池

func _pond_tile() -> Control:
	var t := tile(func() -> void:
		_message = ""
		_strip_x = 0
		_go(Page.POND), Color(Dojo.FISHING["color"].darkened(0.35), 0.9), Dojo.FISHING["color"])
	(t[0] as Button).name = "Pond"
	_picture(t, "fishing")
	t[1].add_child(label("靈池釣魚", 25))
	t[1].add_child(label("圖鑑 %d / %d　魚簍值 %d 幣" % [dojo.pond.kinds(), Dojo.Pond.FISH.size(), dojo.pond.basket_value()], 17, GOOD))
	t[1].add_child(label("放鬆一下。魚可以賣，也可以煮湯讓球員調子變好。", 16, Color(1, 1, 1, 0.8), true))
	return t[0]


func _build_pond(page: VBoxContainer) -> void:
	var pond := dojo.pond
	_header(page, "靈池", "修煉場")
	var go := button("▶  去釣魚（四竿）", func() -> void: _play(Dojo.FISHING), true, 24)
	go.name = "Fish"
	var cols := _columns(page, 1.0, 1.25)
	cols[0].add_child(go)
	var growth := dojo.roster.growth
	var mood: int = growth.mood(_who[0])
	cols[0].add_child(label("魚湯給誰喝？　%s：%s" % [Rules.card(_who[0])["name"], growth.MOODS[mood + 2]], 19, growth.MOOD_COLORS[mood + 2].lightened(0.2), true))
	_add_strip(cols[0])
	var next := Dojo.Pond.ALBUM.filter(func(a: Array) -> bool: return pond.kinds() < a[0])
	var goal := "，集滿 %d 種送 %d 幣" % next[0] if not next.is_empty() else "，全部集滿！"
	cols[0].add_child(label(_message if _message != "" else "圖鑑 %d / %d%s" % [pond.kinds(), Dojo.Pond.FISH.size(), goal], 17, GOOD if _message != "" else DIM, true))
	var scroll := scroller()
	cols[1].add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for f: Dictionary in Dojo.Pond.FISH:
		grid.add_child(_fish_row(f))
	var y := _fish_y
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = y
		scroll.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: _fish_y = int(v))


func _fish_row(f: Dictionary) -> Control:
	var pond := dojo.pond
	var id: String = f["id"]
	var known := pond.best(id) > 0
	var n := pond.count(id)
	var rank: Dictionary = Dojo.Pond.RANKS[f["rank"]]
	var row := hbox(10)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(92, 62)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(func() -> void: FishArt.paint(pic, pic.size * 0.5, 0.8, f, known))
	row.add_child(pic)
	var v := vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(label((f["name"] if known else "？？？") + ("　×%d" % n if n > 0 else ""), 20, rank["color"].lightened(0.2)))
	v.add_child(label("%s・%s%s" % [Dojo.Pond.SPOTS[f["spot"]], rank["name"], "・最大 %d 公分" % pond.best(id) if known else ""], 15, DIM))
	if known:
		v.add_child(label(f["note"], 15, Color(1, 1, 1, 0.75), true))
	row.add_child(v)
	if n > 0:
		if pond.can_cook(id):
			var soup := button("煮湯", func() -> void:
				var who: String = Rules.card(_who[0])["name"]
				_strip_x = _strip.scroll_horizontal
				_message = "%s喝了%s湯，調子變好了！" % [who, f["name"]] if pond.cook(id, _who[0]) else "%s已經絕好調，喝不下了" % who
				sound.play("splash", 1.2)
				rebuild(), false, 17)
			soup.name = "Cook_" + id
			row.add_child(soup)
		var sell := button("賣 %d 幣" % (n * Dojo.Pond.price(f)), func() -> void:
			_strip_x = _strip.scroll_horizontal
			_message = "賣掉%s，拿到 %d 球探幣" % [f["name"], pond.sell(id)]
			sound.play("pluck", 1.3)
			rebuild(), false, 17)
		sell.name = "Sell_" + id
		row.add_child(sell)
	var p := panel(row, Color(1, 1, 1, 0.07 if known else 0.03), 10)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _fishing_result(col: VBoxContainer, o: Dictionary) -> void:
	var fish: Array = _last["fish"]
	col.add_child(label("今天的漁獲", 30, ACCENT.lightened(0.2), false, true))
	if fish.is_empty():
		col.add_child(label("一條都沒有。師父說這叫「放生」。", 20, DIM, true, true))
	for c: Dictionary in fish:
		var f := Dojo.Pond.fish(c["id"])
		var tag: String = "　新品種！" if c["id"] in o["new"] else ("　新紀錄！" if c["id"] in o["records"] else "")
		var row := hbox(12)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(100, 62)
		pic.draw.connect(func() -> void: FishArt.paint(pic, pic.size * 0.5, 0.85, f))
		row.add_child(pic)
		var v := vbox(0)
		v.add_child(label(f["name"] + tag, 22, Dojo.Pond.RANKS[f["rank"]]["color"].lightened(0.2)))
		v.add_child(label("%d 公分　%s" % [c["size"], f["note"]], 16, DIM))
		row.add_child(v)
		col.add_child(panel(row, Color(1, 1, 1, 0.07), 10))
	if not fish.is_empty():
		col.add_child(label("修為 +%d%s" % [o["power"], "　圖鑑獎勵 +%d 幣" % o["coins"] if o["coins"] > 0 else ""], 19, ACCENT.lightened(0.25), true, true))
	var again := button("▶  再釣四竿", func() -> void: _play(Dojo.FISHING), true, 22)
	again.name = "Again"
	col.add_child(again)
	col.add_child(button("回靈池看魚簍", func() -> void:
		_message = ""
		_go(Page.POND)))


# ---------------------------------------------------------------- 武林大會

func _tourney_tile() -> Control:
	var n := dojo.tourney.beaten()
	var t := tile(func() -> void: _go(Page.TOURNEY), Color("5b1a2a"), Color("e11d48"))
	(t[0] as Button).name = "Tourney"
	_picture(t, "tourney")
	t[1].add_child(label("武林大會", 25))
	t[1].add_child(label("你是武林盟主！" if n >= Tourney.RIVALS.size() else "下一位對手：%s（%d / %d）" % [Tourney.RIVALS[n]["name"], n, Tourney.RIVALS.size()], 17, GOOD))
	t[1].add_child(label("跟對手比小遊戲，三戰兩勝，第一次打贏有獎金。", 16, Color(1, 1, 1, 0.8), true))
	return t[0]


func _build_tourney(page: VBoxContainer) -> void:
	_header(page, "武林大會", "修煉場")
	page.add_child(label("比三個小遊戲，先贏兩個的獲勝。打贏才能挑戰下一位，輸了沒有損失。", 18, DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var list := vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var n := dojo.tourney.beaten()
	for i in Tourney.RIVALS.size():
		var r: Dictionary = Tourney.RIVALS[i]
		var open_now := dojo.tourney.can_face(i)
		var color: Color = r["color"]
		var t := tile(func() -> void:
			_duel = Tourney.start(i, Dojo.DRILLS.map(func(d: Dictionary) -> String: return d["id"]), _rng)
			_last = {}
			_go(Page.DUEL), Color(color.darkened(0.55), 0.9) if open_now else Color(1, 1, 1, 0.04), color if i == n else Color.TRANSPARENT)
		(t[0] as Button).disabled = not open_now
		(t[0] as Button).name = "Rival%d" % i
		var row := hbox(14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t[1].add_child(row)
		var face := RivalFace.new(i, 64.0, not open_now)
		face.mood = -1 if i < n else 0
		row.add_child(face)
		var words := vbox(2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(words)
		words.add_child(label(("%d. %s　%s" % [i + 1, r["name"], "✓" if i < n else ""]) if open_now else "%d. ？？？" % (i + 1), 22, Color.WHITE if open_now else DIM))
		if open_now:
			words.add_child(label("%s・擅長%s・%s" % [r["title"], Dojo.find(r["best"])["name"], "再比一次 %d 幣" % Tourney.REMATCH if i < n else "獎金 %d 幣" % r["reward"]], 16, GOOD if i == n else DIM, true))
		list.add_child(t[0])
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll) and n < list.get_child_count():
		scroll.ensure_control_visible(list.get_child(n))


## 對戰頁：開打前、每一局之間、整場結束都用這一頁。
func _build_duel(page: VBoxContainer) -> void:
	var col := centered(page, 720.0)
	var r: Dictionary = Tourney.RIVALS[_duel["rival"]]
	var over := Tourney.over(_duel)
	var o: Dictionary = _last.get("outcome", {})
	col.add_child(label("你　%d : %d　%s" % [_duel["score"][0], _duel["score"][1], r["name"]], 34, Color.WHITE, true, true))
	if _last.has("won"):
		col.add_child(label("這一局%s！　你 %d 分，對手 %d 分" % ["贏了" if _last["won"] else "輸了", _last["points"], _last["foe_points"]], 20, GOOD if _last["won"] else BAD, true, true))
	var line: String = r["say"]
	if over:
		line = r["lose"] if o["won"] else "再練練吧，我等你。"
	var talk := vbox(6)
	talk.add_child(label(r["name"], 18, (r["color"] as Color).lightened(0.35)))
	talk.add_child(label("「%s」" % line, 22, Color.WHITE, true))
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.alignment = BoxContainer.ALIGNMENT_CENTER
	var says := hbox(16)
	var face := RivalFace.new(_duel["rival"], 96.0)
	if over:
		face.mood = -1 if o["won"] else 1
	says.add_child(face)
	says.add_child(talk)
	col.add_child(panel(says, Color((r["color"] as Color).darkened(0.6), 0.9), 18, r["color"]))
	if over:
		var big := label("勝利！" if o["won"] else "落敗", 56, Color("fde047") if o["won"] else DIM, false, true)
		col.add_child(big)
		_stamp(big)
		if o["coins"] > 0:
			col.add_child(label("%s球探幣 +%d" % ["獎金：" if o["first"] else "", o["coins"]], 21, ACCENT.lightened(0.25), true, true))
		if o["first"] and dojo.tourney.beaten() >= Tourney.RIVALS.size():
			col.add_child(label("你成為武林盟主了！", 26, GOOD, true, true))
		var back := button("回武林大會", _back, true, 22)
		back.name = "Back"
		col.add_child(back)
		return
	for i in 3:
		var state := "　← 這一局" if i == _duel["round"] else ("　✓" if i < _duel["round"] else "")
		col.add_child(label("第 %d 局　%s%s" % [i + 1, Dojo.find(_duel["drills"][i])["name"], state], 20, ACCENT.lightened(0.2) if i == _duel["round"] else DIM, true, true))
	var d := Dojo.find(_duel["drills"][_duel["round"]])
	col.add_child(label(d["text"], 17, DIM, true, true))
	var go := button("▶  開始第 %d 局" % (_duel["round"] + 1), func() -> void: _play(d), true, 24)
	go.name = "Go"
	col.add_child(go)
	col.add_child(button("認輸離開", _back))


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
	var cols := _columns(page, 1.0, 1.25)
	var about := tile(func() -> void: pass, Color(_game["color"].darkened(0.5), 0.92), _game["color"])
	(about[0] as Button).disabled = true
	(about[0] as Button).add_theme_stylebox_override("disabled", flat(Color(_game["color"].darkened(0.5), 0.92), 12, 14, _game["color"]))
	_picture(about, _game["id"])
	about[1].custom_minimum_size.y = 104
	about[1].alignment = BoxContainer.ALIGNMENT_CENTER
	about[1].add_child(label(_game["text"], 18, Color.WHITE, true))
	cols[0].add_child(about[0])
	if _trial:
		cols[0].add_child(label("考驗「%s」：%s" % [dojo.trial()["twist"]["name"], dojo.trial()["twist"]["text"]], 18, Color("fde047"), true))
	cols[1].add_child(label("誰要修煉？", 22, ACCENT))
	_add_strip(cols[1])
	cols[0].add_child(_stat_panel())
	_build_levels(cols[1])


## 橫向捲動的球員卡，點了就換人。
func _add_strip(page: VBoxContainer) -> void:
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
	var strip := _strip
	var x := _strip_x
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(strip):
		strip.scroll_horizontal = x


func _build_levels(page: VBoxContainer) -> void:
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
	_event = {}
	_game = game
	_page = Page.PLAY
	music.play({"tribulation": "storm", "fishing": "pond", "breath": "calm"}.get(game["id"], "drill"))
	_put_scene_away()
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	drill = (load(game["script"]) as GDScript).new()
	drill.level = dojo.realm() if game["id"] == "tribulation" else _level
	if not _duel.is_empty():
		var foe: Dictionary = Tourney.RIVALS[_duel["rival"]]
		drill.level = 0
		drill.rival = {"name": foe["name"], "color": foe["color"], "target": Tourney.target(_duel)}
	drill.twist = dojo.trial()["twist"]["id"] if _trial and game in Dojo.DRILLS else ""
	drill.rng.randomize()
	drill.title = game["name"]
	if dojo.first_time(game["id"]):
		drill.guide = game["how"]
		dojo.mark_seen(game["id"])
	drill.cue.connect(sound.play)
	drill.finished.connect(_finish)
	_root.add_child(drill)
	var quit := button("×", _back, false, 24)
	quit.name = "Quit"
	quit.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0.45)))
	quit.position = Vector2(8, 8)
	quit.scale = Vector2.ONE * (1.0 if _portrait else 1.1)
	quit.custom_minimum_size = Vector2(56, 52)
	_root.add_child(quit)


func _finish(r: Dictionary) -> void:
	_last = r
	if not _duel.is_empty():
		_last["foe_points"] = roundi(drill.par * Tourney.target(_duel))
		_last["won"] = Tourney.record(_duel, r["score"])
		sound.play("gong", 1.4 if _last["won"] else 0.7)
		if Tourney.over(_duel):
			_last["outcome"] = dojo.tourney.finish(_duel)
		_go(Page.DUEL)
		return
	if _game["id"] == "tribulation":
		_last["outcome"] = dojo.finish_tribulation(r["passed"])
		sound.play("gong", 1.2 if r["passed"] else 0.6)
	elif _game["id"] == "fishing":
		_last["outcome"] = dojo.finish_fishing(r["fish"])
	else:
		_last["outcome"] = dojo.finish(_game, _level, _who[0], _who[1], r["score"])
		if _trial:
			_last["trial"] = dojo.finish_trial(r["score"])
		if _last["outcome"]["growth"]["ups"] > 0:
			sound.play("gong", 1.5)
		_event = dojo.encounter.roll(_rng, Dojo.Career.today())
		_event_out = {}
	_go(Page.RESULT)


# ---------------------------------------------------------------- 結果

func _build_result(page: VBoxContainer) -> void:
	var o: Dictionary = _last["outcome"]
	var plain: bool = _game["id"] in ["tribulation", "fishing"]
	var col := centered(page, 720.0 if plain else 940.0)
	if _game["id"] == "tribulation":
		_tribulation_result(col, o)
		return
	if _game["id"] == "fishing":
		_fishing_result(col, o)
		return
	var cols := _columns(col, 1.0, 1.7)      # 橫拿高度不夠，評價放左邊、其他放右邊
	for c in cols:
		c.alignment = BoxContainer.ALIGNMENT_CENTER
	var left := cols[0]
	col = cols[1]
	var grade: String = o["grade"]
	left.add_child(_framed(_game["id"], 150.0 if _portrait else 130.0))
	left.add_child(label(_game["name"], 24, DIM, false, true))
	var g := label(grade, 110, {"S": Color("fde047"), "A": Color("fb923c"), "B": Color("60a5fa")}.get(grade, DIM), false, true)
	g.name = "Grade"
	left.add_child(g)
	_stamp(g)
	left.add_child(label("%d 分　最高連擊 %d%s" % [_last["points"], _last["combo"], "　新紀錄！" if o["record"] else ""], 20, Color.WHITE, true, true))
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
		var bar := _bar(0.0, GOOD)
		v.add_child(bar)
		bar.create_tween().tween_property(bar, "value", float(growth["have"]) / growth["need"], 0.7).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	if not _event.is_empty():
		col.add_child(_event_tile())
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


# ---------------------------------------------------------------- 奇遇

func _event_tile() -> Control:
	var color: Color = _event["color"]
	var t := tile(_go.bind(Page.EVENT), color.darkened(0.4), color.lightened(0.35))
	(t[0] as Button).name = "Event"
	_picture(t, "event_" + str(_event["id"]))
	t[1].add_child(label("奇遇：%s" % _event["name"], 23, Color("fde047")))
	t[1].add_child(label("回去的路上好像碰到了什麼，去看看", 16, Color(1, 1, 1, 0.85), true))
	return t[0]


func _build_event(page: VBoxContainer) -> void:
	var col := centered(page, 940.0)
	var cols := _columns(col, 1.0, 1.9)
	for c in cols:
		c.alignment = BoxContainer.ALIGNMENT_CENTER
	var color: Color = _event["color"]
	var seal := label(_event["seal"], 36, Color.WHITE, false, true)
	seal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_theme_stylebox_override("normal", flat(color, 10, 2, color.lightened(0.4)))
	seal.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	seal.offset_left = -74
	seal.offset_top = -74
	seal.offset_right = -10
	seal.offset_bottom = -10
	var scene := _framed("event_" + str(_event["id"]), 330.0 if _portrait else 225.0)
	scene.add_child(seal)
	cols[0].add_child(scene)
	cols[0].add_child(label(_event["name"], 26, color.lightened(0.55), true, true))
	if _event_out.is_empty():
		_event_choices(cols[1])
	else:
		_stamp(seal)
		_event_result(cols[1])


func _event_choices(col: VBoxContainer) -> void:
	col.add_child(panel(label(_event["text"], 21, Color.WHITE, true)))
	for i: int in _event["options"].size():
		var o: Dictionary = _event["options"][i]
		var risky: bool = o["odds"] < 1.0
		var able := dojo.can_choose(o)
		var t := tile(_choose.bind(i), Color(1, 1, 1, 0.1), ACCENT if risky else Color("64748b"))
		var b: Button = t[0]
		b.name = "Option%d" % i
		b.disabled = not able
		t[1].add_child(label(o["text"], 22, Color.WHITE if able else DIM, true))
		var line := "一定成功：%s" % _gain_text(o["win"])
		if risky:
			line = "成功 %d%%：%s\n失敗：%s" % [roundi(o["odds"] * 100), _gain_text(o["win"]), _gain_text(o["lose"])]
		if o.has("cost"):
			line = ("先付 %d 球探幣\n成功 %d%%：%s" % [o["cost"], roundi(o["odds"] * 100), _gain_text(o["win"])]) if able else "球探幣不夠，要 %d" % o["cost"]
		t[1].add_child(label(line, 17, GOOD if not risky else ACCENT.lightened(0.3), true))
		col.add_child(b)
	col.add_child(label("修煉點給%s最弱的一項" % Rules.card(_who[0])["name"], 16, DIM, true, true))


static func _gain_text(gain: Dictionary) -> String:
	var parts: PackedStringArray = []
	for v: Array in [["points", "修煉點"], ["power", "修為"], ["coins", "球探幣"]]:
		if gain.has(v[0]):
			parts.append("%s %+d" % [v[1], gain[v[0]]])
	return "　".join(parts)


func _choose(i: int) -> void:
	if not _event_out.is_empty():
		return
	_event_out = dojo.choose(_event, i, _who, _rng)
	if _event_out.is_empty():
		return
	sound.play("gong", 1.4 if _event_out["good"] else 0.6)
	_go(Page.EVENT)


func _event_result(col: VBoxContainer) -> void:
	var o := _event_out
	var v := vbox(10)
	v.add_child(label(o["text"], 22, Color.WHITE, true))
	if o.has("growth"):
		var g: Dictionary = o["growth"]
		var stat: String = (Rules.Data.PIT_STATS if _who[1] == "pit" else Rules.Data.BAT_STATS)[o["stat"]]
		v.add_child(label("%s　%s修煉點 +%d%s" % [Rules.card(_who[0])["name"], stat, g["gained"], "，%s +%d！" % [stat, g["ups"]] if g["ups"] > 0 else ""], 20, GOOD, true))
	for row: Array in [["power", "修為"], ["coins", "球探幣"]]:
		if o[row[0]] != 0:
			v.add_child(label("%s %+d" % [row[1], o[row[0]]], 20, GOOD if o[row[0]] > 0 else BAD))
	col.add_child(panel(v))
	col.add_child(label("奇遇錄 %d / %d" % [dojo.encounter.kinds(), Dojo.Encounter.LIST.size()], 17, DIM, false, true))
	if o["album"] > 0:
		col.add_child(label("每一種奇遇都碰過了！球探幣 +%d" % o["album"], 21, Color("fde047"), true, true))
	var again := button("▶  再練一次", func() -> void: _play(_game), true, 22)
	again.name = "Again"
	col.add_child(again)
	col.add_child(button("回修煉場", func() -> void: _go(Page.HOME)))


## 蓋章：大字從很大縮回原本大小。等排版完才知道中心在哪裡。
func _stamp(l: Label) -> void:
	l.modulate.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(l):
		return
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(2.4, 2.4)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.12)


func _tribulation_result(col: VBoxContainer, o: Dictionary) -> void:
	var realm_name: String = Dojo.REALMS[o["realm"]]["name"]
	if o["passed"]:
		col.add_child(label("突破成功！", 30, GOOD, false, true))
		var big := label(realm_name, 84, Color("fde047"), false, true)
		col.add_child(big)
		_stamp(big)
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
