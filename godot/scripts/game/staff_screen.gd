extends "res://scripts/game/overlay_screen.gd"
## 教練團的畫面：聘請教練、決定誰上工。規則在 cards/staff.gd。

const Roster := preload("res://scripts/cards/roster.gd")
const Staff := preload("res://scripts/cards/staff.gd")
const Career := preload("res://scripts/modes/career.gd")

var roster: Roster
var career: Career
var _message := ""


## 教練的大頭：一個顏色一個字。
class Face:
	extends Control
	var text := ""
	var tint := Color.WHITE
	var dim := false

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := size * 0.5
		draw_circle(c, r, Color(tint, 0.35 if dim else 1.0))
		draw_circle(c, r - 4.0, Color(0.05, 0.08, 0.14))
		var font := get_theme_default_font()
		var fs := roundi(r * 0.95)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(tint, 0.5 if dim else 1.0))


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career


func _ready() -> void:
	super()
	layer = 12


func open() -> void:
	_message = ""
	open_page()


func _done(message: String) -> void:
	_message = message
	roster.apply_staff()
	roster.save()
	rebuild()


func _build(page: VBoxContainer) -> void:
	var head := hbox(12)
	head.add_child(button("← 返回", close))
	head.add_child(label("教練團", 26 if _portrait else 34))
	var gap := spacer()
	gap.size_flags_vertical = Control.SIZE_FILL
	head.add_child(gap)
	head.add_child(label("球探幣 %d" % career.coins(), 20 if _portrait else 26, ACCENT.lightened(0.25)))
	page.add_child(head)
	page.add_child(label(_message if _message != "" else "最多 %d 位同時上工，聘過的人隨時可以換。每位都有好處，也有一點怪癖。" % Staff.MAX_ACTIVE, 17, GOOD if _message != "" else DIM, true))
	var scroll := scroller()
	page.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 1 if _portrait else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var order: Array = Staff.COACHES.filter(func(c: Dictionary) -> bool: return c["id"] in roster.staff.hired) + Staff.COACHES.filter(func(c: Dictionary) -> bool: return not c["id"] in roster.staff.hired)
	for c: Dictionary in order:
		grid.add_child(_row(c))


func _row(c: Dictionary) -> Control:
	var id: String = c["id"]
	var hired: bool = id in roster.staff.hired
	var on: bool = id in roster.staff.active
	var row := hbox(12)
	var face := Face.new()
	face.text = c["face"]
	face.tint = c["color"]
	face.dim = not hired
	face.custom_minimum_size = Vector2(60, 60)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)
	var text := vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(label(c["name"], 20, c["color"] if on else Color.WHITE))
	text.add_child(label("＋ " + c["good"], 15, GOOD, true))
	text.add_child(label("－ " + c["bad"], 15, BAD, true))
	row.add_child(text)
	var b: Button
	if hired:
		b = button("上工中" if on else "上工", func() -> void:
			roster.staff.toggle(id)
			_done("%s%s。" % [c["name"], "開始上工" if id in roster.staff.active else "先回去休息"]), on, 18)
		b.name = "Toggle_" + id
	else:
		var cost := roster.duels.price(id)          # 在牌桌上贏過他就打折
		b = button("聘請\n%d 幣" % cost, func() -> void:
			if career.pay(cost) and roster.staff.hire(id):
				_done("%s加入教練團！%s" % [c["name"], "" if id in roster.staff.active else "名額滿了，按「上工」可以換他上場。"]), false, 17)
		b.name = "Hire_" + id
		b.disabled = career.coins() < cost
	b.custom_minimum_size = Vector2(92, 58)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(b)
	var p := panel(row, Color(c["color"], 0.16) if on else Color(1, 1, 1, 0.05), 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p
