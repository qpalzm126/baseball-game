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
	Art.sky(c, w, h, Color("e9d8b4"), Color("d9bf8c"))
	# 紙門和窗外的月亮
	var win := Vector2(w * 0.5, h * 0.30)
	c.draw_circle(win, 118, Color("5b3d24"))
	c.draw_circle(win, 108, Color("27415e"))
	c.draw_circle(win + Vector2(34, -30), 26, Color("fff3c4"))
	c.draw_circle(win + Vector2(22, -36), 24, Color("27415e"))
	for i in 3:
		c.draw_line(win + Vector2(-90 + i * 20, 60 - i * 6), win + Vector2(-60 + i * 26, -50 + i * 16), Color("16283b"), 7)
	c.draw_line(win + Vector2(-108, 0), win + Vector2(108, 0), Color("5b3d24"), 6)
	c.draw_line(win + Vector2(0, -108), win + Vector2(0, 108), Color("5b3d24"), 6)
	for x: float in [0.0, w - 26]:
		c.draw_rect(Rect2(x, 0, 26, h), Color("7a5230"))
	# 桌子
	c.draw_rect(Rect2(0, h * 0.83, w, h * 0.17), Color("6b4423"))
	c.draw_rect(Rect2(0, h * 0.83, w, 8), Color("8f5f35"))
	var bowl := Vector2(w * 0.24, h * 0.88)
	Art.ellipse(c, bowl, Vector2(62, 16), Color("e2e8f0"))
	Art.ellipse(c, bowl, Vector2(52, 11), Color("334155"))
	c.draw_colored_polygon(PackedVector2Array([bowl + Vector2(-62, 2), bowl + Vector2(62, 2), bowl + Vector2(28, 44), bowl + Vector2(-28, 44)]), Color("cbd5e1"))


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
		draw_line(tip + side * s * open, root + side * s * 22, Color("7f1d1d"), 11)
		draw_line(tip + side * s * open, tip.lerp(root, 0.35) + side * s * (open + 4), Color("b45309"), 8)
	draw_circle(root, 44, Art.SKIN)
	if stun > 0.0:
		write("好痛⋯⋯", Vector2(w * 0.5, h * 0.79), 28, BAD)
	write("夾到 %d 隻" % caught, Vector2(w * 0.24, h * 0.97) if h > w else Vector2(w * 0.24 + 130, h * 0.93), 20)
