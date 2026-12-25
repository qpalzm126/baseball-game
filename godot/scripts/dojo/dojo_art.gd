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
	for b: Array in [[-34, 4, 18], [-12, -6, 24], [16, -2, 21], [38, 6, 14]]:
		c.draw_circle(at + Vector2(b[0], b[1]) * s, float(b[2]) * s, color)
	c.draw_rect(Rect2(at + Vector2(-46, 4) * s, Vector2(92, 16) * s), color)


static func pine(c: CanvasItem, at: Vector2, s: float, color: Color) -> void:
	c.draw_line(at, at + Vector2(0, -60) * s, Color("4a3728"), 7 * s)
	for i in 3:
		var y := (-28.0 - i * 24.0) * s
		var r := (36.0 - i * 8.0) * s
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, y), at + Vector2(0, y - 38 * s), at + Vector2(r, y)]), color.lightened(i * 0.06))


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
static func hero(c: CanvasItem, at: Vector2, s: float, hands: Array, feet: Array, face := 1.0, mood := 0, lean := 0.0, sit := false) -> void:
	var hip := at + Vector2(0, -14 if sit else -28) * s
	var neck := hip + Vector2(lean, -30) * s
	if sit:
		ellipse(c, at + Vector2(0, -8) * s, Vector2(30, 11) * s, ROBE.darkened(0.12))
	else:
		for f: Vector2 in feet:
			limb(c, hip, at + f * s, 10 * s, ROBE.darkened(0.15))
			ellipse(c, at + (f + Vector2(3 * face, -1)) * s, Vector2(8, 5) * s, INK)
	limb(c, neck + Vector2(0, 5) * s, at + (hands[0] as Vector2) * s, 8 * s, ROBE.darkened(0.12))
	c.draw_circle(at + (hands[0] as Vector2) * s, 5.5 * s, SKIN)
	c.draw_colored_polygon(PackedVector2Array([neck + Vector2(-11, 0) * s, neck + Vector2(11, 0) * s, hip + Vector2(14, 6) * s, hip + Vector2(-14, 6) * s]), ROBE)
	c.draw_line(hip + Vector2(-13, -1) * s, hip + Vector2(13, -1) * s, Color("b91c1c"), 5 * s)
	var head := neck + Vector2(2 * face, -17) * s
	c.draw_circle(head, 19 * s, SKIN)
	# 臉
	var ex := 6.0 * face
	if mood < 0:
		for e: float in [ex - 5, ex + 5]:
			c.draw_line(head + Vector2(e - 2.5, -1) * s, head + Vector2(e + 2.5, 4) * s, INK, 2 * s)
			c.draw_line(head + Vector2(e + 2.5, -1) * s, head + Vector2(e - 2.5, 4) * s, INK, 2 * s)
	elif sit:
		for e: float in [ex - 5, ex + 5]:
			c.draw_arc(head + Vector2(e, 0) * s, 3.2 * s, 0.2, PI - 0.2, 6, INK, 2 * s)
	else:
		for e: float in [ex - 5, ex + 5]:
			c.draw_circle(head + Vector2(e, 1) * s, 2.3 * s, INK)
	if mood > 0:
		c.draw_arc(head + Vector2(ex, 6) * s, 4 * s, 0.1, PI - 0.1, 8, Color("9f1239"), 2 * s)
	# 球帽
	var cap := PackedVector2Array()
	for i in 13:
		cap.append(head + Vector2(0, -3) * s + Vector2.from_angle(PI + PI * i / 12.0) * 20 * s)
	c.draw_colored_polygon(cap, CAP)
	c.draw_line(head + Vector2(4 * face, -4) * s, head + Vector2(29 * face, -2) * s, CAP.darkened(0.25), 5 * s)
	limb(c, neck + Vector2(0, 5) * s, at + (hands[1] as Vector2) * s, 8 * s, ROBE.darkened(0.05))
	c.draw_circle(at + (hands[1] as Vector2) * s, 5.5 * s, SKIN)


## 跑步時的手腳位置，phase 是步伐（弧度）。
static func run_pose(phase: float) -> Array:
	var a := sin(phase)
	return [[Vector2(-20 * a, -40), Vector2(20 * a, -42)],
		[Vector2(24 * a, -maxf(0.0, cos(phase)) * 14.0), Vector2(-24 * a, -maxf(0.0, -cos(phase)) * 14.0)]]


## 白鬍子師父。
static func master(c: CanvasItem, at: Vector2, s: float, step := 0.0) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, 0) * s, at + Vector2(-9, -44) * s, at + Vector2(9, -44) * s, at + Vector2(20, 0) * s]), Color("6d28d9"))
	c.draw_line(at + Vector2(24, 0) * s, at + Vector2(20 + sin(step) * 3, -62) * s, Color("78552f"), 4 * s)
	limb(c, at + Vector2(6, -36) * s, at + Vector2(21, -34) * s, 7 * s, Color("7c3aed"))
	var head := at + Vector2(0, -56) * s
	c.draw_circle(head, 15 * s, SKIN)
	c.draw_colored_polygon(PackedVector2Array([head + Vector2(-9, 4) * s, head + Vector2(9, 4) * s, head + Vector2(0, 34) * s]), Color.WHITE)
	c.draw_circle(head + Vector2(0, -17) * s, 6 * s, Color.WHITE)
	for e: float in [-5.0, 5.0]:
		c.draw_line(head + Vector2(e - 3, -4) * s, head + Vector2(e + 3, -4) * s, Color.WHITE, 3 * s)
		c.draw_circle(head + Vector2(e, 0) * s, 1.8 * s, INK)


static func cat(c: CanvasItem, at: Vector2, s: float, clock: float) -> void:
	var fur := Color("f59e0b")
	c.draw_arc(at + Vector2(20, -10) * s, 14 * s, -PI * 0.5 + sin(clock * 5.0) * 0.4, PI * 0.5, 10, fur, 6 * s)
	ellipse(c, at + Vector2(0, -14) * s, Vector2(20, 15) * s, fur)
	var head := at + Vector2(-6, -36) * s
	for e: float in [-1.0, 1.0]:
		c.draw_colored_polygon(PackedVector2Array([head + Vector2(e * 14, -4) * s, head + Vector2(e * 12, -22) * s, head + Vector2(e * 3, -12) * s]), fur)
	c.draw_circle(head, 15 * s, fur)
	for e: float in [-5.5, 5.5]:
		c.draw_circle(head + Vector2(e, -1) * s, 2.4 * s, INK)
		c.draw_line(head + Vector2(e, 5) * s, head + Vector2(e * 3.6, 7) * s, INK, 1.2 * s)
	c.draw_circle(head + Vector2(0, 4) * s, 2 * s, Color("9f1239"))
