extends RefCounted
## 修煉場的圖：全部用程式畫的水墨山水和小人，沒有外部素材。座標是小遊戲的單位座標。

const INK := Color("1b2333")
const SKIN := Color("f2c9a1")
const CAP := Color("1d4ed8")
const ROBE := Color("f4f1e8")


## 上下漸層。
static func sky(c: CanvasItem, w: float, h: float, top: Color, bottom: Color) -> void:
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([top, top, bottom, bottom]))


## 一層連綿的山，base 是平均高度，amp 是起伏。
static func ridge(c: CanvasItem, w: float, h: float, base: float, amp: float, color: Color, p_seed: int) -> void:
	var top := PackedVector2Array()
	var n := 48
	for i in n + 1:
		var x := w * i / n
		var u := x / 130.0 + p_seed * 7.3
		var y := base - amp * (absf(sin(u)) * 0.6 + absf(sin(u * 0.43 + 1.7)) * 0.8 + sin(u * 3.1) * 0.08)
		top.append(Vector2(x, y))
	for i in n:
		c.draw_colored_polygon(PackedVector2Array([top[i], top[i + 1], Vector2(top[i + 1].x, h), Vector2(top[i].x, h)]), color)


static func sun(c: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	for i in 4:
		c.draw_circle(at, r * (1.0 + 0.35 * (3 - i)), Color(color, 0.07 if i < 3 else 1.0))


static func cloud(c: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	var under := Color(color.darkened(0.16), color.a)
	ellipse(c, at + Vector2(2, 12) * s, Vector2(58, 9) * s, Color(under, color.a * 0.5))
	for b: Array in [[-36, 6, 20, 12], [-10, 0, 27, 19], [20, 3, 24, 16], [42, 9, 16, 9]]:
		ellipse(c, at + Vector2(b[0], b[1] + 4) * s, Vector2(b[2], b[3]) * s, under)
	for b: Array in [[-37, 3, 18, 10], [-12, -5, 24, 17], [18, -1, 21, 13], [41, 7, 13, 7]]:
		ellipse(c, at + Vector2(b[0], b[1]) * s, Vector2(b[2], b[3]) * s, color)
	ellipse(c, at + Vector2(-15, -11) * s, Vector2(15, 8) * s, Color(color.lightened(0.30), color.a))


## 一塊石頭：墨線、底色、受光的上緣、裂縫、青苔。只給背景用，畫一次就好。
static func rock(c: CanvasItem, at: Vector2, r: Vector2, color: Color, p_seed: int, moss := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var rim := PackedVector2Array()
	for i in 11:
		rim.append(Vector2.from_angle(TAU * i / 11.0 + rng.randf_range(-0.16, 0.16)) * rng.randf_range(0.82, 1.06))
	for part: Array in [[1.0, Vector2.ZERO, color.darkened(0.55)], [0.94, Vector2.ZERO, color.darkened(0.16)], [0.74, Vector2(-0.08, -0.15), color], [0.46, Vector2(-0.16, -0.32), color.lightened(0.13)]]:
		var pts := PackedVector2Array()
		for p in rim:
			pts.append(at + (p * float(part[0]) + (part[1] as Vector2)) * r)
		c.draw_colored_polygon(pts, part[2])
	for i in 3:
		var p := at + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3)) * r
		c.draw_polyline(PackedVector2Array([p, p + Vector2(rng.randf_range(-0.14, 0.14), 0.18) * r, p + Vector2(rng.randf_range(-0.2, 0.2), 0.42) * r]), Color(color.darkened(0.5), 0.7), 1.6)
	if moss > 0.0:
		for i in 7:
			ellipse(c, at + Vector2(lerpf(-0.62, 0.62, i / 6.0), -0.74 + absf(i - 3) * 0.07) * r, Vector2(0.17, 0.10) * r, Color(Color("6f9a5a").darkened(rng.randf() * 0.25), moss))


## 一片木頭：漸層加木紋。
static func wood(c: CanvasItem, box: Rect2, color: Color, p_seed: int, along_x := true) -> void:
	var a := color.lightened(0.07)
	var b := color.darkened(0.14)
	c.draw_polygon(PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]),
		PackedColorArray([a, a, b, b] if along_x else [a, b, b, a]))
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var across := box.size.y if along_x else box.size.x
	var length := box.size.x if along_x else box.size.y
	for i in maxi(2, int(across / 7.0)):
		var v := rng.randf_range(0.06, 0.94) * across
		var from := rng.randf_range(0.0, 0.6) * length
		var to := minf(from + rng.randf_range(0.2, 0.7) * length, length)
		var pts := PackedVector2Array()
		for n in 7:
			var u := lerpf(from, to, n / 6.0)
			var o := clampf(v + sin(u * 0.03 + i) * 1.8, 1.0, across - 1.0)
			pts.append(box.position + (Vector2(u, o) if along_x else Vector2(o, u)))
		c.draw_polyline(pts, Color(color.darkened(0.42) if i % 3 else color.lightened(0.25), 0.32), rng.randf_range(1.0, 2.2))


## 紙燈籠：竹骨、上下蓋、流蘇和暈光。
static func lantern(c: CanvasItem, at: Vector2, r: float, color: Color, fade := 1.0) -> void:
	for i in 3:
		c.draw_circle(at, r * (2.3 - i * 0.4), Color(1.0, 0.72, 0.30, 0.055 * fade))
	ellipse(c, at, Vector2(r * 1.07, r * 0.92), Color(INK, fade))
	ellipse(c, at, Vector2(r, r * 0.85), Color(color.darkened(0.18), fade))
	ellipse(c, at + Vector2(0, r * 0.05), Vector2(r * 0.70, r * 0.78), Color(color, fade))
	ellipse(c, at + Vector2(0, r * 0.12), Vector2(r * 0.36, r * 0.56), Color(1.0, 0.72, 0.36, 0.85 * fade))
	for i in 3:
		var y := (i - 1) * r * 0.40
		var half := r * sqrt(1.0 - pow(y / (r * 0.85), 2.0)) * 0.97
		c.draw_line(at + Vector2(-half, y), at + Vector2(half, y), Color(color.darkened(0.45), 0.55 * fade), 1.5)
	for y: float in [-0.92, 0.80]:
		c.draw_rect(Rect2(at + Vector2(-r * 0.42, r * y), Vector2(r * 0.84, r * 0.18)), Color(Color("d4a017"), fade))
	for i in 3:
		c.draw_line(at + Vector2((i - 1) * r * 0.16, r), at + Vector2((i - 1) * r * 0.22, r * 1.45), Color(Color("d4a017"), fade), 2)


## 水墨松樹：彎的樹幹，一團一團的松針，上面亮、下面暗。
static func pine(c: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	var bark := Color("4a3728")
	c.draw_polyline(PackedVector2Array([at, at + Vector2(-3, -30) * s, at + Vector2(4, -62) * s, at + Vector2(0, -100) * s]), bark, 7 * s)
	c.draw_line(at + Vector2(-2, -36) * s, at + Vector2(-24, -48) * s, bark, 4 * s)
	c.draw_line(at + Vector2(3, -58) * s, at + Vector2(25, -68) * s, bark, 4 * s)
	var needles := PackedVector2Array()
	for b: Array in [[-24, -46, 25, 11], [26, -66, 24, 11], [-14, -80, 25, 12], [6, -102, 21, 12]]:
		var mid := at + Vector2(b[0], b[1]) * s
		var r := Vector2(b[2], b[3]) * s
		ellipse(c, mid + Vector2(0, 4) * s, r * Vector2(1.04, 1.0), color.darkened(0.38))
		ellipse(c, mid, r, color)
		ellipse(c, mid + Vector2(-2, -4) * s, r * Vector2(0.74, 0.56), color.lightened(0.16))
		for i in 7:      # 邊緣的松針
			var x := lerpf(-0.95, 0.95, i / 6.0)
			var p := mid + Vector2(x * r.x, -sqrt(1.0 - x * x) * r.y)
			needles.append_array([p, p + Vector2(x * 5.0, -6.0) * s])
	c.draw_multiline(needles, color.darkened(0.12), 2 * s)


static func ellipse(c: CanvasItem, at: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		pts.append(at + Vector2.from_angle(TAU * i / 20.0) * r)
	c.draw_colored_polygon(pts, color)


static func limb(c: CanvasItem, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	c.draw_line(from, to, color, width)
	c.draw_circle(from, width * 0.5, color)
	c.draw_circle(to, width * 0.5, color)


## 戴球帽、穿練功服的小人。at 是腳底，s = 1 時高約 96。
## hands：兩隻手的位置（相對於腳底）；feet：兩隻腳；face：1 朝右、-1 朝左；mood：0 平常、1 開心、-1 痛。
## 每個部分先畫大一圈的墨線再上色，所以有描邊。
static func hero(c: CanvasItem, at: Vector2, s: float, hands: Array, feet: Array, face := 1.0, mood := 0, lean := 0.0, sit := false, bun := Color.TRANSPARENT) -> void:
	var hip := at + Vector2(0, -14 if sit else -28) * s
	var neck := hip + Vector2(lean, -30) * s
	var shade := ROBE.darkened(0.17)
	var line := 2.2 * s
	if sit:
		ellipse(c, at + Vector2(0, -8) * s, Vector2(32, 13) * s, INK)
		ellipse(c, at + Vector2(0, -8) * s, Vector2(30, 11) * s, ROBE.darkened(0.10))
		c.draw_arc(at + Vector2(-9, -8) * s, 13 * s, 0.2, 1.7, 8, shade.darkened(0.2), 1.6 * s)
		c.draw_arc(at + Vector2(9, -8) * s, 13 * s, PI - 1.7, PI - 0.2, 8, shade.darkened(0.2), 1.6 * s)
	else:
		for f: Vector2 in feet:
			var foot := at + f * s
			limb(c, hip, foot + Vector2(0, -3) * s, 10 * s + line * 2, INK)
			ellipse(c, foot + Vector2(3 * face, -1) * s, Vector2(10, 7) * s, INK)
		for i in feet.size():
			var foot: Vector2 = at + (feet[i] as Vector2) * s
			limb(c, hip, foot + Vector2(0, -3) * s, 10 * s, ROBE.darkened(0.20 if i == 0 else 0.08))
			c.draw_line(foot + Vector2(-5, -8) * s, foot + Vector2(5, -8) * s, Color("3b4252"), 5 * s)      # 綁腿
			ellipse(c, foot + Vector2(3 * face, -1) * s, Vector2(8, 5) * s, Color("323c52"))
			c.draw_line(foot + Vector2(-3, 2.6) * s, foot + Vector2(9 * face, 2.6) * s, Color("d6d3c8"), 1.8 * s)
	_sleeve(c, neck + Vector2(clampf(hands[0].x, -8.0, 8.0), 5) * s, at + (hands[0] as Vector2) * s, s, ROBE.darkened(0.14))
	# 腰帶尾巴跟著身體的傾斜飄
	for i in 2:
		c.draw_polyline(PackedVector2Array([hip + Vector2(-9 * face, 0) * s, hip + Vector2(-(16 + i * 3) * face - lean * 0.6, 7 + i * 4) * s, hip + Vector2(-(20 + i * 6) * face - lean, 15 + i * 2) * s]), Color("991b1b"), 3.4 * s)
	var body := PackedVector2Array([neck + Vector2(-11, 0) * s, neck + Vector2(11, 0) * s, hip + Vector2(14, 6) * s, hip + Vector2(-14, 6) * s])
	c.draw_colored_polygon(PackedVector2Array([neck + Vector2(-13, -2) * s, neck + Vector2(13, -2) * s, hip + Vector2(16.5, 8) * s, hip + Vector2(-16.5, 8) * s]), INK)
	c.draw_colored_polygon(body, ROBE)
	c.draw_colored_polygon(PackedVector2Array([neck + Vector2(-11, 0) * s, neck + Vector2(-5 * face - 3, 0) * s, hip + Vector2(-5, 6) * s, hip + Vector2(-14, 6) * s]) if face > 0 else
		PackedVector2Array([neck + Vector2(11, 0) * s, neck + Vector2(5, 0) * s, hip + Vector2(5, 6) * s, hip + Vector2(14, 6) * s]), shade)
	# 交叉的衣領
	c.draw_line(neck + Vector2(-7, 0) * s, hip + Vector2(5, -5) * s, Color("1e3a8a"), 3 * s)
	c.draw_line(neck + Vector2(7, 0) * s, neck + Vector2(0, 11) * s, Color("1e3a8a"), 3 * s)
	c.draw_line(hip + Vector2(-13.5, -1) * s, hip + Vector2(13.5, -1) * s, Color("b91c1c"), 6 * s)
	c.draw_line(hip + Vector2(-13.5, -2.6) * s, hip + Vector2(13.5, -2.6) * s, Color("ef4444"), 1.6 * s)
	c.draw_circle(hip + Vector2(4 * face, -1) * s, 3.6 * s, Color("7f1d1d"))
	var head := neck + Vector2(2 * face, -17) * s
	c.draw_circle(head, 19 * s + line, INK)
	c.draw_circle(head, 19 * s, SKIN)
	ellipse(c, head + Vector2(-7 * face, 3) * s, Vector2(11, 14) * s, Color("e3ae83"))                # 後腦側的陰影
	ellipse(c, head + Vector2(3 * face, 2) * s, Vector2(14.5, 15.5) * s, SKIN)
	c.draw_colored_polygon(PackedVector2Array([head + Vector2(-19 * face, -4) * s, head + Vector2(-9 * face, -4) * s, head + Vector2(-11 * face, 5) * s, head + Vector2(-17 * face, 9) * s]), Color("2b1d14"))   # 鬢角
	c.draw_circle(head + Vector2(-10 * face, 4) * s, 4.4 * s, INK)
	c.draw_circle(head + Vector2(-10 * face, 4) * s, 3.2 * s, SKIN.darkened(0.06))
	# 臉
	var ex := 6.0 * face
	for e: float in [ex - 7.5, ex + 7.5]:
		ellipse(c, head + Vector2(e, 7) * s, Vector2(3.4, 2.1) * s, Color("ef8a72", 0.55 if mood >= 0 else 0.8))
	if mood < 0:
		for e: float in [ex - 5, ex + 5]:
			c.draw_line(head + Vector2(e - 2.5, -1) * s, head + Vector2(e + 2.5, 4) * s, INK, 2 * s)
			c.draw_line(head + Vector2(e + 2.5, -1) * s, head + Vector2(e - 2.5, 4) * s, INK, 2 * s)
		c.draw_arc(head + Vector2(ex, 12) * s, 3.4 * s, PI + 0.2, TAU - 0.2, 8, Color("9f1239"), 2 * s)
	elif sit:
		for e: float in [ex - 5, ex + 5]:
			c.draw_arc(head + Vector2(e, 0) * s, 3.2 * s, 0.2, PI - 0.2, 6, INK, 2 * s)
	else:
		for e: float in [ex - 5, ex + 5]:
			ellipse(c, head + Vector2(e, 1) * s, Vector2(2.5, 3.5) * s, INK)
			c.draw_circle(head + Vector2(e + 0.9, -0.4) * s, 1.0 * s, Color.WHITE)
	if mood > 0:
		c.draw_arc(head + Vector2(ex, 6) * s, 4 * s, 0.1, PI - 0.1, 8, Color("9f1239"), 2.4 * s)
	elif mood == 0 and not sit:
		c.draw_line(head + Vector2(ex - 2, 9) * s, head + Vector2(ex + 2, 9) * s, Color("9f4a3a"), 1.6 * s)
	if bun.a > 0.0:      # 不戴帽子，梳髮髻
		c.draw_circle(head + Vector2(-3 * face, -25) * s, 8.5 * s + line, INK)
		c.draw_circle(head + Vector2(-3 * face, -25) * s, 8.5 * s, bun)
		c.draw_colored_polygon(_dome(head + Vector2(0, -3) * s, 20 * s + line), INK)
		c.draw_colored_polygon(_dome(head + Vector2(0, -3) * s, 20 * s), bun)
		c.draw_arc(head + Vector2(0, -3) * s, 14 * s, PI + 0.5, PI + 1.3, 8, bun.lightened(0.35), 3 * s)
		c.draw_line(head + Vector2(-9 * face, -19) * s, head + Vector2(4 * face, -21) * s, Color("dc2626"), 3 * s)
	else:
		_cap(c, head, s, face)
	_sleeve(c, neck + Vector2(clampf(hands[1].x, -8.0, 8.0), 5) * s, at + (hands[1] as Vector2) * s, s, ROBE.darkened(0.04))


static func _cap(c: CanvasItem, head: Vector2, s: float, face: float) -> void:
	var line := 2.2 * s
	# 球帽：帽身、反光、隊徽、帽簷
	c.draw_colored_polygon(_dome(head + Vector2(0, -3) * s, 20 * s + line), INK)
	c.draw_line(head + Vector2(2 * face, -4) * s, head + Vector2(31 * face, -2) * s, INK, 5 * s + line * 1.6)
	c.draw_colored_polygon(_dome(head + Vector2(0, -3) * s, 20 * s), CAP)
	c.draw_arc(head + Vector2(0, -3) * s, 15.5 * s, PI + 0.55, PI + 1.25, 8, CAP.lightened(0.42), 3 * s)
	c.draw_arc(head + Vector2(-2 * face, -3) * s, 19 * s, -PI * 0.5, -PI * 0.5 + 1.2 * face, 8, CAP.darkened(0.25), 1.4 * s)
	c.draw_circle(head + Vector2(8 * face, -13) * s, 4.2 * s, Color("fbbf24"))
	c.draw_circle(head + Vector2(8 * face, -13) * s, 2.2 * s, CAP)
	c.draw_circle(head + Vector2(0, -23.5) * s, 2.2 * s, CAP.darkened(0.3))
	c.draw_line(head + Vector2(3 * face, -4) * s, head + Vector2(29 * face, -2) * s, CAP.darkened(0.28), 5 * s)
	c.draw_line(head + Vector2(4 * face, -5.4) * s, head + Vector2(28 * face, -3.4) * s, CAP.lightened(0.15), 1.6 * s)


static func _dome(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		pts.append(at + Vector2.from_angle(PI + PI * i / 16.0) * r)
	return pts


## 寬袖子和手，袖口比肩膀寬。
static func _sleeve(c: CanvasItem, from: Vector2, hand: Vector2, s: float, color: Color) -> void:
	var dir := (hand - from).normalized()
	var side := dir.orthogonal()
	var cuff := hand - dir * 5.0 * s
	var line := 2.0 * s
	c.draw_circle(from, 5 * s + line, INK)
	c.draw_colored_polygon(PackedVector2Array([from + side * (4 * s + line), from - side * (4 * s + line), cuff - side * (7 * s + line) + dir * line, cuff + side * (7 * s + line) + dir * line]), INK)
	c.draw_circle(hand, 5.5 * s + line, INK)
	c.draw_circle(hand, 5.5 * s, SKIN)
	c.draw_circle(from, 5 * s, color)
	c.draw_colored_polygon(PackedVector2Array([from + side * 4 * s, from - side * 4 * s, cuff - side * 7 * s, cuff + side * 7 * s]), color)
	c.draw_line(cuff - side * 6.5 * s, cuff + side * 6.5 * s, Color("1e3a8a"), 2.6 * s)


## 跑步時的手腳位置，phase 是步伐（弧度）。
static func run_pose(phase: float) -> Array:
	var a := sin(phase)
	return [[Vector2(-20 * a, -40), Vector2(20 * a, -42)],
		[Vector2(24 * a, -maxf(0.0, cos(phase)) * 14.0), Vector2(-24 * a, -maxf(0.0, -cos(phase)) * 14.0)]]


## 白鬍子老人，robe 是衣服顏色。at 是腳底，s = 1 時高約 80。
static func master(c: CanvasItem, at: Vector2, s: float, step := 0.0, robe := Color("6d3fc4"), staff := true) -> void:
	var skirt := PackedVector2Array([at + Vector2(-20, 0) * s, at + Vector2(-13, -44) * s, at + Vector2(13, -44) * s, at + Vector2(20, 0) * s])
	if staff:
		var top := at + Vector2(20 + sin(step) * 3, -64) * s
		c.draw_line(at + Vector2(24, 0) * s, top, INK, 6 * s)
		c.draw_line(at + Vector2(24, 0) * s, top, Color("8a6238"), 3.4 * s)
		c.draw_circle(top, 4 * s, INK)
		c.draw_circle(top, 2.8 * s, Color("a97b4a"))
	c.draw_colored_polygon(skirt, robe)
	c.draw_colored_polygon(PackedVector2Array([skirt[0], skirt[1], at + Vector2(-5, -44) * s, at + Vector2(-9, 0) * s]), robe.darkened(0.25))
	skirt.append(skirt[0])
	c.draw_polyline(skirt, INK, 2.2 * s)
	c.draw_line(at + Vector2(-15, -24) * s, at + Vector2(15, -24) * s, Color("e0a526"), 4 * s)
	limb(c, at + Vector2(6, -37) * s, at + Vector2(20, -34) * s, 11 * s, INK)
	limb(c, at + Vector2(6, -37) * s, at + Vector2(18, -34) * s, 8 * s, robe.lightened(0.10))
	c.draw_circle(at + Vector2(21, -34) * s, 4 * s, SKIN)
	var head := at + Vector2(0, -56) * s
	c.draw_circle(head + Vector2(0, -17) * s, 7.6 * s, INK)
	c.draw_circle(head + Vector2(0, -17) * s, 6 * s, Color("f4f2ee"))
	c.draw_circle(head, 16.8 * s, INK)
	c.draw_circle(head, 15 * s, SKIN)
	c.draw_colored_polygon(_dome(head + Vector2(0, -5) * s, 14.6 * s), Color("f4f2ee"))
	var beard := PackedVector2Array([head + Vector2(-12, 3) * s, head + Vector2(0, 6) * s, head + Vector2(12, 3) * s, head + Vector2(7, 21) * s, head + Vector2(sin(step * 0.5) * 2, 34) * s, head + Vector2(-7, 21) * s])
	c.draw_colored_polygon(beard, Color("f4f2ee"))
	beard.append(beard[0])
	c.draw_polyline(beard, INK, 1.8 * s)
	for e: float in [-5.0, 5.0]:
		c.draw_line(head + Vector2(e - 3, -4) * s, head + Vector2(e + 3, -4) * s, Color("d6d3dc"), 3 * s)
		c.draw_circle(head + Vector2(e, 0) * s, 1.9 * s, INK)
	for e: float in [-1.0, 1.0]:
		ellipse(c, head + Vector2(e * 9, 3) * s, Vector2(2.6, 1.7) * s, Color("ef8a72", 0.5))


static func cat(c: CanvasItem, at: Vector2, s: float, clock: float) -> void:
	var fur := Color("f0a13a")
	var stripe := Color("b86a14")
	var wag := sin(clock * 5.0) * 0.4
	c.draw_arc(at + Vector2(20, -10) * s, 14 * s, -PI * 0.5 + wag, PI * 0.5, 12, INK, 9 * s)
	c.draw_arc(at + Vector2(20, -10) * s, 14 * s, -PI * 0.5 + wag, PI * 0.5, 12, fur, 6 * s)
	ellipse(c, at + Vector2(0, -14) * s, Vector2(22, 17) * s, INK)
	ellipse(c, at + Vector2(0, -14) * s, Vector2(20, 15) * s, fur)
	ellipse(c, at + Vector2(-6, -9) * s, Vector2(10, 9) * s, Color("fdeccb"))
	for i in 3:
		c.draw_line(at + Vector2(5 + i * 5, -27 + i * 2) * s, at + Vector2(7 + i * 4, -19 + i * 2) * s, stripe, 2.4 * s)
	for x: float in [-12.0, -2.0]:
		ellipse(c, at + Vector2(x, -1) * s, Vector2(6, 4) * s, INK)
		ellipse(c, at + Vector2(x, -1.4) * s, Vector2(4.6, 2.8) * s, Color("fdeccb"))
	var head := at + Vector2(-6, -36) * s
	for e: float in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(e * 16, -3) * s, head + Vector2(e * 14, -25) * s, head + Vector2(e * 1, -12) * s]), INK)
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(e * 14, -4) * s, head + Vector2(e * 12, -21) * s, head + Vector2(e * 3, -12) * s]), fur)
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(e * 12, -9) * s, head + Vector2(e * 11, -17) * s, head + Vector2(e * 6, -12) * s]), Color("f7b6a4"))
	c.draw_circle(head, 16.8 * s, INK)
	c.draw_circle(head, 15 * s, fur)
	ellipse(c, head + Vector2(0, 5) * s, Vector2(9, 6.5) * s, Color("fdeccb"))
	for i in 3:
		c.draw_line(head + Vector2(-4 + i * 4, -14) * s, head + Vector2(-3 + i * 3, -8) * s, stripe, 2 * s)
	for e: float in [-5.5, 5.5]:
		ellipse(c, head + Vector2(e, -1) * s, Vector2(2.6, 3.2) * s, INK)
		c.draw_circle(head + Vector2(e + 0.8, -2.2) * s, 0.9 * s, Color.WHITE)
		c.draw_line(head + Vector2(e * 1.4, 4) * s, head + Vector2(e * 3.8, 3) * s, INK, 1 * s)
		c.draw_line(head + Vector2(e * 1.4, 6) * s, head + Vector2(e * 3.7, 8) * s, INK, 1 * s)
	c.draw_circle(head + Vector2(0, 3) * s, 1.9 * s, Color("9f1239"))
