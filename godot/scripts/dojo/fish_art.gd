extends RefCounted
## 靈池 16 種魚的圖。頭朝左，s = 1 時大約 100 × 60。沒釣過的只畫剪影。
## 魚身用上緣、下緣兩條輪廓線描述，內插成平滑的曲線後從背到肚子漸層上色，再補花紋、鰭和眼睛。

const Art := preload("res://scripts/dojo/dojo_art.gd")
const SHADOW := Color("3b4b60")
const STEPS := 20

## 魚身的輪廓：從嘴到尾柄平均分佈的 [上緣高度, 下緣高度]，x 從 -40 到 30。
const BODIES := {
	"bunt": [[2, 3], [13, 9], [14, 11], [11, 9], [8, 6], [5, 4]],
	"walk": [[2, 3], [13, 10], [18, 14], [17, 14], [11, 9], [5, 5]],
	"seam": [[1, 2], [9, 8], [13, 11], [12, 10], [7, 6], [2, 2]],
	"fork": [[1, 4], [10, 10], [15, 13], [14, 12], [9, 8], [4, 4]],
	"steal": [[1, 2], [9, 8], [11, 9], [10, 8], [6, 5], [3, 3]],
	"homer": [[2, 4], [19, 11], [24, 16], [20, 15], [11, 9], [4, 4]],
	"tuna": [[1, 2], [13, 11], [19, 16], [16, 14], [8, 7], [2, 2]],
	"knuckle": [[1, 1], [14, 12], [25, 23], [27, 25], [19, 17], [5, 5]],
	"foul": [[4, 6], [21, 20], [27, 26], [25, 24], [14, 13], [4, 4]],
	"sinker": [[6, 7], [15, 13], [15, 13], [11, 9], [7, 6], [3, 3]],
}


static func paint(c: CanvasItem, at: Vector2, s: float, f: Dictionary, known := true) -> void:
	c.draw_set_transform_matrix(_transform(c) * Transform2D(0.0, Vector2(s, s), 0.0, at))
	var id: String = f["id"]
	var col: Color = f["color"] if known else SHADOW
	match id:
		"curve", "glove":
			_shrimp(c, col, known, id == "glove")
		"slider":
			_eel(c, col, known, false)
		"dragon":
			_eel(c, col, known, true)
		"sac":
			_octopus(c, col, known)
		"flounder":
			_flounder(c, col, known)
		_:
			_fish(c, id, col, known)
	c.draw_set_transform_matrix(_transform(c))


## 小遊戲裡畫面已經放大過，要疊在原本的縮放上。
static func _transform(c: CanvasItem) -> Transform2D:
	var k: Variant = c.get("k")
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) if k is float else Transform2D.IDENTITY


## 填色加墨線。
static func _shape(c: CanvasItem, points: PackedVector2Array, color: Color, known := true) -> void:
	c.draw_colored_polygon(points, color)
	if known:
		var line := points.duplicate()
		line.append(points[0])
		c.draw_polyline(line, Art.INK, 1.8)


static func _rays(c: CanvasItem, from: Vector2, tips: PackedVector2Array, color: Color) -> void:
	for tip in tips:
		c.draw_line(from.lerp(tip, 0.25), from.lerp(tip, 0.88), color, 1.2)


static func _eye(c: CanvasItem, at: Vector2, r: float, known: bool) -> void:
	if not known:
		return
	c.draw_circle(at, r + 1.3, Art.INK)
	c.draw_circle(at, r, Color("fdf6e0"))
	c.draw_circle(at + Vector2(-r * 0.15, 0), r * 0.62, Color("10151f"))
	c.draw_circle(at + Vector2(-r * 0.35, -r * 0.35), r * 0.24, Color.WHITE)


## 輪廓在 u（0 嘴、1 尾）的 [上, 下]。
static func _profile(body: Array, u: float) -> Vector2:
	var x := clampf(u, 0.0, 1.0) * (body.size() - 1)
	var i := mini(int(x), body.size() - 2)
	var at := func(n: int, side: int) -> float: return float(body[clampi(n, 0, body.size() - 1)][side])
	var f := x - i
	return Vector2(cubic_interpolate(at.call(i, 0), at.call(i + 1, 0), at.call(i - 1, 0), at.call(i + 2, 0), f),
		cubic_interpolate(at.call(i, 1), at.call(i + 1, 1), at.call(i - 1, 1), at.call(i + 2, 1), f))


static func _fish(c: CanvasItem, id: String, col: Color, known: bool) -> void:
	var body: Array = BODIES[id]
	var dark := col.darkened(0.30) if known else col
	var fin := col.darkened(0.12) if known else col
	var pale := col.lerp(Color("fff6e6"), 0.75) if known else col
	# 尾巴
	var tail: PackedVector2Array
	match id:
		"tuna", "seam":
			tail = PackedVector2Array([Vector2(28, 0), Vector2(37, -10), Vector2(49, -25), Vector2(43, 0), Vector2(49, 25), Vector2(37, 10)])
		"fork", "steal":
			tail = PackedVector2Array([Vector2(28, -3), Vector2(50, -21), Vector2(40, 0), Vector2(50, 23), Vector2(28, 3)])
		"knuckle", "foul":
			tail = PackedVector2Array([Vector2(28, -4), Vector2(44, -12), Vector2(47, 0), Vector2(44, 12), Vector2(28, 4)])
		"sinker", "bunt":
			tail = PackedVector2Array([Vector2(28, -4), Vector2(43, -13), Vector2(49, -5), Vector2(49, 6), Vector2(43, 13), Vector2(28, 4)])
		_:
			tail = PackedVector2Array([Vector2(28, -4), Vector2(49, -19), Vector2(45, -3), Vector2(50, 18), Vector2(28, 4)])
	_shape(c, tail, fin, known)
	if known:
		_rays(c, Vector2(28, 0), tail.slice(1, tail.size() - 1), dark)
	# 背鰭和腹鰭，露出來的部分在魚身後面
	var backs: Array = {
		"bunt": [[-14, -9, 6, -9, -10, -21, 4, -17]], "walk": [[-14, -13, 18, -10, -8, -28, 14, -18]],
		"seam": [[-14, -9, 0, -10, -8, -21, -4, -16], [10, -7, 20, -4, 14, -12, 19, -8]],
		"fork": [[-6, -12, 10, -10, -3, -24, 9, -18]], "steal": [[6, -7, 20, -4, 12, -16, 22, -9]],
		"homer": [[-22, -15, 20, -9, -16, -31, 16, -20]], "tuna": [[-14, -15, 0, -15, -4, -29, -1, -20], [4, -13, 13, -10, 14, -29, 13, -14]],
		"knuckle": [[-10, -22, 26, -10, 12, -33, 30, -22]], "foul": [[14, -13, 25, -8, 22, -23, 29, -15]],
		"sinker": [[-14, -13, -2, -12, -7, -25, 0, -18]],
	}[id]
	for b: Array in backs:
		_shape(c, PackedVector2Array([Vector2(b[0], b[1] + 3), Vector2(b[4], b[5]), Vector2(b[6], b[7]), Vector2(b[2], b[3] + 3)]), fin, known)
		if known:
			_rays(c, Vector2((b[0] + b[2]) * 0.5, (b[1] + b[3]) * 0.5), PackedVector2Array([Vector2(b[4], b[5]), Vector2(b[4], b[5]).lerp(Vector2(b[6], b[7]), 0.5), Vector2(b[6], b[7])]), dark)
	var low := _profile(body, 0.45).y
	_shape(c, PackedVector2Array([Vector2(-10, low - 4), Vector2(2, low + 9), Vector2(8, low + 6), Vector2(3, low - 4)]), fin, known)
	if id == "steal":      # 飛魚的大翅膀
		_shape(c, PackedVector2Array([Vector2(-16, -4), Vector2(2, -34), Vector2(16, -30), Vector2(22, -20), Vector2(4, 0)]), col.lightened(0.45) if known else col, known)
		if known:
			_rays(c, Vector2(-10, -2), PackedVector2Array([Vector2(2, -34), Vector2(10, -32), Vector2(16, -30), Vector2(22, -20)]), dark)
	if id == "foul" and known:      # 刺
		for i in 18:
			var u := 0.06 + (i / 2) / 9.0 * 0.84
			var p := _profile(body, u)
			var x := lerpf(-40, 30, u)
			var y := -p.x if i % 2 else p.y
			c.draw_line(Vector2(x, y * 0.95), Vector2(x * 1.10, y * 1.22), Art.INK, 2)
	# 魚身：背深、中間原色、肚子淺
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in STEPS + 1:
		var u := i / float(STEPS)
		var p := _profile(body, u)
		top.append(Vector2(lerpf(-40, 30, u), -p.x))
		bottom.append(Vector2(lerpf(-40, 30, u), p.y))
	for row: Array in [[0.0, 0.45, dark if known else col, col], [0.45, 0.72, col, col.lerp(pale, 0.55)], [0.72, 1.0, col.lerp(pale, 0.55), pale]]:
		for i in STEPS:
			c.draw_primitive(PackedVector2Array([top[i].lerp(bottom[i], row[0]), top[i + 1].lerp(bottom[i + 1], row[0]), top[i + 1].lerp(bottom[i + 1], row[1]), top[i].lerp(bottom[i], row[1])]),
				PackedColorArray([row[2], row[2], row[3], row[3]]), PackedVector2Array())
	if not known:
		return
	_pattern(c, id, body, col, dark)
	var line := top.duplicate()
	for i in STEPS + 1:
		line.append(bottom[STEPS - i])
	line.append(top[0])
	c.draw_polyline(line, Art.INK, 2.0)
	# 鰓、胸鰭、嘴、眼睛
	c.draw_arc(Vector2(-27, 0), 9, -0.95, 0.95, 10, dark, 1.8)
	if id != "foul":
		_shape(c, PackedVector2Array([Vector2(-13, 2), Vector2(1, 0), Vector2(4, 7), Vector2(-5, 9)]), fin)
		_rays(c, Vector2(-13, 3), PackedVector2Array([Vector2(1, 0), Vector2(4, 4), Vector2(3, 8)]), dark)
	c.draw_line(Vector2(-39, 1.5), Vector2(-33, 3.5), Art.INK, 1.8)
	if id == "bunt":
		_eye(c, Vector2(-26, -10), 5.0, true)
	else:
		_eye(c, Vector2(-29, -4), 5.0 if id in ["foul", "homer"] else 4.0, true)
	if id in ["walk", "sinker"]:      # 鬍鬚
		var n := 1.0 if id == "walk" else 2.2
		for i in 2 if id == "walk" else 4:
			c.draw_polyline(PackedVector2Array([Vector2(-38, 3 - i * 1.6), Vector2(-42 - i * 2 * n, 7 + (3 - i * 5) * n), Vector2(-39 - i * 5 * n, 12 + (2 - i * 5) * n)]), Art.INK, 1.6)
	c.draw_polyline(PackedVector2Array([Vector2(-20, -_profile(body, 0.3).x * 0.66), Vector2(-6, -_profile(body, 0.5).x * 0.72), Vector2(8, -_profile(body, 0.7).x * 0.66)]), Color(1, 1, 1, 0.42), 2.6)


## 每種魚自己的花紋。
static func _pattern(c: CanvasItem, id: String, body: Array, col: Color, dark: Color) -> void:
	match id:
		"walk", "homer", "fork":      # 鱗片
			for row in 4:
				for i in 7:
					var at := Vector2(-16 + i * 6.5 + row % 2 * 3.2, -9 + row * 5.5)
					var p := _profile(body, (at.x + 40) / 70.0)
					if at.y > -p.x + 4 and at.y < p.y - 5:
						c.draw_arc(at, 3.4, -1.2, 1.2, 6, Color(dark, 0.55), 1.2)
	match id:
		"seam":      # 四條直線
			for i in 4:
				c.draw_polyline(PackedVector2Array([Vector2(-20, -6 + i * 3.6), Vector2(4, -7 + i * 3.8), Vector2(25, -1.6 + i * 1.1)]), Color("f8fafc"), 1.7)
		"bunt", "sinker":
			for i in 9:
				Art.ellipse(c, Vector2(-16 + i * 5.2, -5 + i * 7 % 3 * 3.5), Vector2(2.6, 1.8), Color(dark, 0.7))
		"fork":
			for i in 8:
				c.draw_circle(Vector2(-14 + i * 5, -8 + i % 2 * 3), 1.2, Color("7c2d12"))
			c.draw_line(Vector2(-38, 3), Vector2(-37, -2), Art.INK, 2)      # 鉤狀的下巴
		"homer":
			for i in 7:
				c.draw_circle(Vector2(-14 + i * 6, -11 + i * 5 % 4 * 3), 1.4, Color("bae6fd"))
		"tuna":
			for i in 5:      # 尾巴前的小離鰭
				for e: float in [-1.0, 1.0]:
					var x := 12.0 + i * 4
					var p := _profile(body, (x + 40) / 70.0)
					var y := -p.x if e < 0 else p.y
					c.draw_colored_polygon(PackedVector2Array([Vector2(x - 2, y), Vector2(x + 3, y + e * 4), Vector2(x + 2, y)]), Color("fbbf24"))
		"knuckle":      # 蝴蝶魚的直條和假眼睛
			for b: Array in [[0.14, 0.06, "1f2937"], [0.42, 0.07, "fde68a"], [0.70, 0.08, "fde68a"]]:
				var quad := PackedVector2Array()
				for u: float in [b[0], b[0] + b[1]]:
					quad.append(Vector2(lerpf(-40, 30, u), -_profile(body, u).x))
				for u: float in [b[0] + b[1], b[0]]:
					quad.append(Vector2(lerpf(-40, 30, u), _profile(body, u).y))
				c.draw_colored_polygon(quad, Color(Color(b[2] as String), 0.85))
			c.draw_circle(Vector2(18, -8), 5, Color("fef3c7"))
			c.draw_circle(Vector2(18, -8), 3.2, Color("1f2937"))
		"foul":      # 肚子像一顆棒球，有紅縫線
			c.draw_circle(Vector2(-3, 9), 14.5, Color("fffaf0"))
			for e: float in [-1.0, 1.0]:
				c.draw_arc(Vector2(-3 + e * 17, 9), 11.5, PI * 0.5 + e * PI * 0.5 - 0.75, PI * 0.5 + e * PI * 0.5 + 0.75, 10, Color("dc2626"), 1.7)
			for i in 6:
				c.draw_circle(Vector2(-16 + i * 7, -14 - i % 2 * 5), 2.2, Color("b45309"))
		"steal":
			c.draw_line(Vector2(-22, 0), Vector2(26, 0), Color("f8fafc", 0.8), 2)


## 蝦和龍蝦：一節一節的弧形身體。龍蝦有兩隻像手套的大螯。
static func _shrimp(c: CanvasItem, col: Color, known: bool, claws: bool) -> void:
	var dark := col.darkened(0.3) if known else col
	var spine: Array[Vector2] = []
	for i in 7:
		var a := lerpf(0.05, 2.65, i / 6.0)
		spine.append(Vector2(-cos(a) * 27, 15 - sin(a) * 28))
	var tail := spine[6]
	for i in 3:
		var a := 0.9 + i * 0.55
		_shape(c, PackedVector2Array([tail, tail + Vector2.from_angle(a - 0.24) * 16, tail + Vector2.from_angle(a + 0.24) * 16]), dark, known)
	for i in range(1, 6):      # 腳
		var foot := spine[i].lerp(Vector2(0, 17), 0.62)
		c.draw_line(spine[i].lerp(Vector2(0, 17), 0.2), foot, Art.INK if known else col, 2)
	for i in range(6, -1, -1):
		var r := lerpf(12.5, 7.0, i / 6.0)
		if known:
			c.draw_circle(spine[i], r + 1.8, Art.INK)
		c.draw_circle(spine[i], r, col.darkened(0.10 * (i % 2)) if known else col)
		if known:
			c.draw_arc(spine[i], r * 0.66, PI + 0.5, TAU - 0.5, 8, col.lightened(0.45), 2)
	var head := spine[0]
	for i in 2:      # 觸角
		c.draw_polyline(PackedVector2Array([head + Vector2(-7, -5), head + Vector2(-20, -20 - i * 9), head + Vector2(-14 + i * 10, -36 - i * 3)]), dark, 1.8)
	_shape(c, PackedVector2Array([head + Vector2(-8, -8), head + Vector2(-23, -5), head + Vector2(-9, 0)]), dark, known)
	if claws:
		for e: float in [0.0, 1.0]:
			var palm := head + Vector2(-19 + e * 17, 13 + e * 3)
			c.draw_line(head + Vector2(0, 5), palm, Art.INK if known else col, 5)
			if known:
				Art.ellipse(c, palm, Vector2(13, 10.5), Art.INK)
			Art.ellipse(c, palm, Vector2(11.4, 9), Color("d98e1c") if known else col)
			if known:
				Art.ellipse(c, palm + Vector2(-1, 1), Vector2(6, 4.6), Color("8a5410"))
				for i in 3:
					c.draw_line(palm + Vector2(-9 + i * 4, -8), palm + Vector2(-7 + i * 4, -2), Color("7a4a10"), 1.3)
				c.draw_circle(palm + Vector2(7, -4), 2.2, Color("fff3b0"))
	_eye(c, head + Vector2(-6, -4), 3.8, known)


## 滑球鰻和龍王：沿著波浪的身體，龍王多了鱗、鬃毛、角、鬍鬚和龍珠。
static func _eel(c: CanvasItem, col: Color, known: bool, dragon: bool) -> void:
	var spine := PackedVector2Array()
	var wide := PackedFloat32Array()
	for i in 31:
		var u := i / 30.0
		spine.append(Vector2(lerpf(-38, 47, u), sin(u * (10.5 if dragon else 7.5) + 0.4) * (13.0 if dragon else 8.0) * minf(1.0, 0.35 + u * 1.6) + 1))
		wide.append(lerpf(10.0, 2.0, pow(u, 1.4)))
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 31:
		var side := (spine[mini(i + 1, 30)] - spine[maxi(i - 1, 0)]).normalized().orthogonal()
		top.append(spine[i] + side * wide[i])
		bottom.append(spine[i] - side * wide[i])
	if top[8].y > bottom[8].y:
		var swap := top
		top = bottom
		bottom = swap
	if known:      # 背鰭
		var mane := Color("dc2626") if dragon else col.darkened(0.35)
		for i in range(4, 27, 2 if dragon else 1):
			var up := (top[i] - spine[i]).normalized()
			c.draw_colored_polygon(PackedVector2Array([top[i - 1], top[i] + up * (7.0 if dragon else 3.6), top[i + 1]]), mane)
	var line := top.duplicate()
	for i in 31:
		line.append(bottom[30 - i])
	line.append(top[0])
	if known:
		c.draw_polyline(line, Art.INK, 4.0)
	var pale := col.lerp(Color("fff6e6"), 0.6) if known else col
	for i in 30:
		c.draw_primitive(PackedVector2Array([top[i], top[i + 1], bottom[i + 1], bottom[i]]), PackedColorArray([col.darkened(0.2) if known else col, col.darkened(0.2) if known else col, pale, pale]), PackedVector2Array())
	if known:
		for i in range(4, 27, 2):
			c.draw_arc(spine[i], wide[i] * 0.55, -1.3, 1.3, 6, Color(col.darkened(0.45), 0.6), 1.3)
	var head := spine[0]
	if dragon and known:
		_shape(c, PackedVector2Array([Vector2(43, spine[30].y), Vector2(50, spine[30].y - 12), Vector2(48, spine[30].y - 2), Vector2(52, spine[30].y + 5), Vector2(44, spine[30].y + 9)]), Color("dc2626"))
		for e: float in [0.0, 1.0]:      # 鹿角
			c.draw_polyline(PackedVector2Array([head + Vector2(4 + e * 5, -9), head + Vector2(9 + e * 6, -21), head + Vector2(17 + e * 6, -26)]), Color("fef3c7"), 3)
			c.draw_line(head + Vector2(8 + e * 6, -18), head + Vector2(3 + e * 6, -25), Color("fef3c7"), 2.4)
		for i in 5:
			var a := -0.9 + i * 0.5
			_shape(c, PackedVector2Array([head + Vector2(6, -8 + i * 3), head + Vector2(9, 0) + Vector2.from_angle(a) * 17, head + Vector2(5, -1 + i * 3)]), Color("dc2626"))
	if known:
		Art.ellipse(c, head + Vector2(-2, 0), Vector2(14.5, 11), Art.INK)
	Art.ellipse(c, head + Vector2(-2, 0), Vector2(12.7, 9.3), col)
	if known:
		Art.ellipse(c, head + Vector2(-4, 4), Vector2(9, 4.4), pale)
		c.draw_line(head + Vector2(-13, 2.5), head + Vector2(-3, 4), Art.INK, 1.7)
		if dragon:
			for e: float in [-1.0, 1.0]:
				c.draw_polyline(PackedVector2Array([head + Vector2(-11, 2), head + Vector2(-16, 9 + e * 8), head + Vector2(-9, 15 + e * 11)]), Color("b45309"), 1.8)
			for r: Array in [[10.0, 0.25], [6.5, 1.0]]:
				c.draw_circle(Vector2(-20, 22), r[0], Color(0.75, 0.95, 1.0, r[1]))
			c.draw_circle(Vector2(-22, 20), 2, Color.WHITE)
	_eye(c, head + Vector2(-5, -3), 3.6, known)


## 犧牲打章魚：少一隻腳，頭上綁著必勝頭帶。
static func _octopus(c: CanvasItem, col: Color, known: bool) -> void:
	for i in 7:
		var x := -24.0 + i * 8.0
		var curl := 8.0 if i % 2 else -6.0
		var pts := PackedVector2Array([Vector2(x * 0.6, 2), Vector2(x * 1.1, 14), Vector2(x * 1.45, 23), Vector2(x * 1.5 + curl, 29)])
		if known:
			c.draw_polyline(pts, Art.INK, 9.5)
			c.draw_circle(pts[3], 4.7, Art.INK)
		var tone := col.darkened(0.16 * (i % 2)) if known else col
		c.draw_polyline(pts, tone, 6.5)
		c.draw_circle(pts[3], 3.2, tone)
		if known:
			for n in 3:
				c.draw_circle(pts[n].lerp(pts[n + 1], 0.6) + Vector2(0, 1), 1.3, Color("fecaca"))
	if known:
		Art.ellipse(c, Vector2(0, -9), Vector2(24.5, 22.5), Art.INK)
	Art.ellipse(c, Vector2(0, -9), Vector2(22.5, 20.5), col.darkened(0.12) if known else col)
	if not known:
		return
	Art.ellipse(c, Vector2(-2, -11), Vector2(19, 17), col)
	Art.ellipse(c, Vector2(-9, -20), Vector2(6, 3.4), Color(1, 1, 1, 0.5))
	c.draw_line(Vector2(-22, -14), Vector2(22, -14), Color("f8fafc"), 5)
	c.draw_circle(Vector2(0, -14), 2.6, Color("dc2626"))
	c.draw_polyline(PackedVector2Array([Vector2(21, -14), Vector2(31, -20), Vector2(37, -15)]), Color("f8fafc"), 3)
	for e: float in [-1.0, 1.0]:
		_eye(c, Vector2(e * 8, -4), 4.0, true)
		Art.ellipse(c, Vector2(e * 14, 2), Vector2(3, 1.8), Color("fca5a5"))
	c.draw_circle(Vector2(0, 4), 3.6, Art.INK)
	c.draw_circle(Vector2(0, 4), 2, Color("fca5a5"))


## 比目魚：扁扁一片，邊緣一圈鰭，兩隻眼睛在同一邊。
static func _flounder(c: CanvasItem, col: Color, known: bool) -> void:
	_shape(c, PackedVector2Array([Vector2(28, -4), Vector2(46, -14), Vector2(50, 0), Vector2(46, 14), Vector2(28, 4)]), col.darkened(0.2) if known else col, known)
	var rim := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		rim.append(Vector2(-4 + cos(a) * 37, sin(a) * (27.0 if i % 2 else 23.5) * (1.0 - 0.12 * cos(a))))
	_shape(c, rim, col.darkened(0.2) if known else col, known)
	if known:
		Art.ellipse(c, Vector2(-5, 0), Vector2(33, 19.5), col.darkened(0.45))
	Art.ellipse(c, Vector2(-5, 0), Vector2(31.5, 18), col)
	if not known:
		return
	Art.ellipse(c, Vector2(-8, -4), Vector2(24, 11), col.lightened(0.12))
	for i in 11:
		Art.ellipse(c, Vector2(-12 + i * 37 % 32, -11 + i * 23 % 22), Vector2(3 + i % 3, 2 + i % 2), Color(Color("6b4a2b") if i % 2 else Color("ecd5b0"), 0.65))
	c.draw_polyline(PackedVector2Array([Vector2(-18, 1), Vector2(-6, -3), Vector2(8, 0), Vector2(27, 0)]), Color("6b4a2b"), 1.4)
	_eye(c, Vector2(-26, -7), 4.4, true)
	_eye(c, Vector2(-15, -11), 4.4, true)
	c.draw_polyline(PackedVector2Array([Vector2(-36, 3), Vector2(-30, 6), Vector2(-27, 3)]), Art.INK, 1.8)
