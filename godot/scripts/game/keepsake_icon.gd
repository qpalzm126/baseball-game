extends Control
## 紀念品的小圖。還沒拿到的只畫剪影。座標以 48×48 為準。

const Look := preload("res://scripts/game/ui_look.gd")

var id := ""
var owned := false


func _init(p_id := "", p_owned := false, side := 64.0) -> void:
	id = p_id
	owned = p_owned
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _c(color: Color) -> Color:
	return color if owned else Color(0.24, 0.31, 0.43)


func _poly(pts: Array, color: Color) -> void:
	var p := PackedVector2Array(pts)
	draw_colored_polygon(p, _c(color))
	p.append(p[0])
	draw_polyline(p, _c(color), 0.8, true)


func _dot(at: Vector2, r: float, color: Color) -> void:
	draw_circle(at, r, _c(color), true, -1.0, true)


func _line(a: Vector2, b: Vector2, color: Color, w := 1.6) -> void:
	draw_line(a, b, _c(color), w, true)


func _draw() -> void:
	var k := minf(size.x, size.y) / 48.0
	Look.panel(Color(Color("fbbf24"), 0.16) if owned else Color(0.02, 0.04, 0.08, 0.5), 12 * k, 0).draw(get_canvas_item(), Rect2(Vector2.ZERO, Vector2(48, 48) * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	match id:
		"cat":
			_poly([Vector2(9, 25), Vector2(39, 25), Vector2(34, 38), Vector2(14, 38)], Color("38bdf8"))
			_poly([Vector2(13, 25), Vector2(18, 19), Vector2(30, 19), Vector2(35, 25)], Color("b45309"))
			_line(Vector2(9, 25), Vector2(39, 25), Color("e0f2fe"), 2.4)
			for at: Vector2 in [Vector2(24, 33), Vector2(20.5, 29.6), Vector2(24, 28.4), Vector2(27.5, 29.6)]:
				_dot(at, 2.6 if at.y > 32 else 1.5, Color.WHITE)
		"trophy":
			draw_arc(Vector2(14, 17), 5, PI * 0.5, PI * 1.5, 16, _c(Color("d6a15c")), 2.2, true)
			draw_arc(Vector2(34, 17), 5, -PI * 0.5, PI * 0.5, 16, _c(Color("d6a15c")), 2.2, true)
			_poly([Vector2(14, 9), Vector2(34, 9), Vector2(31, 24), Vector2(26, 28), Vector2(22, 28), Vector2(17, 24)], Color("c98d45"))
			_poly([Vector2(22, 28), Vector2(26, 28), Vector2(27, 34), Vector2(21, 34)], Color("a16b2c"))
			_poly([Vector2(15, 34), Vector2(33, 34), Vector2(33, 40), Vector2(15, 40)], Color("8a5a24"))
			_poly([Vector2(15, 13), Vector2(33, 16), Vector2(32.4, 19), Vector2(15.8, 16.4)], Color("e8dcc0"))
		"cactus":
			_poly([Vector2(20, 12), Vector2(24, 9), Vector2(28, 12), Vector2(28, 32), Vector2(20, 32)], Color("22a05a"))
			_line(Vector2(20, 25), Vector2(13, 24), Color("22a05a"), 4.4)
			_line(Vector2(13, 25), Vector2(13, 17), Color("22a05a"), 4.4)
			_line(Vector2(28, 22), Vector2(35, 21), Color("22a05a"), 4.4)
			_line(Vector2(35, 22), Vector2(35, 14), Color("22a05a"), 4.4)
			_line(Vector2(24, 13), Vector2(24, 30), Color("86efac"), 0.9)
			for i in 5:
				_dot(Vector2(24, 8) + Vector2.from_angle(TAU * i / 5.0 - PI / 2) * 3.0, 2.0, Color("f472b6"))
			_dot(Vector2(24, 8), 1.6, Color("fde047"))
			_poly([Vector2(15, 31), Vector2(33, 31), Vector2(30, 41), Vector2(18, 41)], Color("c2622d"))
		"song":
			_poly([Vector2(11, 8), Vector2(37, 8), Vector2(37, 40), Vector2(11, 40)], Color("f1e7d0"))
			for y: float in [14.0, 17.0, 20.0, 28.0, 31.0, 34.0]:
				_line(Vector2(14, y), Vector2(34, y), Color("b9a98a"), 0.7)
			for n: Array in [[Vector2(19, 20), Vector2(28, 18)], [Vector2(18, 34), Vector2(29, 32)]]:
				for at: Vector2 in n:
					_dot(at, 2.2, Color("1e293b"))
					_line(at + Vector2(1.9, 0), at + Vector2(1.9, -8), Color("1e293b"), 1.2)
				_line(n[0] + Vector2(1.9, -8), n[1] + Vector2(1.9, -8), Color("1e293b"), 2.0)
		"letter":
			_poly([Vector2(8, 14), Vector2(40, 14), Vector2(40, 36), Vector2(8, 36)], Color("f8efe0"))
			draw_polyline(PackedVector2Array([Vector2(8, 14), Vector2(24, 27), Vector2(40, 14)]), _c(Color("c9b48f")), 1.6, true)
			_dot(Vector2(22.4, 26), 2.8, Color("ef4444"))
			_dot(Vector2(25.6, 26), 2.8, Color("ef4444"))
			_poly([Vector2(19.9, 27.2), Vector2(28.1, 27.2), Vector2(24, 32)], Color("ef4444"))
		"recipe":
			_poly([Vector2(8, 24), Vector2(40, 24), Vector2(36, 34), Vector2(30, 39), Vector2(18, 39), Vector2(12, 34)], Color("dc2626"))
			_poly([Vector2(11, 24), Vector2(15, 18), Vector2(24, 16), Vector2(33, 18), Vector2(37, 24)], Color("fafaf5"))
			_poly([Vector2(16, 23), Vector2(19, 17), Vector2(28, 17), Vector2(31, 23)], Color("8b4a1f"))
			_line(Vector2(13, 29), Vector2(35, 29), Color("fecaca"), 1.2)
			for x: float in [19.0, 25.0, 31.0]:
				draw_polyline(PackedVector2Array([Vector2(x, 13), Vector2(x - 1.6, 10.6), Vector2(x + 1.2, 8.4), Vector2(x, 6)]), _c(Color(1, 1, 1, 0.6)), 1.2, true)
		"ball":
			_dot(Vector2(24, 24), 14, Color("f5f1e6"))
			for s: float in [-1.0, 1.0]:
				var mid := Vector2(24 + s * 17, 24)
				var from := PI if s > 0 else 0.0
				draw_arc(mid, 11, from - 0.85, from + 0.85, 20, _c(Color("dc2626")), 1.1, true)
				for i in 5:
					var a := from - 0.68 + 0.34 * i
					_line(mid + Vector2.from_angle(a) * 9.4, mid + Vector2.from_angle(a) * 12.6, Color("dc2626"), 1.0)
		"radio":
			_line(Vector2(32, 16), Vector2(38, 6), Color("cbd5e1"), 1.4)
			_poly([Vector2(8, 16), Vector2(40, 16), Vector2(40, 38), Vector2(8, 38)], Color("9a5b2e"))
			_dot(Vector2(17.5, 27), 7, Color("4a2a14"))
			_dot(Vector2(17.5, 27), 4.6, Color("7c4a25"))
			_poly([Vector2(28, 20), Vector2(37, 20), Vector2(37, 25), Vector2(28, 25)], Color("fde68a"))
			_line(Vector2(33.6, 20), Vector2(33.6, 25), Color("dc2626"), 1.0)
			_dot(Vector2(30, 32), 2.4, Color("e2e8f0"))
			_dot(Vector2(36, 32), 2.4, Color("e2e8f0"))
	draw_set_transform(Vector2.ZERO)
	if not owned:
		draw_string(get_theme_default_font(), Vector2(0, 31 * k), "？", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(20 * k), Color(1, 1, 1, 0.55))
