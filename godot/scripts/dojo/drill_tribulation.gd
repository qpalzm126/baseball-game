extends "res://scripts/dojo/drill.gd"
## 渡劫：境界突破的關卡。手指左右拖（或方向鍵）閃過天雷，撐到時間到就突破。level 是目前的境界，越高越兇。

const LIVES := 3
const WARN := 0.95               # 天雷落下前的預警
const MOVE := 640.0
const BODY := 20.0

var x := 0.0
var lives := LIVES
var safe := 0.0
var strikes: Array[Dictionary] = []    # {"x", "w", "in"（還有幾秒落下）, "age"}
var balls: Array[Dictionary] = []      # {"at", "vel"}
var orbs: Array[Dictionary] = []       # {"at", "vy"}：靈氣，撿三顆補一命
var got := 0
var _next := 0.6
var _face := 1.0
var _flash := 0.0
var _run := 0.0
var _last_x := 0.0


func _begin() -> void:
	duration = 26.0 + minf(level, 6) * 2.0
	par = 260.0 + level * 20.0
	hint = "左右拖動，躲開天雷！"
	x = w * 0.5
	pointer = Vector2(x, h * 0.8)


func _layout() -> void:
	x = clampf(x, BODY, w - BODY)


func floor_y() -> float:
	return h * 0.78


func warn() -> float:
	return WARN - minf(level, 6) * 0.05 - 0.12 * t / duration


func _strike(at: float, delay := 0.0, wide := 34.0) -> void:
	strikes.append({"x": clampf(at, 10, w - 10), "w": wide, "in": warn() + delay, "full": warn() + delay, "age": 0.0})


func _attack() -> void:
	var r := rng.randf()
	var step := 78.0
	if r < 0.34:                 # 追著人劈
		for i in 2 + mini(level, 4) / 2:
			_strike(x + rng.randf_range(-30, 30) + i * rng.randf_range(-90, 90), i * 0.28)
	elif r < 0.58:               # 一整排，留一個空位
		var n := int(w / step)
		var hole := clampi(int(x / step) + rng.randi_range(-2, 2), 0, n - 1)
		for i in n + 1:
			if absi(i - hole) > (0 if level >= 4 else 1) or i == hole + 2:
				_strike((i + 0.5) * step, 0.25, 32)
	elif r < 0.80:               # 從一邊掃到另一邊
		var left := x > w * 0.5
		var n := int(w / step)
		for i in n:
			if i != n / 2:
				_strike((i + 0.5) * step if left else w - (i + 0.5) * step, i * 0.13, 30)
	else:                        # 雷球斜斜滾下來
		for i in 2 + mini(level, 4) / 2:
			var from := Vector2(rng.randf_range(0, w), TOP - 20 - i * 90)
			balls.append({"at": from, "vel": (Vector2(x + rng.randf_range(-60, 60), floor_y()) - from).normalized() * (300 + level * 18)})
	_next = 1.55 - minf(level, 6) * 0.08 - 0.35 * t / duration
	if rng.randf() < 0.45:
		orbs.append({"at": Vector2(rng.randf_range(50, w - 50), TOP), "vy": 170.0})


func _step(dt: float) -> void:
	safe = maxf(0.0, safe - dt)
	_flash = maxf(0.0, _flash - dt * 4.0)
	points += 6.0 * dt
	var keys := Input.get_axis("ui_left", "ui_right")
	var goal := x
	if keys != 0.0:
		goal = x + keys * 200.0
		pointer.x = x
	elif holding:
		goal = pointer.x
	x = clampf(move_toward(x, goal, MOVE * dt), BODY, w - BODY)
	if absf(x - _last_x) > 0.5:
		_face = signf(x - _last_x)
		_run += absf(x - _last_x) / 24.0
	else:
		_run = 0.0
	_last_x = x
	_next -= dt
	if _next <= 0.0 and t < duration - 1.4:
		_attack()
	for s in strikes:
		if s["in"] > 0.0:
			s["in"] -= dt
			if s["in"] <= 0.0:
				_flash = 1.0
				_shake = maxf(_shake, 5.0)
				cue.emit("thunder", rng.randf_range(0.85, 1.2))
				burst(Vector2(s["x"], floor_y()), Color("fef08a"), 6, 200, 4)
				if absf(s["x"] - x) < s["w"] * 0.5 + BODY * 0.6:
					_hurt()
				elif absf(s["x"] - x) < s["w"] * 0.5 + 62:
					hit(3, Vector2(x, floor_y() - 110), "驚險", GOOD)
		else:
			s["age"] += dt
	strikes = strikes.filter(func(s: Dictionary) -> bool: return s["age"] < 0.3)
	var chest := Vector2(x, floor_y() - 42)
	for b in balls:
		b["at"] += b["vel"] * dt
		if b["at"].distance_to(chest) < 36.0:
			b["gone"] = true
			_hurt()
		elif b["at"].y > floor_y():
			b["gone"] = true
			burst(b["at"], Color("93c5fd"), 8, 200, 4)
	balls = balls.filter(func(b: Dictionary) -> bool: return not b.has("gone"))
	for o in orbs:
		o["at"].y = minf(o["at"].y + o["vy"] * dt, floor_y() - 26)
		o["age"] = o.get("age", 0.0) + dt
		if o["at"].distance_to(chest) < 46.0:
			o["gone"] = true
			got += 1
			hit(12, o["at"], "靈氣", GOLD)
			cue.emit("pluck", 1.5)
			if got % 3 == 0 and lives < LIVES:
				lives += 1
				pop("護體 +1", chest + Vector2(0, -90), GOOD, 30)
	orbs = orbs.filter(func(o: Dictionary) -> bool: return not o.has("gone") and o["age"] < 7.0)


func _hurt() -> void:
	if safe > 0.0:
		return
	lives -= 1
	safe = 1.4
	miss(Vector2(x, floor_y() - 110), "被劈中了！", 14)
	cue.emit("thud", 0.8)
	if lives <= 0:
		end()


func result() -> Dictionary:
	var r := super()
	r["passed"] = lives > 0
	return r


func _end_text() -> String:
	return "突破成功！" if lives > 0 else "渡劫失敗⋯⋯"


func _scenery() -> Dictionary:
	return {"sky_a": Color("0e081f"), "sky_b": Color("5e3270"), "sun": Vector3.ZERO, "stars": 0.35,
		"far_color": Color("43295f"), "near_color": Color("150c26"), "mist": Color("5b3470"), "hills": 0.80, "rise": 0.36, "seed": 0.45}


func _paint_backdrop(c: CanvasItem) -> void:
	var y := floor_y()
	for m: Array in [["ground", y / h], ["ground_a", Color("5a4c78")], ["ground_b", Color("2a2240")]]:
		_ink.set_shader_parameter(m[0], m[1])
	_repaint_scenery()
	# 山頂的石台：一排石磚，下面刻著太極圈
	var brick := w / 9.0
	for i in 10:
		Art.rock(c, Vector2(brick * i, y + 15), Vector2(brick * 0.62, 17), Color("6d5f8f").darkened(0.06 * (i * 7 % 4)), 80 + i)
	c.draw_rect(Rect2(0, y - 2, w, 5), Color("a596c9"))
	var mid := Vector2(w * 0.5, y + (h - y) * 0.56)
	for i in 3:
		var r := Vector2(1.0, 0.34) * (90 + i * 46)
		var ring := PackedVector2Array()
		for n in 49:
			ring.append(mid + Vector2.from_angle(TAU * n / 48.0) * r)
		c.draw_polyline(ring, Color(0.72, 0.64, 0.95, 0.22 - i * 0.05), 4 - i)


func _bolt(at: float, wide: float, a: float, p_seed: int) -> void:
	var pts := PackedVector2Array()
	var r := RandomNumberGenerator.new()
	r.seed = p_seed
	for i in 9:
		pts.append(Vector2(at + (0.0 if i == 8 else r.randf_range(-wide, wide) * 0.45), lerpf(40, floor_y(), i / 8.0)))
	draw_polyline(pts, Color(0.65, 0.75, 1.0, 0.35 * a), wide * 0.9)
	draw_polyline(pts, Color(1.0, 0.95, 0.6, a), wide * 0.35)
	draw_polyline(pts, Color(1, 1, 1, a), wide * 0.12)


func _paint() -> void:
	var y := floor_y()
	for i in 7:
		Art.cloud(self, Vector2(fposmod(i * w / 5.0 + t * (12 + i % 3 * 8), w * 1.4) - w * 0.2, TOP + 24 + i % 3 * 22), 1.5, Color("3b2b57").lightened(_flash * 0.35))
	for s in strikes:
		if s["in"] > 0.0:
			var f: float = 1.0 - s["in"] / s["full"]
			draw_rect(Rect2(s["x"] - s["w"] * 0.5, TOP + 30, s["w"], y - TOP - 30), Color(1, 0.3, 0.3, 0.06 + 0.2 * f))
			Art.ellipse(self, Vector2(s["x"], y + 6), Vector2(s["w"] * 0.6, 7), Color(1, 0.35, 0.3, 0.3 + 0.6 * f))
		else:
			_bolt(s["x"], s["w"], 1.0 - s["age"] / 0.3, int(s["x"] * 10.0))
	for b in balls:
		draw_circle(b["at"], 24 + sin(t * 30.0) * 3, Color(0.5, 0.7, 1.0, 0.35))
		draw_circle(b["at"], 14, Color("dbeafe"))
	for o in orbs:
		if o["age"] < 5.0 or fmod(o["age"], 0.3) < 0.18:
			draw_circle(o["at"], 21 + sin(t * 6.0) * 2, Color(GOLD, 0.3))
			draw_circle(o["at"], 11, GOLD)
	Art.ellipse(self, Vector2(x, y + 5), Vector2(28, 6), Color(0, 0, 0, 0.35))
	if lives > 0:
		draw_arc(Vector2(x, y - 44), 58, 0, TAU, 32, Color(GOLD, 0.12 * lives), 3)
	if safe <= 0.0 or fmod(safe, 0.2) < 0.13:
		var p := Art.run_pose(_run) if _run > 0.0 else [[Vector2(-20, -40), Vector2(20, -40)], [Vector2(-10, 0), Vector2(10, 0)]]
		Art.hero(self, Vector2(x, y), 1.0, p[0], p[1], _face, -1 if safe > 0.8 or lives <= 0 else 0, 4 * _face)
	for i in LIVES:
		Art.ellipse(self, Vector2(w * 0.5 + (i - 1) * 40, h * 0.9), Vector2(14, 14), GOLD if i < lives else Color(1, 1, 1, 0.15))
	write("護體真氣", Vector2(w * 0.5, h * 0.9 + 42), 20)
