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


## 填色加墨線。
func _poly(points: Array, color: Color, line := 2.6) -> void:
	var pts := PackedVector2Array(points)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, Art.INK, line)


func _ball(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at, r + 1.4, Art.INK)
	draw_circle(at, r, color)


## 半圓的頭髮或帽子，左上有反光。
func _dome(at: Vector2, r: Vector2, color: Color) -> void:
	var pts := []
	for i in 19:
		pts.append(at + Vector2.from_angle(PI + PI * i / 18.0) * r)
	_poly(pts, color)
	draw_arc(at, r.y * 0.76, PI + 0.55, PI + 1.25, 8, Color(color.lightened(0.45), 0.8), 3)


func _draw() -> void:
	var s := size.x / 100.0
	draw_set_transform(size * 0.5, 0.0, Vector2(s, s))
	var team: Color = Tourney.RIVALS[who]["color"]
	var look: Dictionary = LOOKS[who]
	if unknown:
		draw_circle(Vector2.ZERO, 49, Color(1, 1, 1, 0.08))
		draw_circle(Vector2(0, -2), 25, Color(0, 0, 0, 0.45))
		draw_colored_polygon(PackedVector2Array([Vector2(-30, 40), Vector2(-20, 24), Vector2(20, 24), Vector2(30, 40)]), Color(0, 0, 0, 0.45))
		return
	# 底：隊色的放射光
	draw_circle(Vector2.ZERO, 49, team.darkened(0.55))
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a) * 48, Vector2.from_angle(a + 0.34) * 48]), Color(team.lightened(0.15), 0.32))
	draw_circle(Vector2(0, -4), 35, Color(1, 1, 1, 0.07))
	draw_arc(Vector2.ZERO, 47.5, 0, TAU, 48, team.lightened(0.25), 2.5)
	var skin := Color(look["skin"])
	var hair := Color(look["hair"])
	var extra: String = look["extra"]
	match extra:
		"broom":
			draw_line(Vector2(35, 36), Vector2(31, -26), Art.INK, 7)
			draw_line(Vector2(35, 36), Vector2(31, -26), Color("9a6a3f"), 4)
			_poly([Vector2(24, -24), Vector2(37, -25), Vector2(43, -44), Vector2(16, -42)], Color("d9ab52"))
			for i in 4:
				draw_line(Vector2(27 + i * 2.6, -27), Vector2(21 + i * 5.6, -41), Color("9a7430"), 1.4)
			draw_line(Vector2(23, -27), Vector2(38, -28), Color("b91c1c"), 3)
		"sticks":
			for e: float in [-1.0, 1.0]:
				draw_line(Vector2(e * 41, 26), Vector2(e * 25, -32), Art.INK, 7)
				draw_line(Vector2(e * 41, 26), Vector2(e * 25, -32), Color("e7c08a"), 4)
				_ball(Vector2(e * 24.5, -34), 4, Color("f3d7ab"))
		"long":
			_poly([Vector2(-29, -12), Vector2(29, -12), Vector2(34, 18), Vector2(31, 37), Vector2(20, 32), Vector2(-20, 32), Vector2(-31, 37), Vector2(-34, 18)], hair)
			for x: float in [-28.0, -24.0, 24.0, 28.0]:
				draw_line(Vector2(x, 0), Vector2(x * 1.05, 30), hair.lightened(0.3), 1.6)
	# 肩膀、領口
	_poly([Vector2(-34, 36), Vector2(-28, 27), Vector2(-12, 21), Vector2(12, 21), Vector2(28, 27), Vector2(34, 36), Vector2(20, 44), Vector2(-20, 44)], team)
	draw_colored_polygon(PackedVector2Array([Vector2(12, 22), Vector2(28, 28), Vector2(33, 36), Vector2(20, 43), Vector2(8, 43)]), team.darkened(0.22))
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 21), Vector2(9, 21), Vector2(0, 33)]), skin.darkened(0.16))
	draw_polyline(PackedVector2Array([Vector2(-12, 20), Vector2(0, 34), Vector2(12, 20)]), Color("f8fafc"), 3.6)
	draw_line(Vector2(0, 34), Vector2(0, 43), team.darkened(0.45), 2)
	# 耳朵和臉，右下有陰影
	for e: float in [-1.0, 1.0]:
		_ball(Vector2(e * 25, 1), 5, skin.darkened(0.06))
		draw_circle(Vector2(e * 25, 1), 2.4, skin.darkened(0.24))
	_ball(Vector2(0, -2), 26, skin.darkened(0.15))
	Art.ellipse(self, Vector2(-1.8, -3.4), Vector2(23.6, 23.8), skin)
	for e: float in [-1.0, 1.0]:
		Art.ellipse(self, Vector2(e * 15, 8), Vector2(4.6, 3), Color("ef6a5a", 0.34))
	match look["hat"]:
		"bun":
			_ball(Vector2(0, -35), 8, hair)
			draw_arc(Vector2(0, -35), 5, PI + 0.4, PI + 1.6, 6, hair.lightened(0.4), 2)
			_dome(Vector2(0, -6), Vector2(27, 24), hair)
			for i in 5:
				_poly([Vector2(-26 + i * 10, -8), Vector2(-14 + i * 10, -8), Vector2(-22 + i * 11, -1 - i % 2 * 3)], hair, 0.01)
			draw_line(Vector2(-8, -29), Vector2(8, -29), Color("dc2626"), 3.4)
		"band":
			_dome(Vector2(0, -8), Vector2(27, 22), hair)
			for i in 5:
				draw_line(Vector2(-16 + i * 8, -26 + absf(i - 2) * 2), Vector2(-18 + i * 9, -14), hair.darkened(0.3), 1.6)
			draw_line(Vector2(-27, -11), Vector2(27, -11), Art.INK, 11)
			draw_line(Vector2(-26, -11), Vector2(26, -11), Color("f8fafc"), 7.5)
			draw_circle(Vector2(0, -11), 3.5, Color("dc2626"))
			for y: float in [-4.0, 3.0]:
				draw_line(Vector2(26, -11), Vector2(37, -11 + y), Color("f8fafc"), 3)
		"cap":
			_dome(Vector2(0, -8), Vector2(28, 24), team)
			draw_line(Vector2(0, -32), Vector2(0, -12), team.darkened(0.3), 1.6)
			_ball(Vector2(0, -20), 5.4, Color("fbbf24"))
			draw_circle(Vector2(0, -20), 3, team.darkened(0.3))
			_poly([Vector2(-26, -12), Vector2(0, -15), Vector2(26, -12), Vector2(34, -5), Vector2(0, -9), Vector2(-34, -5)], team.darkened(0.32))
		"straw":
			_poly([Vector2(-47, -7), Vector2(-20, -28), Vector2(0, -45), Vector2(20, -28), Vector2(47, -7), Vector2(0, -12)], Color("dcb25c"))
			for i in 9:
				draw_line(Vector2(0, -42), Vector2(-40 + i * 10, -10 - absf(i - 4) * -0.6), Color("a87b2d", 0.75), 1.4)
			for r: float in [0.45, 0.75]:
				draw_polyline(PackedVector2Array([Vector2(-47 * r, -45 + 38 * r), Vector2(0, -45 + 34 * r), Vector2(47 * r, -45 + 38 * r)]), Color("a87b2d"), 1.6)
		"hood":
			_dome(Vector2(0, -6), Vector2(30, 27), hair)
			draw_line(Vector2(-29, -10), Vector2(29, -10), Art.INK, 11)
			draw_line(Vector2(-28, -10), Vector2(28, -10), Color("94a3b8"), 7.5)
			draw_line(Vector2(-27, -12), Vector2(27, -12), Color("e2e8f0"), 1.8)
			draw_arc(Vector2(0, -10), 2.6, 0.6, TAU, 10, Color("334155"), 1.6)
		"crown":
			_dome(Vector2(0, -8), Vector2(27, 20), hair.darkened(0.04))
			_poly([Vector2(-18, -22), Vector2(-21, -42), Vector2(-9, -32), Vector2(0, -47), Vector2(9, -32), Vector2(21, -42), Vector2(18, -22)], Color("fbbf24"))
			draw_line(Vector2(-18, -24.5), Vector2(18, -24.5), Color("fde68a"), 3)
			for g: Array in [[-10, "3b82f6"], [0, "dc2626"], [10, "22c55e"]]:
				_ball(Vector2(g[0], -29), 2.4, Color(g[1] as String))
		"bald":
			Art.ellipse(self, Vector2(-9, -20), Vector2(6, 3.6), Color(1, 1, 1, 0.55))
	match extra:
		"mask":
			_poly([Vector2(-26, 3), Vector2(0, -1), Vector2(26, 3), Vector2(21, 18), Vector2(0, 27), Vector2(-21, 18)], hair)
			for y: float in [9.0, 15.0]:
				draw_line(Vector2(-19, y - 1), Vector2(-4, y + 2), hair.lightened(0.25), 1.6)
		"beard":
			_poly([Vector2(-26, 2), Vector2(-13, 9), Vector2(0, 6), Vector2(13, 9), Vector2(26, 2), Vector2(23, 17), Vector2(15, 24), Vector2(9, 31), Vector2(0, 28), Vector2(-9, 31), Vector2(-15, 24), Vector2(-23, 17)], hair)
			for i in 5:
				draw_line(Vector2(-14 + i * 7, 14), Vector2(-11 + i * 5.5, 25), hair.lightened(0.25), 1.6)
		"elder":
			_poly([Vector2(-20, 8), Vector2(-8, 11), Vector2(0, 8), Vector2(8, 11), Vector2(20, 8), Vector2(14, 27), Vector2(6, 36), Vector2(0, 46), Vector2(-6, 36), Vector2(-14, 27)], Color("f8fafc"))
			for i in 4:
				draw_line(Vector2(-9 + i * 6, 19), Vector2(-4 + i * 2.6, 34), Color("c4c9d4"), 1.6)
		"stubble":
			for i in 14:
				draw_circle(Vector2(-13 + i % 7 * 4.3, 17 - absf(i % 7 - 3) * 1.4 + i / 7 * 3), 0.9, Color(0, 0, 0, 0.4))
		"dots":
			for i in 3:
				draw_circle(Vector2(-7 + i * 7, -17), 2, Color("9a3412"))
		"scarf":
			_poly([Vector2(18, 24), Vector2(28, 28), Vector2(40, 22), Vector2(37, 31), Vector2(22, 34)], Color("b91c1c"))
			_poly([Vector2(-22, 20), Vector2(0, 25), Vector2(22, 20), Vector2(20, 31), Vector2(0, 35), Vector2(-20, 31)], Color("dc2626"))
			draw_line(Vector2(-16, 28), Vector2(8, 31), Color("991b1b"), 1.8)
		"fox":
			for e: float in [-1.0, 1.0]:
				_poly([Vector2(e * 27, -15), Vector2(e * 26, -42), Vector2(e * 9, -29)], team)
				draw_colored_polygon(PackedVector2Array([Vector2(e * 23, -22), Vector2(e * 23, -35), Vector2(e * 15, -28)]), Color("fde2d3"))
	_paint_face(look, hair)


## 眼睛、眉毛、鼻子和嘴。
func _paint_face(look: Dictionary, hair: Color) -> void:
	var brow := Art.INK if look["hat"] in ["bald", "hood"] else (Color("d6d9e0") if look["extra"] == "elder" else hair.darkened(0.35))
	for e: float in [-1.0, 1.0]:
		var at := Vector2(e * 10, 0)
		if mood < 0:
			draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), Art.INK, 2.5)
			draw_line(at + Vector2(4, -4), at + Vector2(-4, 4), Art.INK, 2.5)
			continue
		if look["eyes"] == "shut":
			draw_arc(at, 4.8, 0.2, PI - 0.2, 8, Art.INK, 2.5)
			draw_line(at + Vector2(-5, -7), at + Vector2(5, -7), brow, 2.4)
			continue
		var sharp: bool = look["eyes"] == "sharp"
		Art.ellipse(self, at, Vector2(6.0, 5.0 if sharp else 5.8), Art.INK)
		Art.ellipse(self, at + Vector2(0, 0.6), Vector2(4.8, 3.7 if sharp else 4.6), Color("fffdf5"))
		draw_circle(at + Vector2(-e * 0.8, 0.5), 3.0, Color("3b2a20"))
		draw_circle(at + Vector2(-e * 0.8, 0.5), 1.7, Color("0b0f17"))
		draw_circle(at + Vector2(-e * 0.8 - 1, -0.7), 1.1, Color.WHITE)
		if sharp:
			draw_line(at + Vector2(-e * 7, -3), at + Vector2(e * 7, -7.5), Art.INK, 3.2)
		else:
			draw_line(at + Vector2(-5, -8.4), at + Vector2(5, -8.4), brow, 2.6)
	if look["extra"] == "mask":
		return
	draw_line(Vector2(-1, 5), Vector2(1.6, 8), Color(0, 0, 0, 0.32), 1.8)
	var ink := Color("9f1239")
	if mood < 0:
		draw_arc(Vector2(0, 18), 5, PI + 0.3, TAU - 0.3, 8, ink, 2.5)
	elif mood > 0:
		_poly([Vector2(-8, 11), Vector2(8, 11), Vector2(5, 17), Vector2(0, 19), Vector2(-5, 17)], ink, 2)
		draw_line(Vector2(-6, 12.4), Vector2(6, 12.4), Color.WHITE, 2)
	else:
		draw_arc(Vector2(0, 11), 5, 0.5, PI - 0.5, 6, ink, 2.4)
