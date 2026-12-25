extends "res://scripts/dojo/drill.gd"
## 筷子夾蒼蠅（守備／變化）：點蒼蠅把牠夾住。金蒼蠅很快但分數高，蜜蜂不能夾。

const REACH := 50.0

var flies: Array[Dictionary] = []   # {"kind": fly / gold / bee, "at", "vel", "turn", "age", "life"}
var caught := 0
var stun := 0.0
var _snap := 1.0                    # 0 → 1：筷子夾下去再收回
var _snap_at := Vector2.ZERO
var _held := ""                     # 筷子上夾著什麼
var _cool := 0.0
var _spawn := 0.0


func _begin() -> void:
	duration = 30.0
	par = [600.0, 640.0, 680.0][level]
	hint = "點蒼蠅夾住牠，別碰蜜蜂"
	_snap_at = Vector2(w * 0.7, h * 0.7)
	for _i in 3:
		_add("fly")


func _area() -> Rect2:
	return Rect2(40, TOP + 40, w - 80, h * 0.80 - TOP - 40)


func _add(kind: String) -> void:
	var a := _area()
	var left := rng.randf() < 0.5
	flies.append({"kind": kind, "at": Vector2(-30.0 if left else w + 30.0, rng.randf_range(a.position.y, a.end.y)), "vel": Vector2(200 if left else -200, 0),
		"turn": 0.0, "age": 0.0, "life": 4.0 if kind == "gold" else 7.0, "rest": 0.0})


func _speed(kind: String) -> float:
	return {"fly": 170.0, "gold": 330.0, "bee": 120.0}[kind] * (1.0 + level * 0.2 + t / duration * 0.35)


func _step(dt: float) -> void:
	_snap = minf(1.0, _snap + dt * 5.0)
	stun = maxf(0.0, stun - dt)
	_cool = maxf(0.0, _cool - dt)
	_spawn -= dt
	var want := 4 + level + int(t / 12.0)
	if _spawn <= 0.0 and flies.size() < want:
		_spawn = 0.28
		var r := rng.randf()
		_add("gold" if r < 0.12 else ("bee" if r < 0.30 + level * 0.05 and _count("bee") < 2 + level else "fly"))
	var a := _area()
	for f in flies:
		f["age"] += dt
		f["turn"] -= dt
		f["rest"] = maxf(0.0, f["rest"] - dt)
		if f["turn"] <= 0.0:
			# 亂飛一小段，有時停下來
			f["turn"] = rng.randf_range(0.25, 0.7)
			var goal := Vector2(rng.randf_range(a.position.x, a.end.x), rng.randf_range(a.position.y, a.end.y))
			f["vel"] = (goal - f["at"]).normalized() * _speed(f["kind"])
			if f["kind"] == "fly" and rng.randf() < 0.25 and a.has_point(f["at"]):
				f["rest"] = rng.randf_range(0.3, 0.6)
		if f["rest"] <= 0.0:
			f["at"] += f["vel"] * dt + Vector2(sin(f["age"] * 31.0), cos(f["age"] * 27.0)) * 1.4
	flies = flies.filter(func(f: Dictionary) -> bool: return f["age"] < f["life"] or a.has_point(f["at"]) and f["age"] < f["life"] + 1.0)


func _count(kind: String) -> int:
	return flies.filter(func(f: Dictionary) -> bool: return f["kind"] == kind).size()


func _press(at: Vector2) -> void:
	if stun > 0.0 or _cool > 0.0:
		return
	_cool = 0.13
	_snap = 0.0
	_snap_at = at
	_held = ""
	var best := {}
	var near := REACH
	for f in flies:
		# 蒼蠅和蜜蜂靠在一起時，算夾到蒼蠅
		var d: float = at.distance_to(f["at"]) + (18.0 if f["kind"] == "bee" else 0.0)
		if d < near:
			near = d
			best = f
	if best.is_empty():
		miss(at, "空夾", 0)
		cue.emit("tick", 1.4)
		return
	flies.erase(best)
	_held = best["kind"]
	if _held == "bee":
		stun = 1.0
		miss(at, "被叮了！", 10)
		cue.emit("thud", 1.3)
		return
	caught += 1
	var gold := _held == "gold"
	hit(24 if gold else 10, at, "金蒼蠅" if gold else "", GOLD if gold else GOOD)
	burst(at, GOLD if gold else Color("d9f99d"), 12 if gold else 6, 180, 4)
	cue.emit("pluck", pow(2.0, [0, 2, 4, 7, 9][combo % 5] / 12.0) * (1.5 if gold else 1.0))


func _paint_backdrop(c: CanvasItem) -> void:
	Art.sky(c, w, h, Color("f1e4c6"), Color("d8bc88"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 160:      # 紙的纖維
		var p := Vector2(rng.randf() * w, rng.randf() * h * 0.83)
		c.draw_line(p, p + Vector2(rng.randf_range(-16, 16), rng.randf_range(-7, 7)), Color(Color("a98652") if i % 2 else Color.WHITE, 0.16), 1.4)
	var win := Vector2(w * 0.5, h * 0.30)
	for i in 5:      # 窗外的月光照在紙門上
		c.draw_circle(win, 190 - i * 14, Color(1, 0.97, 0.84, 0.10))
	c.draw_circle(win + Vector2(4, 7), 121, Color(0.2, 0.1, 0.03, 0.30))
	c.draw_circle(win, 120, Color("2f1d10"))
	c.draw_circle(win, 117, Color("80573a"))
	c.draw_circle(win, 107, Color("2f1d10"))
	c.draw_circle(win, 104, Color("1d3450"))
	Art.ellipse(c, win + Vector2(0, 26), Vector2(98, 62), Color("2c4a68"))
	var moon := win + Vector2(38, -34)
	for i in 3:
		c.draw_circle(moon, 48 - i * 8, Color(1, 0.96, 0.78, 0.07))
	c.draw_circle(moon, 24, Color("fff3c4"))
	for i in 3:
		c.draw_circle(moon + Vector2(-8 + i * 8, 5 - i * 7), 4 + i % 2 * 2, Color("f3e4b0"))
	for i in 9:
		c.draw_circle(win + Vector2.from_angle(PI + 0.25 + i * 0.32) * (56 + i * 17 % 34), 1.5, Color(1, 1, 1, 0.8))
	for i in 3:      # 竹子
		var foot := win + Vector2(-72 + i * 25, 66 + i * 9)
		var tip := win + Vector2(-46 + i * 25, -64 + i * 24)
		c.draw_line(foot, tip, Color("0f2130"), 6 - i)
		for n in 5:
			var joint := foot.lerp(tip, 0.3 + n * 0.17)
			var leaf := Vector2.from_angle(-0.5 + n % 2 * 2.6 + i * 0.3) * 22
			c.draw_colored_polygon(PackedVector2Array([joint, joint + leaf * 0.5 + leaf.orthogonal() * 0.16, joint + leaf, joint + leaf * 0.5 - leaf.orthogonal() * 0.16]), Color("132a3b"))
	c.draw_line(win + Vector2(-104, 0), win + Vector2(104, 0), Color("4a3020"), 7)
	c.draw_line(win + Vector2(0, -104), win + Vector2(0, 104), Color("4a3020"), 7)
	# 紙門下半的格子
	for x in range(1, 6):
		c.draw_line(Vector2(w * x / 6.0, h * 0.58), Vector2(w * x / 6.0, h * 0.83), Color("8a6038", 0.75), 5)
	for y: float in [0.58, 0.70]:
		c.draw_line(Vector2(0, h * y), Vector2(w, h * y), Color("8a6038", 0.75), 6)
	for x: float in [0.0, w - 26]:
		Art.wood(c, Rect2(x, 0, 26, h), Color("7a5230"), int(x), false)
		c.draw_rect(Rect2(24 if x == 0.0 else x - 2, 0, 4, h), Color("2f1d10"))
	# 桌子
	c.draw_rect(Rect2(0, h * 0.83 - 5, w, 6), Color("2f1d10"))
	Art.wood(c, Rect2(0, h * 0.83, w, h * 0.17), Color("7a4d29"), 9)
	c.draw_rect(Rect2(0, h * 0.83, w, 5), Color("b07c4c"))
	var bowl := Vector2(w * 0.24, h * 0.88)
	Art.ellipse(c, bowl + Vector2(6, 46), Vector2(52, 9), Color(0, 0, 0, 0.30))
	c.draw_rect(Rect2(bowl + Vector2(-25, 40), Vector2(50, 9)), Color("7c8da5"))
	var side := PackedVector2Array()
	var tint := PackedColorArray()
	for i in 17:
		var a := PI * i / 16.0
		side.append(bowl + Vector2(cos(a) * 62, 2 + sin(a) * 42))
		tint.append(Color("8a9bb3").lerp(Color("f1f5f9"), i / 16.0))
	c.draw_polygon(side, tint)
	c.draw_polyline(side, Color("334155"), 2.5)
	for i in 5:      # 青花
		c.draw_arc(bowl + Vector2(-34 + i * 17, 21 - absf(i - 2) * 2), 6, 0, TAU, 12, Color("2f5fb3"), 2)
	Art.ellipse(c, bowl, Vector2(63.5, 17.5), Color("334155"))
	Art.ellipse(c, bowl, Vector2(61, 15.5), Color("f1f5f9"))
	Art.ellipse(c, bowl + Vector2(0, 1), Vector2(52, 11), Color("334155"))
	Art.ellipse(c, bowl + Vector2(0, 4), Vector2(44, 7), Color("4b5f7a"))


func _bug(at: Vector2, kind: String, clock: float) -> void:
	var flap := 12.0 + sin(clock * 60.0) * 5.0
	for side: float in [-1.0, 1.0]:
		Art.ellipse(self, at + Vector2(side * 12, -9), Vector2(flap, 8), Color(1, 1, 1, 0.6))
	if kind == "bee":
		Art.ellipse(self, at, Vector2(17, 13), GOLD)
		for x: float in [-6.0, 2.0, 10.0]:
			draw_line(at + Vector2(x, -10), at + Vector2(x, 10), Art.INK, 4)
		draw_line(at + Vector2(16, 0), at + Vector2(25, 0), Art.INK, 3)
	else:
		if kind == "gold":
			draw_circle(at, 26, Color(GOLD, 0.35))
		Art.ellipse(self, at, Vector2(13, 11), Color("d97706") if kind == "gold" else Color("334155"))
		for side: float in [-1.0, 1.0]:
			draw_circle(at + Vector2(side * 7, -6), 5, Color("dc2626"))


func _paint() -> void:
	for f in flies:
		_bug(f["at"], f["kind"], f["age"])
	for i in mini(caught, 14):
		draw_circle(Vector2(w * 0.24 - 34 + (i % 7) * 11, h * 0.88 - 2 - i / 7 * 6), 5, Color("1e293b"))
	# 筷子：從右下伸到點的位置，夾一下再收回
	var home := Vector2(w * 0.74, h * 0.74)
	var out := 1.0 if _snap < 0.45 else clampf(1.0 - (_snap - 0.45) / 0.55, 0.0, 1.0)
	var tip := home.lerp(_snap_at, out)
	var open := 5.0 if _snap < 0.45 else 16.0
	var root := Vector2(maxf(w * 0.86, tip.x + 60), maxf(h * 1.02, tip.y + 200))
	var side := (root - tip).normalized().orthogonal()
	if _held != "" and _snap < 0.9:
		_bug(tip, _held, 0.0)
	for s: float in [-1.0, 1.0]:
		var a := tip + side * s * open
		var b := root + side * s * 22
		draw_line(a, b, Art.INK, 14)
		draw_line(a, b, Color("8f1f1f"), 10)
		draw_line(a + side * 2.5, b + side * 2.5, Color("d05a4a"), 2)
		draw_line(a, a.lerp(b, 0.32), Color("d08f3a"), 7)
		for ring: float in [0.33, 0.36]:
			draw_line(a.lerp(b, ring) - side * 5, a.lerp(b, ring) + side * 5, GOLD, 3)
	# 拿筷子的手
	var back := (root - tip).normalized()
	for part: Array in [[4.0, Art.INK], [0.0, Art.ROBE]]:
		var o: float = part[0]
		draw_colored_polygon(PackedVector2Array([root + back * (34 - o) + side * (42 + o), root + back * 190 + side * (64 + o), root + back * 190 - side * (64 + o), root + back * (34 - o) - side * (42 + o)]), part[1])
	draw_line(root + back * 38 + side * 42, root + back * 38 - side * 42, Color("1e3a8a"), 9)
	Art.ellipse(self, root, Vector2(47, 45), Art.INK)
	Art.ellipse(self, root, Vector2(44, 42), Art.SKIN)
	for i in 4:
		var p := root + side * (30 - i * 19) - back * (24 - absf(i - 1.5) * 5)
		Art.limb(self, p, p + back * 25, 21, Art.INK)
		Art.limb(self, p, p + back * 25, 17, Art.SKIN.darkened(0.03 * i))
	if stun > 0.0:
		write("好痛⋯⋯", Vector2(w * 0.5, h * 0.79), 28, BAD)
	write("夾到 %d 隻" % caught, Vector2(w * 0.24, h * 0.97) if h > w else Vector2(w * 0.24 + 130, h * 0.93), 20)
