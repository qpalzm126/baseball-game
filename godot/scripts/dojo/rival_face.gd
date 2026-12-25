extends Control
## 武林大會對手的大頭貼，用程式畫。mood：0 平常、1 得意、-1 輸了。

const Art := preload("res://scripts/dojo/dojo_art.gd")
const Tourney := preload("res://scripts/dojo/tourney.gd")
## 每位對手的長相。hat：頭上戴的；eyes：眼睛；extra：臉上或旁邊的東西。順序跟 Tourney.RIVALS 一樣。
const LOOKS := [
	{"skin": "f2c9a1", "hat": "bun", "hair": "3b2a20", "eyes": "dot", "extra": "broom"},
	{"skin": "e0ac7e", "hat": "band", "hair": "9ca3af", "eyes": "dot", "extra": "stubble"},
	{"skin": "f2c9a1", "hat": "cap", "hair": "7f1d1d", "eyes": "sharp", "extra": "fox"},
	{"skin": "e8b88c", "hat": "bald", "hair": "e8b88c", "eyes": "shut", "extra": "dots"},
	{"skin": "c98f63", "hat": "cap", "hair": "292524", "eyes": "sharp", "extra": "beard"},
	{"skin": "f2c9a1", "hat": "straw", "hair": "14532d", "eyes": "sharp", "extra": "scarf"},
	{"skin": "f6d3b3", "hat": "band", "hair": "831843", "eyes": "dot", "extra": "sticks"},
	{"skin": "f2c9a1", "hat": "hood", "hair": "1e293b", "eyes": "sharp", "extra": "mask"},
	{"skin": "f2c9a1", "hat": "cap", "hair": "4c1d95", "eyes": "sharp", "extra": "long"},
	{"skin": "f2c9a1", "hat": "crown", "hair": "ffffff", "eyes": "dot", "extra": "elder"},
]

var who := 0
var mood := 0
var unknown := false        # 還沒輪到的對手只看得到黑影


func _init(p_who := 0, p_size := 64.0, p_hidden := false) -> void:
	who = p_who
	unknown = p_hidden
	custom_minimum_size = Vector2(p_size, p_size)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


## 半圓的頭髮或帽子。
func _dome(at: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 15:
		pts.append(at + Vector2.from_angle(PI + PI * i / 14.0) * r)
	draw_colored_polygon(pts, color)


func _draw() -> void:
	var s := size.x / 100.0
	draw_set_transform(size * 0.5, 0.0, Vector2(s, s))
	var team: Color = Tourney.RIVALS[who]["color"]
	draw_circle(Vector2.ZERO, 49, Color(1, 1, 1, 0.08) if unknown else team.darkened(0.45))
	var look: Dictionary = LOOKS[who]
	if unknown:
		draw_circle(Vector2(0, -2), 25, Color(0, 0, 0, 0.45))
		_poly([Vector2(-30, 40), Vector2(-20, 24), Vector2(20, 24), Vector2(30, 40)], Color(0, 0, 0, 0.45))
		return
	var skin := Color(look["skin"])
	var hair := Color(look["hair"])
	var extra: String = look["extra"]
	if extra == "broom":
		draw_line(Vector2(34, 36), Vector2(30, -28), Color("8a5a33"), 5)
		_poly([Vector2(22, -26), Vector2(38, -28), Vector2(42, -44), Vector2(16, -42)], Color("d9ab52"))
	elif extra == "sticks":
		draw_line(Vector2(-40, 26), Vector2(-24, -30), Color("e7c08a"), 5)
		draw_line(Vector2(40, 26), Vector2(24, -30), Color("e7c08a"), 5)
	elif extra == "long":
		_poly([Vector2(-30, -12), Vector2(30, -12), Vector2(34, 36), Vector2(-34, 36)], hair)
	# 肩膀
	_poly([Vector2(-33, 38), Vector2(-20, 22), Vector2(20, 22), Vector2(33, 38), Vector2(20, 45), Vector2(-20, 45)], team)
	draw_circle(Vector2(0, -2), 26, skin)
	match look["hat"]:
		"bun":
			_dome(Vector2(0, -6), Vector2(27, 24), hair)
			draw_circle(Vector2(0, -34), 8, hair)
		"band":
			_dome(Vector2(0, -8), Vector2(27, 22), hair)
			draw_line(Vector2(-26, -11), Vector2(26, -11), Color.WHITE, 8)
			draw_circle(Vector2(0, -11), 3.5, Color("dc2626"))
		"cap":
			_dome(Vector2(0, -8), Vector2(28, 24), team)
			draw_line(Vector2(-8, -9), Vector2(38, -8), team.darkened(0.35), 7)
		"straw":
			_poly([Vector2(-46, -8), Vector2(0, -44), Vector2(46, -8)], Color("d9ab52"))
			draw_line(Vector2(-46, -8), Vector2(46, -8), Color("a87b2d"), 5)
		"hood":
			_dome(Vector2(0, -6), Vector2(30, 27), hair)
			draw_line(Vector2(-29, -8), Vector2(29, -8), Color("94a3b8"), 7)
		"crown":
			_dome(Vector2(0, -8), Vector2(27, 20), hair)
			_poly([Vector2(-18, -22), Vector2(-20, -42), Vector2(-9, -32), Vector2(0, -46), Vector2(9, -32), Vector2(20, -42), Vector2(18, -22)], Color("fbbf24"))
	match extra:
		"mask":
			_poly([Vector2(-26, 3), Vector2(26, 3), Vector2(20, 20), Vector2(0, 27), Vector2(-20, 20)], hair)
		"beard":
			_poly([Vector2(-26, 2), Vector2(-12, 8), Vector2(12, 8), Vector2(26, 2), Vector2(17, 24), Vector2(0, 33), Vector2(-17, 24)], hair)
		"elder":
			_poly([Vector2(-15, 10), Vector2(15, 10), Vector2(8, 34), Vector2(0, 44), Vector2(-8, 34)], Color.WHITE)
		"stubble":
			for i in 7:
				draw_circle(Vector2(-12 + i * 4, 18 - absf(i - 3)), 1.1, Color(0, 0, 0, 0.4))
		"dots":
			for i in 3:
				draw_circle(Vector2(-7 + i * 7, -18), 2, Color("9a3412"))
		"scarf":
			draw_line(Vector2(-20, 24), Vector2(20, 24), Color("dc2626"), 9)
		"fox":
			for e: float in [-1.0, 1.0]:
				_poly([Vector2(e * 26, -14), Vector2(e * 24, -38), Vector2(e * 10, -26)], Color("ef4444"))
	# 眼睛和嘴
	for e: float in [-1.0, 1.0]:
		var at := Vector2(e * 10, -1)
		if mood < 0:
			draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), Art.INK, 2.5)
			draw_line(at + Vector2(4, -4), at + Vector2(-4, 4), Art.INK, 2.5)
		elif look["eyes"] == "shut":
			draw_arc(at, 4.5, 0.2, PI - 0.2, 8, Art.INK, 2.5)
		else:
			draw_circle(at, 3.4, Art.INK)
			if look["eyes"] == "sharp":
				draw_line(at + Vector2(-e * 6, -4), at + Vector2(e * 6, -8), Art.INK, 3)
	if extra != "mask":
		var ink := Color("9f1239")
		if mood < 0:
			draw_arc(Vector2(0, 18), 5, PI + 0.3, TAU - 0.3, 8, ink, 2.5)
		elif mood > 0:
			draw_arc(Vector2(0, 10), 7, 0.2, PI - 0.2, 8, ink, 3)
		else:
			draw_line(Vector2(-5, 13), Vector2(5, 13), ink, 2.5)
