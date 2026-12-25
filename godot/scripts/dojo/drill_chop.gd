extends "res://scripts/dojo/drill.gd"
## 劈柴（力量／球速）：指針來回擺，停在綠色區就劈開，正中金色區最多分。越劈越快，貓坐上來時不能劈。

const WOOD := [
	{"name": "松木", "hits": 1, "zone": 0.115, "color": Color("c08a52")},
	{"name": "硬橡木", "hits": 2, "zone": 0.095, "color": Color("8a5a33")},
	{"name": "鐵木", "hits": 3, "zone": 0.075, "color": Color("5b6472")},
]
const CAT_STAY := 1.5

var needle := 0.0
var zone := 0.5
var zone_w := 0.1
var chopped := 0
var wood := {}
var hits_left := 1
var cat := 0.0                 # 貓還要坐多久
var wait := 0.0                # 劈完換下一塊的空檔
var _phase := 0.0
var _swing := 1.0              # 0 → 1：斧頭揮下的進度
var _split := 1.0              # 0 → 1：木頭飛開的進度
var _split_color := Color.WHITE
var _hurt := 0.0


func _begin() -> void:
	duration = 35.0
	par = [500.0, 490.0, 480.0][level]
	hint = "指針到綠色區時點一下"
	_next()


func _next() -> void:
	var r := rng.randf()
	var kind := 0
	if chopped >= 3 and r < 0.30 + level * 0.1:
		kind = 1
	if chopped >= 8 and r < 0.10 + level * 0.06:
		kind = 2
	wood = WOOD[kind]
	hits_left = wood["hits"]
	zone_w = wood["zone"] * (1.0 - level * 0.12)
	_move_zone()
	cat = CAT_STAY if chopped >= 4 and rng.randf() < 0.14 else 0.0
	if cat > 0.0:
		cue.emit("meow", 1.0)


func _move_zone() -> void:
	zone = rng.randf_range(0.18, 0.82)


func speed() -> float:
	return 0.95 + level * 0.2 + minf(chopped, 25) * 0.022


func _step(dt: float) -> void:
	_phase += speed() * dt
	needle = pingpong(_phase, 1.0)
	_swing = minf(1.0, _swing + dt * 7.0)
	_split = minf(1.0, _split + dt * 2.6)
	_hurt = maxf(0.0, _hurt - dt)
	if wait > 0.0:
		wait -= dt
		if wait <= 0.0 and hits_left <= 0:
			_next()
	elif cat > 0.0:
		cat -= dt
		if cat <= 0.0:
			hit(5, _log_at() + Vector2(0, -90), "貓走了", GOOD)


func _log_at() -> Vector2:
	return Vector2(w * 0.5 + 20, h * 0.66)


func _press(_at_pos: Vector2) -> void:
	if wait > 0.0:
		return
	_swing = 0.0
	var at := _log_at() + Vector2(0, -80)
	if cat > 0.0:
		miss(at, "喵！不可以！", 10)
		cue.emit("meow", 1.3)
		cat = 0.0
		wait = 0.7
		_hurt = 0.7
		return
	var off := absf(needle - zone)
	if off > zone_w:
		miss(at, "劈歪了")
		cue.emit("thud", 1.0)
		wait = 0.4
		_hurt = 0.4
		return
	var perfect := off < zone_w * 0.38
	hit(12 if perfect else 7, at, "正中" if perfect else "", GOLD if perfect else GOOD)
	cue.emit("chop", 1.1 if perfect else 0.95)
	cue.emit("pluck", _scale(combo))
	burst(_log_at() + Vector2(0, -40), wood["color"].lightened(0.2), 18 if perfect else 9)
	hits_left -= 1
	if hits_left <= 0:
		chopped += 1
		_split = 0.0
		_split_color = wood["color"]
		wait = 0.22
	else:
		_move_zone()
		wait = 0.08


## 連擊越高音越高（五聲音階）。
static func _scale(n: int) -> float:
	return pow(2.0, ([0, 2, 4, 7, 9][n % 5] + 12 * mini(n / 5, 1)) / 12.0)


func _scenery() -> Dictionary:
	return {"sky_a": Color("f3b877"), "sky_b": Color("fdebcf"), "sun": Vector3(0.78, 0.2, 34), "sun_color": Color("e8553a"),
		"far_color": Color("b79fa3"), "near_color": Color("5f7074"), "mist": Color("fbe3c4"), "hills": 0.6, "rise": 0.22,
		"ground": 0.6, "ground_a": Color("8fa869"), "ground_b": Color("4f6f3f"), "seed": 0.2}


func _paint_backdrop(c: CanvasItem) -> void:
	for x: float in [0.08, 0.2, 0.9]:
		Art.pine(c, Vector2(w * x, h * 0.62), 1.3, Color("3f6b4d"))
	# 柴堆
	for row in 3:
		for i in 4 - row:
			var at := Vector2(w * 0.8 + i * 26 + row * 13 - 30, h * 0.68 - row * 23)
			_log_end(c, at)
	for i in 5:
		Art.rock(c, Vector2(w * fmod(0.13 + i * 0.37, 1.0), h * (0.72 + i % 3 * 0.09)), Vector2(15 + i % 3 * 7, 9 + i % 3 * 3), Color("8b8f86"), 40 + i, 0.8)


## 木頭的切面：樹皮、年輪、一條裂縫。
func _log_end(c: CanvasItem, at: Vector2) -> void:
	c.draw_circle(at, 14, Color("3b2414"))
	c.draw_circle(at, 12.5, Color("8a5a33"))
	c.draw_circle(at, 10, Color("dcb07a"))
	for r: float in [7.0, 4.0]:
		c.draw_arc(at + Vector2(0.6, 0.4), r, 0, TAU, 18, Color("a97443"), 1.3)
	c.draw_line(at, at + Vector2(6, -5), Color("7a4f2c"), 1.4)
	c.draw_arc(at, 11.2, PI, PI * 1.6, 8, Color("b27b4a"), 2)


func _paint() -> void:
	var at := _log_at()
	Art.ellipse(self, at + Vector2(4, 42), Vector2(66, 13), Color(0, 0, 0, 0.24))
	Art.ellipse(self, at + Vector2(0, 38), Vector2(49, 13), Art.INK)
	draw_rect(Rect2(at + Vector2(-49, 0), Vector2(98, 38)), Art.INK)
	Art.ellipse(self, at + Vector2(0, 37), Vector2(46, 11), Color("5f3c20"))
	draw_polygon(PackedVector2Array([at + Vector2(-46, 0), at + Vector2(46, 0), at + Vector2(46, 38), at + Vector2(-46, 38)]), PackedColorArray([Color("94643a"), Color("5f3c20"), Color("4c2f19"), Color("7a4f2c")]))
	for i in 7:
		draw_line(at + Vector2(-38 + i * 13, 10), at + Vector2(-40 + i * 13, 28 + i % 3 * 6), Color("4c2f19"), 2)
	Art.ellipse(self, at, Vector2(49, 14), Art.INK)
	Art.ellipse(self, at, Vector2(46, 12), Color("d9b27c"))
	Art.ellipse(self, at, Vector2(33, 8), Color("c4955c"))
	Art.ellipse(self, at, Vector2(30, 7), Color("d9b27c"))
	if hits_left > 0 and not wood.is_empty():
		var c: Color = wood["color"]
		draw_rect(Rect2(at + Vector2(-25.5, -56), Vector2(51, 58)), Art.INK)
		draw_polygon(PackedVector2Array([at + Vector2(-23, -56), at + Vector2(23, -56), at + Vector2(23, 0), at + Vector2(-23, 0)]), PackedColorArray([c.lightened(0.14), c.darkened(0.22), c.darkened(0.30), c]))
		for i in 4:
			draw_line(at + Vector2(-15 + i * 10, -44 + i % 2 * 8), at + Vector2(-16 + i * 10, -10 - i % 3 * 7), Color(c.darkened(0.4), 0.7), 2)
		Art.ellipse(self, at + Vector2(0, -56), Vector2(25.5, 9), Art.INK)
		Art.ellipse(self, at + Vector2(0, -56), Vector2(23, 7), c.lightened(0.38))
		Art.ellipse(self, at + Vector2(1, -56), Vector2(12, 3.4), c.lightened(0.18))
		for i in int(wood["hits"]) - hits_left:
			draw_line(at + Vector2(-6 + i * 11, -58), at + Vector2(-2 + i * 11, -18), Art.INK, 4)
	if cat > 0.0:
		Art.cat(self, at + Vector2(0, -58), 1.0, t)
	if _split < 1.0:
		for side: float in [-1.0, 1.0]:
			_at(at + Vector2(side * (14 + _split * 120), -28 - sin(_split * PI) * 60 + _split * 40), side * _split * 3.0)
			draw_rect(Rect2(-11, -28, 22, 56), Color(_split_color, 1.0 - _split * _split))
		_base()
	# 揮斧：從頭上到木頭上
	var f := 1.0 - pow(1.0 - _swing, 2.0) if _swing < 0.5 else 1.0 - (_swing - 0.5) * 2.0
	var hand := Vector2(lerpf(6, 40, f), lerpf(-104, -46, f))
	var me := at + Vector2(-88, 34)
	Art.hero(self, me, 1.35, [hand + Vector2(-6, 6), hand], [Vector2(-14, 0), Vector2(16, 0)], 1.0, -1 if _hurt > 0.0 else (1 if combo >= 5 else 0), 4 * f)
	_at(me + hand * 1.35, lerpf(-0.9, 1.35, f))
	draw_line(Vector2(0, 16), Vector2(0, -64), Art.INK, 10)
	draw_line(Vector2(0, 14), Vector2(0, -62), Color("a16207"), 6)
	draw_line(Vector2(-1.5, 12), Vector2(-1.5, -60), Color("d08f2f"), 1.6)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -69), Vector2(26, -78), Vector2(31, -38), Vector2(-6, -47)]), Art.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-3, -66), Vector2(24, -74), Vector2(28, -42), Vector2(-3, -50)]), Color("94a3b8"))
	draw_colored_polygon(PackedVector2Array([Vector2(16, -71.5), Vector2(24, -74), Vector2(28, -42), Vector2(18, -45)]), Color("f1f5f9"))
	_base()
	_paint_gauge()


func _paint_gauge() -> void:
	var bar := Rect2(w * 0.5 - minf(w * 0.44, 280), h * 0.82, minf(w * 0.88, 560), 34)
	draw_rect(bar.grow(5), Color(0.06, 0.08, 0.14, 0.85))
	draw_rect(bar, Color(1, 1, 1, 0.14))
	var x := func(v: float) -> float: return bar.position.x + bar.size.x * clampf(v, 0.0, 1.0)
	if hits_left > 0 and cat <= 0.0:
		var a: float = x.call(zone - zone_w)
		draw_rect(Rect2(a, bar.position.y, x.call(zone + zone_w) - a, bar.size.y), Color("22c55e"))
		a = x.call(zone - zone_w * 0.38)
		draw_rect(Rect2(a, bar.position.y, x.call(zone + zone_w * 0.38) - a, bar.size.y), GOLD)
	var nx: float = x.call(needle)
	draw_rect(Rect2(nx - 4, bar.position.y - 12, 8, bar.size.y + 24), Color.WHITE)
	if hits_left > 0:
		write("貓在睡覺，等一下！" if cat > 0.0 else "%s%s" % [wood["name"], "　還要 %d 下" % hits_left if hits_left > 1 else ""],
			Vector2(w * 0.5, bar.end.y + 36), 22, GOLD if cat > 0.0 else Color.WHITE)
