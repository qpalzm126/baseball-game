extends "res://scripts/dojo/drill.gd"
## 山路飛奔（腳程／體力）：點一下跳，空中再點一次二段跳，按住跳得比較高。撿靈丹，躲石頭、斷崖和烏鴉。

const GRAVITY := 2300.0
const JUMP := 800.0
const JUMP2 := 680.0
const BODY := Vector2(26, 80)

var dist := 0.0
var alt := 0.0                 # 腳離地面的高度
var vel := 0.0
var jumps := 0
var stun := 0.0
var safe := 0.0                # 撞到之後的無敵時間
var things: Array[Dictionary] = []    # {"kind": rock / gap / crow / pill / gold, "x", "y", "w"}
var pills := 0
var _made := 0.0               # 已經排好障礙的距離
var _rescue := 0.0


func _begin() -> void:
	duration = 40.0
	par = [520.0, 590.0, 660.0][level]
	hint = "點一下跳，空中再點可以二段跳"
	_made = 700.0


func speed() -> float:
	var v := 300.0 + level * 35.0 + minf(maxf(t, 0.0), 40.0) * 3.4
	return v * (0.35 if stun > 0.0 else 1.0)


func hero_x() -> float:
	return w * 0.24


func ground() -> float:
	return h * 0.74


func _pills(x: float, base: float, n: int, arc := 0.0) -> void:
	for i in n:
		things.append({"kind": "pill", "x": x + i * 46.0, "y": base + arc * sin(PI * (i + 0.5) / n), "w": 15.0})


func _make() -> void:
	var x := _made
	var r := rng.randf()
	if r < 0.36:
		var ww := rng.randf_range(34, 52)
		things.append({"kind": "rock", "x": x, "y": 0.0, "w": ww})
		_pills(x - 92, 70, 5, 90)
	elif r < 0.60:
		things.append({"kind": "gap", "x": x, "y": 0.0, "w": rng.randf_range(130, 170) + level * 20})
		_pills(x - 40, 80, 5, 90)
	elif r < 0.78:
		things.append({"kind": "crow", "x": x + 60, "y": 122.0, "w": 24.0})
		if level > 0:      # 難度高時上面再一隻，一直跳的人會撞到
			things.append({"kind": "crow", "x": x + 90, "y": 212.0, "w": 24.0})
		_pills(x - 70, 26, 6)
	else:
		things.append({"kind": "rock", "x": x, "y": 0.0, "w": 40.0})
		things.append({"kind": "rock", "x": x + 215, "y": 0.0, "w": 40.0})
		things.append({"kind": "gold", "x": x + 108, "y": 210.0, "w": 22.0})
		_made += 215
	_made += rng.randf_range(390, 520) + minf(t, 40.0) * 3.0 - level * 25.0


func _step(dt: float) -> void:
	var v := speed()
	dist += v * dt
	points += v * dt / 150.0
	stun = maxf(0.0, stun - dt)
	safe = maxf(0.0, safe - dt)
	_rescue = maxf(0.0, _rescue - dt)
	while _made < dist + w + 300.0:
		_make()
	var over_gap := false
	for o in things:
		if o["kind"] == "gap" and o["x"] - dist < -6.0 and o["x"] + o["w"] - dist > 6.0:
			over_gap = true
	if alt > 0.0 or vel > 0.0 or over_gap:
		vel -= GRAVITY * (0.62 if holding and vel > 0.0 else 1.0) * dt
		alt += vel * dt
		if alt <= 0.0 and not over_gap:
			alt = 0.0
			vel = 0.0
			jumps = 0
		elif alt < -90.0:
			_fall()
	for o in things:
		var dx: float = o["x"] - dist
		match o["kind"]:
			"pill", "gold":
				if absf(dx) < o["w"] + BODY.x and o["y"] > alt - o["w"] - 8 and o["y"] < alt + BODY.y + o["w"]:
					o["gone"] = true
					pills += 1
					var at := Vector2(hero_x() + dx, ground() - o["y"])
					var gold: bool = o["kind"] == "gold"
					hit(18 if gold else 2.6, at, "大還丹" if gold else "", GOLD if gold else GOOD)
					burst(at, GOLD if gold else Color("86efac"), 12 if gold else 5, 160, 4)
					cue.emit("pluck", pow(2.0, [0, 2, 4, 7, 9][pills % 5] / 12.0) * (1.5 if gold else 1.0))
			"rock":
				if safe <= 0.0 and dx > -o["w"] * 0.5 - 12 and dx < o["w"] * 0.5 + 12 and alt < o["w"] * 0.72:
					_bump("撞到了")
			"crow":
				if safe <= 0.0 and absf(dx) < 34 and alt + BODY.y > o["y"] - 12 and alt < o["y"] + 14:
					_bump("嘎！")
	things = things.filter(func(o: Dictionary) -> bool: return not o.has("gone") and o["x"] + o["w"] > dist - hero_x() - 80)


func _bump(text: String) -> void:
	var cost := 12 + level * 4
	miss(Vector2(hero_x(), ground() - alt - 110), "%s -%d" % [text, cost], 9)
	points = maxf(0.0, points - cost)
	stun = 0.75
	safe = 1.5
	cue.emit("thud", 1.0)


## 掉下去：筋斗雲接住，送到對岸。
func _fall() -> void:
	for o in things:
		if o["kind"] == "gap" and o["x"] - dist < 40.0 and o["x"] + o["w"] - dist > -40.0:
			dist = o["x"] + o["w"] + 14.0
	alt = 60.0
	vel = 0.0
	jumps = 1
	_rescue = 0.7
	_bump("掉下去了")


func _press(_p: Vector2) -> void:
	if jumps >= 2 or alt < -20.0:
		return
	vel = JUMP if jumps == 0 else JUMP2
	alt = maxf(alt, 0.5)
	jumps += 1
	cue.emit("jump", 1.0 if jumps == 1 else 1.25)
	if jumps == 2:
		burst(Vector2(hero_x(), ground() - alt), Color(1, 1, 1, 0.9), 8, 130, 6, 100)


func _scenery() -> Dictionary:
	return {"sky_a": Color("6fb9e0"), "sky_b": Color("eaf5ea"), "sun": Vector3.ZERO,
		"far_color": Color("9fc0cb"), "near_color": Color("5f927f"), "mist": Color("e6f2e6"), "hills": 0.72, "rise": 0.30, "seed": 0.1}


## 一段地面：草皮、土層和嵌在裡面的石頭，花樣跟著距離捲動。
func _paint_soil(x0: float, x1: float, gy: float) -> void:
	draw_polygon(PackedVector2Array([Vector2(x0, gy), Vector2(x1, gy), Vector2(x1, h), Vector2(x0, h)]),
		PackedColorArray([Color("a07b52"), Color("a07b52"), Color("5a4130"), Color("5a4130")]))
	var from := dist - hero_x()
	for n in range(int((from + x0) / 46.0) - 1, int((from + x1) / 46.0) + 2):
		var r := absi(hash(n))
		var at := Vector2(n * 46.0 + r % 30 - from, gy + 40 + r / 7 % int(maxf(h - gy - 60, 1.0)))
		var s := 5.0 + r % 9
		if at.x > x0 + s * 2 and at.x < x1 - s * 2:
			Art.ellipse(self, at + Vector2(1, 2), Vector2(s * 1.7, s), Color("46321f", 0.55))
			Art.ellipse(self, at, Vector2(s * 1.6, s * 0.9), Color("b39572", 0.55))
	for y: float in [0.34, 0.62]:
		draw_line(Vector2(x0, lerpf(gy, h, y)), Vector2(x1, lerpf(gy, h, y)), Color("3d2b1c", 0.22), 5)
	draw_rect(Rect2(x0, gy, x1 - x0, 11), Color("5f9148"))
	draw_rect(Rect2(x0, gy, x1 - x0, 4), Color("93c46c"))
	var down := PackedVector2Array()
	var up := PackedVector2Array()
	for n in range(int((from + x0) / 17.0), int((from + x1) / 17.0) + 1):
		var x := n * 17.0 - from
		if x < x0 + 5 or x > x1 - 5:
			continue
		var tall := 6.0 + absi(hash(n * 3)) % 9
		down.append_array([Vector2(x, gy + 8), Vector2(x + 1, gy + 11 + tall)])
		up.append_array([Vector2(x, gy + 1), Vector2(x + 3, gy - tall * 0.8)])
	if not down.is_empty():
		draw_multiline(down, Color("5f9148"), 7)
		draw_multiline(up, Color("7fb35c"), 2)


func _panorama() -> float:
	return 700.0


func _paint() -> void:
	var gy := ground()
	_picture.position.x = -minf(dist * 0.05, _panorama()) * k      # 遠山慢慢往後退
	var sun := Vector2(w * 0.8, h * 0.17)
	for i in 4:
		draw_circle(sun, 78 - i * 13, Color(1, 0.95, 0.74, 0.12))
	draw_circle(sun, 29, Color("fff3c4"))
	for i in 4:
		var x := fposmod(i * w * 0.42 - dist * 0.06, w * 1.68) - w * 0.3
		Art.cloud(self, Vector2(x, h * (0.16 + 0.07 * (i % 3))), 1.0 + i % 2 * 0.4, Color(1, 1, 1, 0.75))
	for i in 6:
		var span := w * 0.3
		Art.pine(self, Vector2(fposmod(i * span - dist * 0.55, span * 6.0) - span, gy + 4), 1.0 + (i % 3) * 0.25, Color("3d7355"))
	# 地面，斷崖的地方留空
	var x0 := 0.0
	var gaps := things.filter(func(o: Dictionary) -> bool: return o["kind"] == "gap")
	for g: Dictionary in gaps + [{"x": dist + w * 2.0, "w": 0.0}]:
		var a: float = minf(hero_x() + g["x"] - dist, w)
		if a > x0 + 2.0:      # 太窄的多邊形畫不出來
			_paint_soil(x0, a, gy)
		x0 = maxf(x0, a + g["w"])
	for o in things:
		var at := Vector2(hero_x() + o["x"] - dist, gy - o["y"])
		if at.x > w + 80:
			continue
		match o["kind"]:
			"rock":
				var r: float = o["w"] * 0.5
				var rim := PackedVector2Array([at + Vector2(-r - 6, 2), at + Vector2(-r * 0.7, -r * 1.3), at + Vector2(r * 0.2, -r * 1.8), at + Vector2(r, -r), at + Vector2(r + 6, 2)])
				draw_colored_polygon(rim, Color("66707f"))
				draw_colored_polygon(PackedVector2Array([rim[1], rim[2], at + Vector2(0, -r * 0.8), at + Vector2(-r * 0.6, -r * 0.3)]), Color("a3adbb"))
				draw_colored_polygon(PackedVector2Array([rim[2], rim[3], rim[4], at + Vector2(r * 0.35, 2), at + Vector2(0, -r * 0.8)]), Color("4d5666"))
				draw_polyline(rim, Art.INK, 3)
				Art.ellipse(self, at + Vector2(-r * 0.6, 0), Vector2(r * 0.6, 5), Color("6f9f55"))
			"crow":
				var flap := sin(t * 16.0) * 16.0
				Art.ellipse(self, at, Vector2(20, 11), Art.INK)
				Art.ellipse(self, at + Vector2(-2, -3), Vector2(14, 5), Color("3d4a66"))
				draw_colored_polygon(PackedVector2Array([at + Vector2(16, -4), at + Vector2(33, -9), at + Vector2(30, 0), at + Vector2(16, 5)]), Art.INK)
				draw_colored_polygon(PackedVector2Array([at + Vector2(-8, 0), at + Vector2(4, -18 - flap), at + Vector2(14, -14 - flap), at + Vector2(12, 0)]), Color("2c3850"))
				draw_colored_polygon(PackedVector2Array([at + Vector2(-18, -4), at + Vector2(-32, 1), at + Vector2(-18, 4)]), GOLD)
				draw_circle(at + Vector2(-13, -3), 2.5, Color.WHITE)
			"pill", "gold":
				var bob := Vector2(0, sin(t * 5.0 + o["x"] * 0.02) * 4)
				var c := GOLD if o["kind"] == "gold" else Color("22c55e")
				draw_circle(at + bob, o["w"] + 4, Color(c, 0.3))
				draw_circle(at + bob, o["w"] * 0.72, c)
				draw_circle(at + bob + Vector2(-3, -4), o["w"] * 0.22, Color(1, 1, 1, 0.85))
	var me := Vector2(hero_x(), gy - alt)
	Art.ellipse(self, Vector2(me.x, gy + 5), Vector2(26, 5) * clampf(1.0 - alt / 400.0, 0.3, 1.0), Color(0, 0, 0, 0.22))
	if _rescue > 0.0:
		Art.cloud(self, me + Vector2(0, 8), 0.9, Color(1, 0.95, 0.7, minf(1.0, _rescue * 3.0)))
	if safe <= 0.0 or fmod(safe, 0.2) < 0.13:
		var p := Art.run_pose(dist / 26.0)
		if alt > 2.0:
			p = [[Vector2(-20, -62), Vector2(22, -66)], [Vector2(-18, -8), Vector2(16, -14)]]
		Art.hero(self, me, 1.0, p[0], p[1], 1.0, -1 if stun > 0.0 else (1 if combo >= 8 else 0), 5)
	write("%d 公尺" % int(dist / 50.0), Vector2(w - 16, h - 24), 22, Color.WHITE, 1)
