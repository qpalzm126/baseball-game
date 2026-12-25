extends "res://scripts/game/overlay_screen.gd"
## 贏球禮物：球員卡收藏完之後，從幾份禮物裡挑一份。內容在 cards/gifts.gd。

const Roster := preload("res://scripts/cards/roster.gd")
const Gifts := preload("res://scripts/cards/gifts.gd")
const Career := preload("res://scripts/modes/career.gd")
const StaffScreen := preload("res://scripts/game/staff_screen.gd")

var roster: Roster
var career: Career
var _gifts: Array = []
var _title := ""
var _taken := {}                # 收下的那一份，非空就顯示結果
var _lines: Array = []


func setup(p_roster: Roster, p_career: Career) -> void:
	roster = p_roster
	career = p_career


func _ready() -> void:
	super()
	_cover = 0.97
	layer = 12


func show_gifts(gifts: Array, title: String) -> void:
	_gifts = gifts
	_title = title
	_taken = {}
	open_page()


## 還沒挑之前不能用 Esc 跳過，免得不小心把禮物丟掉。
func _back() -> void:
	if not _taken.is_empty():
		close()


func _take(g: Dictionary) -> void:
	var got := Gifts.apply(roster, g)
	if int(got["coins"]) > 0:
		career.earn(got["coins"])
	roster.save()
	_taken = g
	_lines = got["lines"]
	rebuild()


func _face(g: Dictionary, size: float) -> Control:
	var f := StaffScreen.Face.new()
	f.text = g["face"]
	f.tint = g["color"]
	f.custom_minimum_size = Vector2(size, size)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _build(page: VBoxContainer) -> void:
	var col := centered(page, 700)
	if not _taken.is_empty():
		col.add_child(_face(_taken, 100))
		col.add_child(label(_taken["name"], 34, _taken["color"], false, true))
		for l: String in _lines:
			col.add_child(label(l, 21, Color.WHITE, true, true))
		var ok := button("繼續", close, true, 24)
		ok.name = "Ok"
		col.add_child(ok)
		return
	col.add_child(label(_title, 28 if _portrait else 38, ACCENT, true, true))
	col.add_child(label("球員卡都收藏到了，改成挑一份禮物。", 18, DIM, true, true))
	for i in _gifts.size():
		var g: Dictionary = _gifts[i]
		var made := tile(_take.bind(g), Color(g["color"], 0.12), Color(g["color"], 0.5))
		(made[0] as Button).name = "Gift%d" % i
		var row := hbox(16)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_face(g, 64))
		var text := vbox(2)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(label(g["name"], 24, g["color"]))
		text.add_child(label(g["text"], 18, Color.WHITE, true))
		row.add_child(text)
		made[1].add_child(row)
		col.add_child(made[0])
