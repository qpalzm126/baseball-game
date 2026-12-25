extends "res://scripts/dojo/drill.gd"
## 手裏劍（傳球／球質）：按住瞄準、放開射出。飛鏢要飛一段時間，移動的靶要抓提前量。別射到散步的師父。

const FLY := 880.0
const COOL := 0.38
const WASTE := 5.0              # 射空扣幾分，亂射划不來

var targets: Array[Dictionary] = []    # {"kind": board / lantern / master, "x", "lane", "v", "r", "sway"}
var darts: Array[Dictionary] = []      # {"at", "vel", "spin"}
var hits := 0
var _cool := 0.0
var _spawn := [0.0, 0.5, 1.1]
var _throw := 1.0
var _stuck: Array[Dictionary] = []


func _begin() -> void:
	duration = 35.0
	par = [560.0, 550.0, 530.0][level] * (1.3 if w > h else 1.0)      # 橫式的靶在畫面上待比較久
	hint = "按住瞄準，放開射出，記得抓提前量"


func origin() -> Vector2:
	return Vector2(w * 0.5, h * 0.86)


func lane_y(lane: int) -> float:
	return lerpf(TOP + 80, h * 0.56, lane / 2.0)


func spot(o: Dictionary) -> Vector2:
	return Vector2(o["x"], lane_y(o["lane"]) + sin(t * 2.2 + o["sway"]) * (10.0 if o["kind"] == "lantern" else 0.0))


func _step(dt: float) -> void:
	_cool = maxf(0.0, _cool - dt)
	_throw = minf(1.0, _throw + dt * 5.0)
	for lane in 3:
		_spawn[lane] -= dt
		if _spawn[lane] <= 0.0:
			_spawn[lane] = rng.randf_range(1.3, 2.1) * (w / 540.0 * 0.3 + 0.7)
			var r := rng.randf()
			var kind := "lantern" if r < 0.13 else ("master" if r < 0.24 and t > 4.0 else "board")
			var dir := 1.0 if lane % 2 == 0 else -1.0
			var v := (70.0 + (2 - lane) * 28.0) * (1.0 + level * 0.22 + t / duration * 0.4)
			if kind == "lantern":
				v *= 1.5
			targets.append({"kind": kind, "x": -50.0 if dir > 0 else w + 50.0, "lane": lane, "v": v * dir, "r": 30.0 + lane * 4.0 if kind == "board" else 25.0, "sway": rng.randf() * TAU})
	for o in targets:
		o["x"] += o["v"] * dt
	targets = targets.filter(func(o: Dictionary) -> bool: return o["x"] > -60.0 and o["x"] < w + 60.0 and not o.has("gone"))
	for d in darts:
		# 分兩段走，飛得快也不會穿過去
		for _i in 2:
			if d.has("gone"):
				break
			d["at"] += d["vel"] * dt * 0.5
			_check(d)
		if d["at"].y < TOP - 10.0 or d["at"].x < -30.0 or d["at"].x > w + 30.0:
			if not d.has("gone"):
				d["gone"] = true
				combo = 0
				slip()
				points = maxf(0.0, points - WASTE)
				pop("射空 -%d" % WASTE, Vector2(d["at"].x, maxf(d["at"].y, TOP + 20.0)), BAD, 20)
	darts = darts.filter(func(d: Dictionary) -> bool: return not d.has("gone"))
	for s in _stuck:
		s["age"] += dt
	_stuck = _stuck.filter(func(s: Dictionary) -> bool: return s["age"] < 0.4)


func _check(d: Dictionary) -> void:
	for o in targets:
		if o.has("gone"):
			continue
		var at := spot(o)
		var off: float = at.distance_to(d["at"])
		if off > o["r"] + 5.0:
			continue
		d["gone"] = true
		if o["kind"] == "master":
			miss(at + Vector2(0, -50), "是師父！", 11)
			points = maxf(0.0, points - 10.0)
			cue.emit("thud", 0.9)
			return
		o["gone"] = true
		hits += 1
		# 正中與否看左右偏差：飛鏢是從下面碰到靶的
		var side: float = absf((at - d["at"]).cross(d["vel"].normalized()))
		var perfect: bool = side < o["r"] * 0.36
		if o["kind"] == "lantern":
			hit(24, at, "燈籠", GOLD)
			burst(at, Color("fb7185"), 20, 280)
		else:
			hit(14 if perfect else 9, at, "紅心" if perfect else "", GOLD if perfect else GOOD)
			burst(at, Color("d9ab72"), 14 if perfect else 7)
		_stuck.append({"at": at, "kind": o["kind"], "r": o["r"], "age": 0.0})
		cue.emit("chop", 1.4)
		cue.emit("pluck", pow(2.0, [0, 2, 4, 7, 9][combo % 5] / 12.0) * (1.3 if perfect else 1.0))
		return


func _aim(at: Vector2) -> Vector2:
	var d := at - origin()
	if d.y > -20.0:      # 手指在自己下面時當成往後拉弓
		d = -d if d.y > 20.0 else Vector2(d.x, -20.0)
	return d.normalized()


func _release(at: Vector2) -> void:
	if _cool > 0.0:
		return
	_cool = COOL
	_throw = 0.0
	darts.append({"at": origin() + Vector2(0, -50), "vel": _aim(at + Vector2(0, 0)) * FLY, "spin": 0.0})
	cue.emit("jump", 1.6)


func _scenery() -> Dictionary:
	return {"sky_a": Color("17153f"), "sky_b": Color("8a5273"), "sun": Vector3(0.2, 0.16, 30), "sun_color": Color("fdeccb"), "stars": 1.0,
		"far_color": Color("54407a"), "near_color": Color("251d42"), "mist": Color("7d5478"), "hills": 0.70, "rise": 0.30,
		"ground": 0.76, "ground_a": Color("5b5370"), "ground_b": Color("2b2640"), "seed": 0.35}


func _paint_backdrop(c: CanvasItem) -> void:
	for lane in 3:
		var y := lane_y(lane)
		var rail := y - 46 if lane == 0 else y + 44
		c.draw_rect(Rect2(0, rail - 6, w, 14), Color(Art.INK, 0.75))
		Art.wood(c, Rect2(0, rail - 4, w, 10), Color("80573f"), lane)
		for x in range(40, int(w), 150):
			c.draw_rect(Rect2(x, rail - 7, 9, 16), Color("3b2b3a"))


func _paint_target(at: Vector2, kind: String, r: float, fade := 1.0) -> void:
	match kind:
		"board":
			draw_line(at, at + Vector2(0, 42), Color(Art.INK, fade), 10)
			draw_line(at, at + Vector2(0, 42), Color(Color("80573f"), fade), 6)
			for ring: Array in [[1.07, "111827"], [1.0, "b98a55"], [0.90, "ecd0a0"], [0.70, "7f1d1d"], [0.66, "f8fafc"], [0.38, "7f1d1d"], [0.34, "dc2626"]]:
				draw_circle(at, r * float(ring[0]), Color(Color(ring[1] as String), fade))
			draw_arc(at, r * 0.95, PI * 1.05, PI * 1.6, 10, Color(1, 1, 1, 0.45 * fade), 2.5)
			draw_circle(at + Vector2(-r, -r) * 0.10, r * 0.08, Color(1, 1, 1, 0.8 * fade))
		"lantern":
			draw_line(at + Vector2(0, -46), at, Color(Color("6b4a3a"), fade), 3)
			Art.lantern(self, at, r, Color("ef4444"), fade)
		"master":
			Art.master(self, at + Vector2(0, 40), 1.0, t * 6.0)


func _star(at: Vector2, spin: float, s := 1.0) -> void:
	_at(at, spin, Vector2(s, s))
	for i in 4:
		var a := Vector2.from_angle(TAU * i / 4.0)
		draw_colored_polygon(PackedVector2Array([a * 17, a.orthogonal() * 6, -a * 3, -a.orthogonal() * 6]), Color("94a3b8"))
		draw_colored_polygon(PackedVector2Array([a * 17, a.orthogonal() * 6, Vector2.ZERO]), Color("e8eef6"))
	draw_circle(Vector2.ZERO, 3.5, Art.INK)
	_base()


func _paint() -> void:
	for o in targets:
		_paint_target(spot(o), o["kind"], o["r"])
	for s in _stuck:
		_paint_target(s["at"] + Vector2(0, s["age"] * s["age"] * 500), s["kind"], s["r"], 1.0 - s["age"] / 0.4)
	for d in darts:
		_star(d["at"], t * 26.0)
	var me := origin()
	if holding and running():
		var dir := _aim(pointer)
		for i in 9:
			draw_circle(me + Vector2(0, -50) + dir * (44 + i * 26), 4.5 - i * 0.35, Color(1, 1, 1, 0.85 - i * 0.08))
	var f := 1.0 - _throw
	var hand := Vector2(24 - 10 * f, -58 - 36 * f)
	Art.hero(self, me + Vector2(0, 30), 1.2, [Vector2(-22, -36), hand], [Vector2(-14, 0), Vector2(14, 0)], 1.0, 1 if combo >= 5 else 0)
	if _cool <= 0.0:
		_star(me + Vector2(0, 30) + hand * 1.2, 0.4, 0.75)
