extends Control
## 五項能力的雷達圖。可以疊一個比較對象（灰色虛影）。

const CardRules := preload("res://scripts/cards/card_rules.gd")

var backdrop := false          # 畫半透明底（疊在比賽畫面上時用）
var color := Color("fbbf24")
var font_size := 15
var _names: Array = []
var _stats: Array = []
var _compare: Array = []


func show_stats(names: Array, stats: Array, compare: Array = []) -> void:
	_names = names
	_stats = stats
	_compare = compare
	queue_redraw()


func _point(center: Vector2, radius: float, i: int) -> Vector2:
	return center + Vector2.from_angle(-PI / 2 + TAU * i / 5.0) * radius


func _polygon(center: Vector2, radius: float, stats: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 5:
		pts.append(_point(center, radius * maxf(0.06, float(stats[i]) / CardRules.STAT_MAX), i))
	return pts


func _draw() -> void:
	if _stats.is_empty():
		return
	if backdrop:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.04, 0.07, 0.12, 0.6)
		bg.set_corner_radius_all(10)
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
	var line := font_size * 1.3
	var center := Vector2(size.x * 0.5, size.y * 0.5 + line * 0.35)
	var radius := minf(size.x * 0.5 - font_size * 3.0, (size.y - line * 2.4) * 0.53)
	for ring: float in [1.0, 0.66, 0.33]:
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(_point(center, radius * ring, i % 5))
		draw_polyline(pts, Color(1, 1, 1, 0.28 if ring == 1.0 else 0.14), 1.0, true)
	for i in 5:
		draw_line(center, _point(center, radius, i), Color(1, 1, 1, 0.14), 1.0, true)
	if not _compare.is_empty():
		var old := _polygon(center, radius, _compare)
		draw_colored_polygon(old, Color(0.75, 0.8, 0.9, 0.22))
		old.append(old[0])
		draw_polyline(old, Color(0.8, 0.85, 0.95, 0.7), 1.5, true)
	var shape := _polygon(center, radius, _stats)
	draw_colored_polygon(shape, Color(color, 0.38))
	shape.append(shape[0])
	draw_polyline(shape, color, 2.0, true)
	var font := get_theme_default_font()
	for i in 5:
		var g := CardRules.grade(_stats[i])
		var at := _point(center, radius + font_size * 0.55, i)
		var name_w := font.get_string_size(_names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var value := "%s%d" % [g, roundi(_stats[i])]
		var value_w := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var w := maxf(name_w, value_w)
		# 上、右、下、下、左：文字往外側長
		var x: float = at.x - w * 0.5 if i == 0 else (at.x if i in [1, 2] else at.x - w)
		if i == 0:
			var full := name_w + 4.0 + value_w
			draw_string(font, Vector2(at.x - full * 0.5, at.y - 1), _names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.85, 0.89, 0.95))
			draw_string(font, Vector2(at.x - full * 0.5 + name_w + 4.0, at.y - 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, CardRules.GRADE_COLORS[g])
			continue
		draw_string(font, Vector2(x, at.y + 2), _names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.85, 0.89, 0.95))
		draw_string(font, Vector2(x, at.y + 2 + font_size * 1.1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, CardRules.GRADE_COLORS[g])
