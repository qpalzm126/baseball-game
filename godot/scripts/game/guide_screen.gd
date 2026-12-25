extends "res://scripts/game/overlay_screen.gd"
## 開放新系統時的一頁說明。內容在 cards/guide.gd。

const StaffScreen := preload("res://scripts/game/staff_screen.gd")

var _step := {}


func _ready() -> void:
	super()
	_cover = 0.97
	layer = 12


func show_step(step: Dictionary) -> void:
	_step = step
	open_page()


func _build(page: VBoxContainer) -> void:
	var col := centered(page, 640)
	col.add_child(label("新開放", 20, DIM, false, true))
	var face := StaffScreen.Face.new()
	face.text = _step["face"]
	face.tint = _step["color"]
	face.custom_minimum_size = Vector2(110, 110)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(face)
	col.add_child(label(_step["name"], 36 if _portrait else 44, _step["color"], false, true))
	col.add_child(label(_step["text"], 21, Color.WHITE, true, true))
	col.add_child(label(_step["where"], 18, ACCENT.lightened(0.25), true, true))
	var ok := button("知道了", close, true, 24)
	ok.name = "Ok"
	col.add_child(ok)
