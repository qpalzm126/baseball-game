extends "res://scripts/dojo/drill.gd"
## 踏荷輕功：按住蓄力、放開跳到前面的荷葉上。踩正中央分數高，一次飛過一片再加分；站太久荷葉會沉。

const SHORT := 60.0              # 輕點一下跳多遠
const FAR := 390.0               # 蓄滿跳多遠
const CHARGE := 1.0              # 從零蓄到滿的秒數，滿了會再降回來
const AIR := 0.46                # 跳一次在空中幾秒
const SINK := [3.2, 2.7, 2.3]    # 站多久荷葉就沉下去
const CENTER := 0.34             # 離中心多近算正中，荷葉半徑的比例

var pads: Array[Dictionary] = []      # {"x", "r"（半寬）, "sway"（左右漂多遠）, "phase", "flower", "wet"（站了幾秒）, "dip"（被踩的晃動）}
var on := 0                      # 站在第幾片
var foot := 0.0                  # 站的地方離荷葉中心多遠
var charge := -1.0               # 蓄力了幾秒，沒在蓄力是 -1
var air := -1.0                  # 跳起來多久，沒在跳是 -1
var stun := 0.0                  # 落水後爬上荷葉的時間
var cam := 0.0
var _from := 0.0
var _leap := 0.0
var _rings: Array[Dictionary] = []


func _begin() -> void:
	duration = 35.0
	par = [440.0, 435.0, 430.0][level]
	hint = "按住蓄力，放開跳到下一片荷葉"
	pads.append({"x": 0.0, "r": 62.0, "sway": 0.0, "phase": 0.0, "flower": false, "wet": 0.0, "dip": 0.0})
	_grow()


func _grow() -> void:
	while pads.size() < on + 7:
		var r := rng.randf_range(38, 54) - level * 4.0
		var moving := level > 0 and rng.randf() < 0.18 + level * 0.14
		pads.append({"x": float(pads[-1]["x"]) + rng.randf_range(125, 205), "r": r, "sway": rng.randf_range(12, 20) if moving else 0.0,
			"phase": rng.randf() * TAU, "flower": rng.randf() < 0.3, "wet": 0.0, "dip": 0.0})


func pad_x(i: int) -> float:
	return float(pads[i]["x"]) + float(pads[i]["sway"]) * sin(maxf(t, 0.0) * 1.7 + float(pads[i]["phase"]))


## 現在放開會跳多遠。
func reach() -> float:
	return lerpf(SHORT, FAR, pingpong(maxf(charge, 0.0) / CHARGE, 1.0))


func standing() -> bool:
	return air < 0.0 and stun <= 0.0


func hero_world() -> float:
	return lerpf(_from, _from + _leap, clampf(air / AIR, 0.0, 1.0)) if air >= 0.0 else pad_x(on) + foot


func water() -> float:
	return h * (0.70 if h > w else 0.72)


func _sx(x: float) -> float:
	return w * 0.24 + x - cam


func _step(dt: float) -> void:
	stun = maxf(0.0, stun - dt)
	for r in _rings:
		r["age"] += dt
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r["age"] < 0.9)
	for p in pads:
		p["dip"] = maxf(0.0, float(p["dip"]) - dt * 2.2)
	if air >= 0.0:
		air += dt
		if air >= AIR:
			_land()
	elif stun <= 0.0:
		if charge >= 0.0:
			charge += dt
		pads[on]["wet"] += dt
		if pads[on]["wet"] >= SINK[level]:
			_splash(pad_x(on), on + 1, "荷葉沉了")
	cam = lerpf(cam, hero_world() if air < 0.0 else _from + _leap * 0.7, 1.0 - exp(-dt * 6.0))


func _land() -> void:
	var x := _from + _leap
	air = -1.0
	var near := on
	for i in range(on, pads.size()):
		if absf(pad_x(i) - x) < absf(pad_x(near) - x):
			near = i
	var off := x - pad_x(near)
	var r: float = pads[near]["r"]
	if absf(off) > r + 6.0:
		_splash(x, near if near > on else on + 1, "落水")
		return
	var skipped := near - on
	foot = clampf(off, -r * 0.8, r * 0.8)
	on = near
	pads[on]["dip"] = 1.0
	_ring(x)
	_grow()
	if skipped == 0:      # 原地小跳，不算分也不會讓荷葉浮回來
		cue.emit("jump", 0.8)
		return
	var at := Vector2(_sx(x), water() - 120)
	var clean := absf(off) <= r * CENTER
	var text := "正中" if clean else ""
	if skipped > 1:
		text = "飛越" + ("・正中" if clean else "")
	hit((9.0 if clean else 5.0) + (9.0 if skipped > 1 else 0.0), at, text, GOLD if clean or skipped > 1 else GOOD)
	cue.emit("pluck", pow(2.0, [0, 2, 4, 7, 9, 12][mini(combo, 5)] / 12.0) * (1.0 if clean else 0.75))
	if clean:
		burst(Vector2(_sx(x), water() - 6), Color("a7f3d0"), 9, 170, 4)


## 掉進水裡，從 to 這片荷葉爬上來。
func _splash(x: float, to: int, text: String) -> void:
	var cost := 8 + level * 3
	miss(Vector2(_sx(x), water() - 110), "%s -%d" % [text, cost], 7)
	points = maxf(0.0, points - cost)
	burst(Vector2(_sx(x), water()), Color("cfefff"), 20, 330, 6)
	_ring(x)
	cue.emit("splash", 1.0)
	on = to
	foot = 0.0
	charge = -1.0
	air = -1.0
	stun = 0.8
	_grow()


func _ring(x: float) -> void:
	_rings.append({"x": x, "age": 0.0})


func _press(_at: Vector2) -> void:
	if standing():
		charge = 0.0
		cue.emit("tick", 0.8)


func _release(_at: Vector2) -> void:
	if charge < 0.0 or not standing():
		return
	_from = hero_world()
	_leap = reach()
	charge = -1.0
	air = 0.0
	pads[on]["dip"] = 0.7
	_ring(_from)
	cue.emit("jump", 1.1)


# ---------------------------------------------------------------- 畫面

func _scenery() -> Dictionary:
	return {"sky_a": Color("7fc0c9"), "sky_b": Color("fbe9cf"), "sun": Vector3(0.62, 0.20, 34), "sun_color": Color("fff1c9"),
		"far_color": Color("9dbdc2"), "near_color": Color("4f8487"), "mist": Color("f1ead6"), "hills": 0.57, "rise": 0.30, "seed": 0.7}


func _panorama() -> float:
	return 420.0


func _paint_backdrop(c: CanvasItem) -> void:
	var wide := w + _panorama()
	var top := h * 0.56
	for part: Array in [[top, h * 0.72, Color("dfe6d2"), Color("63a8a4")], [h * 0.72, h, Color("63a8a4"), Color("174b57")]]:
		c.draw_polygon(PackedVector2Array([Vector2(0, part[0]), Vector2(wide, part[0]), Vector2(wide, part[1]), Vector2(0, part[1])]), PackedColorArray([part[2], part[2], part[3], part[3]]))
	var dots := RandomNumberGenerator.new()
	dots.seed = 8
	for i in 110:
		var f := dots.randf()
		Art.ellipse(c, Vector2(dots.randf() * wide, lerpf(top + 2, h, f * f)), Vector2(lerpf(16, 100, f) * dots.randf_range(0.5, 1.2), lerpf(0.8, 2.6, f)), Color(Color.WHITE if i % 3 else Color("0f4350"), dots.randf_range(0.10, 0.24)))
	for i in 34:      # 遠處的一片荷葉
		var f := dots.randf()
		_leaf(c, Vector2(dots.randf() * wide, lerpf(top + 8, h * 0.645, f)), lerpf(12, 27, f), Color("6fa287").lerp(Color("4f8a62"), f), i % 4 == 0)


## 一片荷葉：陰影、墨邊、葉脈、缺口、反光，有時候旁邊開一朵花。
func _leaf(c: CanvasItem, at: Vector2, r: float, color: Color, flower: bool, near := false) -> void:
	var flat := Vector2(r, r * 0.30)
	Art.ellipse(c, at + Vector2(3, 6), flat * 1.04, Color(0.03, 0.18, 0.22, 0.35))
	if near:
		Art.ellipse(c, at + Vector2(0, 4), flat * 1.03, Art.INK)
		Art.ellipse(c, at + Vector2(0, 3), flat, color.darkened(0.35))
		Art.ellipse(c, at, flat * 1.03, Art.INK)
	Art.ellipse(c, at, flat, color)
	Art.ellipse(c, at + Vector2(-r * 0.06, -r * 0.03), flat * 0.74, color.lightened(0.13))
	if near:
		var veins := PackedVector2Array()
		for i in 9:
			veins.append_array([at, at + Vector2.from_angle(0.5 + TAU * i / 9.0) * flat * 0.9])
		c.draw_multiline(veins, Color(color.darkened(0.35), 0.65), 1.6)
		c.draw_circle(at + Vector2(-r * 0.4, -r * 0.08), 3, Color(1, 1, 1, 0.75))
	if flower:
		var f := at + Vector2(r * 0.72, -r * 0.26)
		var s := r / 44.0
		for lean: float in [-1.15, 1.15, -0.6, 0.6, 0.0]:      # 外層的花瓣先畫
			var up := Vector2(sin(lean), -cos(lean))
			var side := up.orthogonal()
			var petal := PackedVector2Array([f, f + (up * 9 + side * 6) * s, f + (up * 17 + side * 4.5) * s, f + up * 24 * s, f + (up * 17 - side * 4.5) * s, f + (up * 9 - side * 6) * s])
			c.draw_colored_polygon(petal, Color("f28fae").lerp(Color("fff1f4"), 1.0 - absf(lean) * 0.8))
			if near:
				petal.append(f)
				c.draw_polyline(petal, Art.INK, 1.6)
		if near:
			Art.ellipse(c, f + Vector2(0, -1) * s, Vector2(7, 3) * s, Color("fcd34d"))


func _paint() -> void:
	_picture.position.x = -minf(cam * 0.05, _panorama()) * k
	var y := water()
	for i in 9:      # 水面的波光跟著鏡頭走
		var x := fposmod(i * 131.0 - cam * (0.75 + i % 3 * 0.2), w + 160) - 80
		draw_rect(Rect2(x, y + 14 + i * 37 % 150, 44 + i % 4 * 16, 2.5), Color(1, 1, 1, 0.20))
	for i in 3:      # 水裡的錦鯉
		var fish := Vector2(fposmod(i * 260.0 - cam * 0.9 - t * (18 + i * 7), w + 200) - 100, lerpf(y, h, 0.36 + i * 0.22) + sin(t * 0.8 + i * 2.0) * 9)
		var wag := sin(t * 5.0 + i) * 5.0
		var koi: Color = [Color("e2553d"), Color("f0b070"), Color("e9e4da")][i]
		draw_colored_polygon(PackedVector2Array([fish + Vector2(18, 0), fish + Vector2(40, -9 + wag), fish + Vector2(34, wag * 0.6), fish + Vector2(40, 9 + wag)]), Color(koi, 0.42))
		Art.ellipse(self, fish, Vector2(26, 8), Color(koi, 0.50))
		Art.ellipse(self, fish + Vector2(-4, -1), Vector2(9, 5), Color(1, 1, 1, 0.30))
	for r in _rings:
		var f: float = r["age"] / 0.9
		var ring := PackedVector2Array()
		for i in 25:
			ring.append(Vector2(_sx(r["x"]), y + 5) + Vector2.from_angle(TAU * i / 24.0) * Vector2(1.0, 0.3) * (34 + f * 74))
		draw_polyline(ring, Color(1, 1, 1, 0.6 * (1.0 - f)), 3)
	for i in range(maxi(0, on - 3), pads.size()):
		var x := _sx(pad_x(i))
		if x < -90 or x > w + 90:
			continue
		var p := pads[i]
		var low := _low(i)
		var tint := Color("4fa05f").lerp(Color("8a8f4a"), clampf(float(p["wet"]) / SINK[level], 0.0, 1.0) if i == on else 0.0)
		if i < on:
			tint = Color("4b8f6a")
		_leaf(self, Vector2(x, y + low), p["r"], tint, p["flower"], true)
		if i > on:      # 正中央的靶心
			Art.ellipse(self, Vector2(x, y + low), Vector2(float(p["r"]) * CENTER, float(p["r"]) * CENTER * 0.30), Color(1, 1, 0.8, 0.34))
	for i in 3:      # 最前面的荷葉捲得比較快，畫面才有深度
		var x := fposmod(i * (w + 260) / 3.0 - cam * 1.5, w + 260) - 130
		_leaf(self, Vector2(x, h * 0.95 + i * 47 % 30), 82 + i * 12, Color("1f5a4e"), false)
	var at := Vector2(_sx(hero_world()), y + _low(on))
	if charge >= 0.0 and standing():
		_paint_aim(at)
	if stun > 0.0:
		if fmod(stun, 0.2) < 0.13:
			Art.hero(self, at, 1.05, [Vector2(-22, -14), Vector2(22, -14)], [], 1.0, -1, 0.0, true)
		return
	if air >= 0.0:
		var f := clampf(air / AIR, 0.0, 1.0)
		at.y = y - sin(f * PI) * (46 + _leap * 0.30)
		for i in 4:      # 衣袂帶起的風
			var back := maxf(0.0, f - 0.05 * (i + 1))
			draw_circle(Vector2(_sx(_from + _leap * back), y - 40 - sin(back * PI) * (46 + _leap * 0.30)), 8 - i * 1.6, Color(1, 1, 1, 0.32 - i * 0.07))
		Art.hero(self, at, 1.05, [Vector2(-34, -56), Vector2(34, -60)], [Vector2(-24, -8), Vector2(18, -18)], 1.0, 1 if combo >= 5 else 0, 8)
	elif charge >= 0.0:      # 蹲低蓄力
		var s := pingpong(charge / CHARGE, 1.0)
		Art.hero(self, at + Vector2(0, 3), 1.05 - 0.10 * s, [Vector2(-28, -26 - 8 * s), Vector2(-20, -30 - 8 * s)], [Vector2(-15, 0), Vector2(15, 0)], 1.0, 0, 4 + 5 * s)
	else:
		Art.hero(self, at, 1.05, [Vector2(-20, -36), Vector2(20, -38)], [Vector2(-11, 0), Vector2(12, 0)], 1.0, 1 if combo >= 5 else 0)
	var left: float = SINK[level] - float(pads[on]["wet"])
	if air < 0.0 and left < 1.0 and running():
		write("要沉了！", at + Vector2(0, -128), 24, BAD)


## 荷葉被踩下去多深：站越久越深，剛踩到會晃一下。
func _low(i: int) -> float:
	var p := pads[i]
	return float(p["dip"]) * sin(float(p["dip"]) * 9.0) * 5.0 + (pow(clampf(float(p["wet"]) / SINK[level], 0.0, 1.0), 2.0) * 16.0 if i == on else 0.0)


## 落點預覽：虛線弧和水面上的落點。
func _paint_aim(at: Vector2) -> void:
	var far := reach()
	for i in range(1, 12):
		var f := i / 12.0
		draw_circle(Vector2(at.x + far * f, water() - 30 - sin(f * PI) * (46 + far * 0.30)), 3.6, Color(1, 1, 1, 0.75))
	var x := _sx(hero_world() + far)
	var good := false
	for i in range(on + 1, pads.size()):
		good = good or absf(pad_x(i) - hero_world() - far) <= float(pads[i]["r"]) * CENTER
	var c := GOLD if good else Color.WHITE
	draw_line(Vector2(x, water() - 26), Vector2(x, water() - 4), Color(c, 0.9), 4)
	draw_colored_polygon(PackedVector2Array([Vector2(x - 10, water() - 14), Vector2(x + 10, water() - 14), Vector2(x, water() + 2)]), c)
