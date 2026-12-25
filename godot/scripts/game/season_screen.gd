extends "res://scripts/game/overlay_screen.gd"
## 球季模式的畫面：開季、排名表、下一場、個人成績、球季結束。

signal play_requested
signal card_requested
signal start_requested

const Season := preload("res://scripts/modes/season.gd")
const Rules := preload("res://scripts/cards/card_rules.gd")
const Parks := preload("res://scripts/modes/parks.gd")

var season: Season
var names: Array = []            # 五隊的名字，索引同 Season 的隊伍編號
var colors: Array = []
var _notice := ""
var _notice_color := Color.WHITE
var _card := false
var _ended := {}                 # 剛結束的球季：report 的內容加上 {"table_order", "stats", "mvp"}


func setup(p_season: Season, p_names: Array, p_colors: Array) -> void:
	season = p_season
	names = p_names
	colors = p_colors


func open() -> void:
	_notice = ""
	_ended = {}
	open_page()


func resume() -> void:
	open_page()


## ended：球季結束時的內容，還沒結束就是空的。
func show_result(result: int, report: Dictionary, ended: Dictionary) -> void:
	_ended = ended
	_card = report["champion"]
	if report["clinched"]:
		_notice = "打進總冠軍賽！"
		_notice_color = ACCENT
	else:
		_notice = ["輸了這場，下一場討回來！", "平手收場", "贏球！"][result + 1]
		_notice_color = [BAD, ACCENT, GOOD][result + 1]
	open_page()


func _build(page: VBoxContainer) -> void:
	if not _ended.is_empty():
		_build_ended(page)
	elif not season.active():
		_build_start(page)
	else:
		_build_season(page)


func _build_start(page: VBoxContainer) -> void:
	var col := centered(page)
	col.add_child(label("球季模式", 48 if _portrait else 60, Color.WHITE, false, true))
	col.add_child(label("五隊爭冠！打 8 場三局的例行賽，前兩名進總冠軍賽，三戰兩勝。後半季要到對手的主場，他們還會各補一位明星。", 21, Color(0.9, 0.93, 0.97), true, true))
	if season.titles() > 0:
		col.add_child(label("★ 冠軍 %d 次，對手也越來越強" % season.titles(), 20, ACCENT, false, true))
	col.add_child(button("▶  開季！", func() -> void:
		start_requested.emit()
		_notice = ""
		rebuild(), true, 26))
	col.add_child(button("← 主選單", close))


func _build_season(page: VBoxContainer) -> void:
	var final: bool = season.run["phase"] == "final"
	page.add_child(label("總冠軍賽" if final else "球季模式　%d / 8 場" % season.played(), 26 if _portrait else 34))
	if _notice != "":
		page.add_child(label(_notice, 22, _notice_color, true, true))
	var foe := season.opponent()
	var info := vbox(6)
	info.add_child(label("下一場：對 %s" % names[foe] + ("　系列賽 %d 勝 %d 敗" % [season.run["final"][1], season.run["final"][0]] if final else ""), 26))
	var park: Dictionary = Parks.LIST[season.park()]
	info.add_child(label("球場　%s：%s" % [park["name"], park["desc"]], 18, Color(0.85, 0.9, 0.96), true))
	if season.guest() != "":
		info.add_child(label("對手補強　%s 打第四棒" % Rules.card(season.guest())["name"], 18, Color("fca5a5"), true))
	page.add_child(panel(info))
	page.add_child(button("▶  出戰", func() -> void: play_requested.emit(), true, 28))
	var scroll := scroller()
	page.add_child(scroll)
	var body: BoxContainer = vbox(14) if _portrait else hbox(18)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var left := vbox(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.4
	body.add_child(left)
	left.add_child(_table(season.standings(), season.run["table"]))
	if not season.run["last"].is_empty():
		left.add_child(label("最近賽果　" + "、".join(season.run["last"].map(func(g: Array) -> String:
			return "%s %d：%d %s" % [names[g[0]], g[2], g[3], names[g[1]]])), 16, DIM, true))
	body.add_child(_leaders(season.run["stats"]))
	var row := hbox(10)
	for b: Button in [button("← 主選單（進度會保留）", close, false, 17), button("放棄這季", func() -> void:
			season.abandon()
			rebuild(), false, 17)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	page.add_child(row)


func _table(order: Array, table: Array) -> Control:
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 14 if _portrait else 26)
	grid.add_theme_constant_override("v_separation", 8)
	for h: String in ["", "球隊", "勝", "敗", "和", "勝率", "分差"]:
		grid.add_child(label(h, 16, DIM))
	for i in order.size():
		var t: int = order[i]
		var r: Array = table[t]
		var c := ACCENT if t == Season.ME else Color.WHITE
		var diff := int(r[3]) - int(r[4])
		grid.add_child(label(str(i + 1), 20, GOOD if i < 2 else DIM))
		var name_label := label(names[t], 20, (colors[t] as Color).lightened(0.45) if t != Season.ME else c)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		for v: String in [str(r[0]), str(r[1]), str(r[2]), ("%.3f" % Season.rate(r)), "%+d" % diff]:
			grid.add_child(label(v, 20, c))
	var v := vbox(8)
	v.add_child(label("排名（前兩名進總冠軍賽）", 18, DIM))
	v.add_child(grid)
	return panel(v)


func _leaders(stats: Dictionary) -> Control:
	var v := vbox(8)
	v.add_child(label("我隊打擊成績", 18, DIM))
	var top := Season.leaders(stats).slice(0, 5)
	if top.is_empty():
		v.add_child(label("還沒有。打完第一場就會出現！", 17, DIM, true))
	for s: Dictionary in top:
		v.add_child(label("%s　%s　%d 安 %d 轟" % [Rules.card(s["id"])["name"], average(s), int(s.get("hits", 0)), int(s.get("hr", 0))], 19))
	var p := panel(v)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


static func average(s: Dictionary) -> String:
	var ab := int(s.get("ab", 0))
	return "%.3f" % (float(s.get("hits", 0)) / ab) if ab > 0 else "--"


func _build_ended(page: VBoxContainer) -> void:
	var won: bool = _ended["champion"]
	var col := centered(page)
	col.add_child(label("總冠軍！" if won else "球季結束", 52 if _portrait else 72, Color("fbbf24") if won else Color("93c5fd"), false, true))
	col.add_child(label("這一季的王座是你的。下一季對手會更強！" if won else "冠軍是%s，例行賽你排第 %d。" % [names[_ended["winner"]], _ended["rank"]], 21, Color(0.9, 0.93, 0.97), true, true))
	if _ended["mvp"] != "":
		var s: Dictionary = _ended["stats"][_ended["mvp"]]
		var v := vbox(4)
		v.add_child(label("我隊球季 MVP", 17, DIM, false, true))
		v.add_child(label(Rules.card(_ended["mvp"])["name"], 34, ACCENT, false, true))
		v.add_child(label("打擊率 %s　%d 安打　%d 全壘打" % [average(s), int(s.get("hits", 0)), int(s.get("hr", 0))], 19, Color.WHITE, false, true))
		if _ended["trained"]:
			v.add_child(label("冠軍獎勵：免費特訓一級！", 18, GOOD, false, true))
		col.add_child(panel(v))
	col.add_child(label("球探幣 +%d" % _ended["coins"], 20, Color("fde047"), false, true))
	if _card:
		col.add_child(button("冠軍獎勵：挑一張新球員卡", func() -> void:
			_card = false
			card_requested.emit()
			if visible:
				rebuild(), true, 22))
	col.add_child(button("▶  下一季", func() -> void:
		_ended = {}
		_card = false
		rebuild(), not _card, 24))
	col.add_child(button("← 主選單", close))
