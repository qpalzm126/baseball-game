extends "res://scripts/dojo/drill.gd"
## 靈池釣魚：看力道拋竿、等浮標沉下去時提竿，再按住收線、魚衝刺時放開。一次有四竿。
## 不計時，釣完四竿就結束；結果的 "fish" 是釣到的魚。

const Pond := preload("res://scripts/dojo/pond.gd")
const CASTS := 4
const BITE_TIME := 0.85          # 沉下去之後多久內要提竿
const REEL := 0.21               # 每秒收多少線（1 = 整段距離）
const HEAT := 0.5               # 收線時拉力上升的速度
const COOLING := 0.75

enum Step { AIM, FLY, WAIT, BITE, FIGHT, SHOW }

var step := Step.AIM
var casts := CASTS
var power := 0.0                 # 拋竿力道 0–1
var spot := 0
var clock := 0.0                 # 這個階段過了幾秒
var hooked := {}                 # {"id", "size"}
var line := 0.0                  # 魚離岸邊多遠，0 = 釣上來了
var strain := 0.0                # 釣線拉力，到 1 就斷
var dash := 0.0                  # 魚還要衝刺幾秒
var warn := 0.0                  # 衝刺前的水花
var slack := 0.0                 # 線鬆掉幾秒了
var caught: Array[Dictionary] = []
var _bite_at := 0.0
var _nibble := 0.0
var _next_dash := 0.0


func _begin() -> void:
	duration = 240.0
	par = 60.0
	hint = "點一下拋竿，拋越遠水越深"


func rod() -> Vector2:
	return Vector2(w * 0.2, h * 0.68)


## 力道對應到水面上的位置，越遠越高越小。
func water(p: float) -> Vector2:
	return Vector2(lerpf(w * 0.42, w * 0.72, p), lerpf(h * 0.70, h * 0.45, p))


func _go(s: Step) -> void:
	step = s
	clock = 0.0


func _step(dt: float) -> void:
	clock += dt
	match step:
		Step.AIM:
			power = pingpong(clock * 0.85, 1.0)
		Step.FLY:
			if clock >= 0.5:
				_go(Step.WAIT)
				_bite_at = rng.randf_range(1.6, 4.2)
				_nibble = rng.randf_range(0.6, 1.3)
				cue.emit("splash", 1.5)
				burst(water(power), Color("e0f2fe"), 8, 140, 4)
		Step.WAIT:
			_nibble -= dt
			if _nibble <= 0.0 and clock < _bite_at - 0.4:
				_nibble = rng.randf_range(0.8, 1.6)
				cue.emit("tick", 0.8)
			if clock >= _bite_at:
				hooked = Pond.draw(spot, 0.25 * level, rng)
				_go(Step.BITE)
				cue.emit("splash", 1.1)
				burst(water(power), Color.WHITE, 14, 200, 5)
		Step.BITE:
			if clock > BITE_TIME:
				miss(water(power), "跑掉了", 3)
				_finish_cast()
		Step.FIGHT:
			_fight(dt)
		Step.SHOW:
			if clock > 1.7:
				_finish_cast()


func pull() -> float:
	return Pond.RANKS[Pond.fish(hooked["id"])["rank"]]["pull"]


func _fight(dt: float) -> void:
	_next_dash -= dt
	if _next_dash <= 0.0 and dash <= 0.0 and warn <= 0.0:
		warn = 0.45
		cue.emit("tick", 0.6)
	if warn > 0.0:
		warn -= dt
		if warn <= 0.0:
			dash = rng.randf_range(0.7, 1.2)
			_next_dash = dash + rng.randf_range(1.3, 2.4) / pull()
			cue.emit("splash", 1.3)
	dash = maxf(0.0, dash - dt)
	if holding:
		line -= REEL * dt * (0.25 if dash > 0.0 else 1.0) / pull()
		strain += HEAT * pull() * (3.6 if dash > 0.0 else 1.0) * dt
		slack = 0.0
	else:
		line += (0.16 if dash > 0.0 else 0.03) * pull() * dt
		strain -= COOLING * dt
		slack = slack + dt if strain <= 0.0 else 0.0
	strain = maxf(0.0, strain)
	line = minf(line, 1.0)
	if strain >= 1.0:
		miss(_fish_at(), "線斷了！", 10)
		cue.emit("thud", 1.4)
		_finish_cast()
	elif slack > 1.6:
		miss(_fish_at(), "鬆線，跑掉了", 4)
		_finish_cast()
	elif line <= 0.0:
		var f := Pond.fish(hooked["id"])
		caught.append(hooked)
		points += Pond.price(f)
		combo += 1
		best_combo = maxi(best_combo, combo)
		cue.emit("gong", 1.2 + f["rank"] * 0.15)
		burst(rod() + Vector2(60, 0), Pond.RANKS[f["rank"]]["color"], 26, 320, 6)
		_go(Step.SHOW)


func _finish_cast() -> void:
	casts -= 1
	hooked = {}
	strain = 0.0
	if casts <= 0:
		end()
	else:
		_go(Step.AIM)


func _press(_at_pos: Vector2) -> void:
	match step:
		Step.AIM:
			spot = mini(2, int(power * 3.0))
			_go(Step.FLY)
			cue.emit("jump", 0.8)
		Step.WAIT:
			if clock > 0.35:
				miss(water(power), "太早提竿", 3)
				_finish_cast()
		Step.BITE:
			line = 0.62 + power * 0.28
			strain = 0.25
			dash = 0.0
			warn = 0.0
			slack = 0.0
			_next_dash = rng.randf_range(0.9, 1.6)
			_go(Step.FIGHT)
			pop("上鉤了！", water(power) + Vector2(0, -50), GOLD, 34)
			cue.emit("pluck", 1.3)


func result() -> Dictionary:
	var r := super()
	r["fish"] = caught
	return r


func _end_text() -> String:
	return "收竿！"


# ---------------------------------------------------------------- 畫面

func _fish_at() -> Vector2:
	return water(power).lerp(rod() + Vector2(90, 40), 1.0 - line) + Vector2(sin(t * 7.0) * 14.0 * (2.0 if dash > 0.0 else 1.0), 0)


static func paint_fish(c: CanvasItem, at: Vector2, s: float, f: Dictionary, known := true) -> void:
	var col: Color = f["color"] if known else Color("334155")
	var dark := col.darkened(0.25)
	match int(f["shape"]):
		1:
			for i in 9:
				var u := i / 8.0
				c.draw_circle(at + Vector2(lerpf(-46, 44, u), sin(u * 7.0) * 7.0) * s, lerpf(12, 4, u) * s, col)
			c.draw_line(at + Vector2(-34, -10) * s, at + Vector2(20, -12) * s, dark, 4 * s)
		2:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(20, 0) * s, at + Vector2(46, -18) * s, at + Vector2(46, 18) * s]), dark)
			c.draw_circle(at, 28 * s, col)
			c.draw_circle(at + Vector2(-4, 9) * s, 16 * s, col.lightened(0.25))
		3:
			for i in 6:
				var a := lerpf(0.1, 2.7, i / 5.0)
				c.draw_circle(at + Vector2(cos(a) * -26, 14 - sin(a) * 26) * s, lerpf(13, 6, i / 5.0) * s, col.lightened(0.08 * (i % 2)))
			for y: float in [-14.0, -4.0]:
				c.draw_line(at + Vector2(-30, 6) * s, at + Vector2(-52, y) * s, dark, 3 * s)
			c.draw_circle(at + Vector2(-51, 12) * s, 8 * s, dark)
		4:
			for i in 6:
				var x := -22.0 + i * 9.0
				c.draw_polyline(PackedVector2Array([at + Vector2(x, 6) * s, at + Vector2(x * 1.3, 20) * s, at + Vector2(x * 1.5 + 6, 28) * s]), dark if i % 2 else col, 7 * s)
			c.draw_circle(at + Vector2(0, -8) * s, 22 * s, col)
			c.draw_circle(at + Vector2(-8, 4) * s, 6 * s, col.lightened(0.3))
		_:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(24, 0) * s, at + Vector2(48, -17) * s, at + Vector2(48, 17) * s]), dark)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -12) * s, at + Vector2(10, -28) * s, at + Vector2(16, -8) * s]), dark)
			var body := PackedVector2Array()
			for i in 20:
				body.append(at + Vector2.from_angle(TAU * i / 20.0) * Vector2(34, 17) * s)
			c.draw_colored_polygon(body, col)
			c.draw_line(at + Vector2(-14, 6) * s, at + Vector2(20, 6) * s, col.lightened(0.35), 4 * s)
	if known:
		var eye := at + (Vector2(-46, -3) if int(f["shape"]) == 1 else (Vector2(-28, 2) if int(f["shape"]) == 3 else Vector2(-18, -5))) * s
		c.draw_circle(eye, 5 * s, Color.WHITE)
		c.draw_circle(eye + Vector2(-1, 0) * s, 2.6 * s, Color("0f172a"))


func _scenery() -> Dictionary:
	return {"sky_a": Color("ef9f86"), "sky_b": Color("fce9d2"), "sun": Vector3(0.7, 0.2, 30), "sun_color": Color("fff0c4"),
		"far_color": Color("b09bb0"), "near_color": Color("5d6f86"), "mist": Color("f8dccb"), "hills": 0.42, "rise": 0.20, "seed": 0.65}


func _paint_backdrop(c: CanvasItem) -> void:
	var top := h * 0.42
	for part: Array in [[top, h * 0.62, Color("e9bfae"), Color("6fa9b2")], [h * 0.62, h, Color("6fa9b2"), Color("1b5468")]]:
		c.draw_polygon(PackedVector2Array([Vector2(0, part[0]), Vector2(w, part[0]), Vector2(w, part[1]), Vector2(0, part[1])]), PackedColorArray([part[2], part[2], part[3], part[3]]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:      # 水面的橫紋：遠的細短、近的粗長
		var f := rng.randf()
		var y := lerpf(top + 3, h, f * f)
		var wide := lerpf(18, 120, f) * rng.randf_range(0.5, 1.2)
		Art.ellipse(c, Vector2(rng.randf() * w, y), Vector2(wide, lerpf(0.8, 2.6, f)), Color(Color("fdeedd") if i % 3 else Color("123f52"), rng.randf_range(0.10, 0.24)))
	for i in 12:      # 太陽的倒影
		Art.ellipse(c, Vector2(w * 0.7 + sin(i * 2.3) * 7, top + 6 + i * i * 1.5), Vector2(30 - i * 1.5, 1.6 + i * 0.12), Color("fff0c4", 0.62 - i * 0.045))
	for i in 5:      # 荷葉和荷花
		var at := Vector2(w * (0.62 + fmod(i * 0.19, 0.36)), h * (0.66 + i * 23 % 5 * 0.035))
		var r := 17.0 + i % 3 * 6
		Art.ellipse(c, at + Vector2(2, 4), Vector2(r, r * 0.36), Color(0.03, 0.15, 0.2, 0.4))
		Art.ellipse(c, at, Vector2(r, r * 0.36), Color("4f8557"))
		Art.ellipse(c, at + Vector2(-2, -1), Vector2(r * 0.74, r * 0.24), Color("76a96c"))
		c.draw_line(at, at + Vector2(r * 0.95, 1), Color("35603f"), 2)
		if i % 2 == 0:
			for n in 5:
				Art.ellipse(c, at + Vector2((n - 2) * 4.5, -7 - (2 - absi(n - 2)) * 2), Vector2(3.6, 7), Color("f7b6c4").lightened(0.12 * n))
	# 岸邊：土坡、草皮、石頭、蘆葦
	var land := PackedVector2Array([Vector2(0, h * 0.655), Vector2(w * 0.18, h * 0.672), Vector2(w * 0.30, h * 0.70), Vector2(w * 0.35, h * 0.755), Vector2(w * 0.345, h * 0.83), Vector2(w * 0.30, h * 0.92), Vector2(w * 0.28, h), Vector2(0, h)])
	c.draw_colored_polygon(Transform2D(0, Vector2(8, 5)) * land, Color(0.04, 0.16, 0.2, 0.40))
	c.draw_polygon(land, PackedColorArray([Color("93b06a"), Color("93b06a"), Color("8aa863"), Color("66854a"), Color("55733f"), Color("456035"), Color("3c5530"), Color("3f5a32")]))
	for i in 70:
		var y := lerpf(0.69, 0.99, rng.randf())
		var p := Vector2(rng.randf() * w * (0.26 if y > 0.85 else 0.30), h * y)
		c.draw_line(p, p + Vector2(rng.randf_range(-3, 3), -rng.randf_range(6, 13)), Color(Color("a9c47c") if i % 2 else Color("3c5a30"), 0.6), 2)
	for i in 6:
		Art.rock(c, Vector2(w * (0.345 - absf(i - 1.5) * 0.012), h * (0.735 + i * 0.047)), Vector2(17 + i % 3 * 6, 12 + i % 2 * 4), Color("8a8f8c"), 70 + i, 0.7)
	for i in 9:
		var root := Vector2(w * 0.34 + i * 5, h * (0.90 + i % 3 * 0.008))
		var tip := root + Vector2(6 + i * 5 - 18, -62 - i * 37 % 44)
		c.draw_polyline(PackedVector2Array([root, root.lerp(tip, 0.6) + Vector2(-4, 0), tip]), Color("4d6b3c") if i % 2 else Color("6f8f4f"), 3)
		if i % 3 == 0:
			Art.limb(c, tip, tip + Vector2(2, -13), 7, Color("7a4f2c"))
	Art.pine(c, Vector2(w * 0.06, h * 0.67), 1.5, Color("3f6b4d"))


func _paint() -> void:
	for i in 9:
		var y := h * (0.47 + i * 0.055)
		var x := fposmod(i * 173.0 + maxf(t, 0.0) * (8 + i * 2), w + 120) - 60
		draw_line(Vector2(x, y), Vector2(x + 46 + i * 6, y), Color(1, 1, 1, 0.20), 3)
	var me := rod()
	var bend := strain * 34.0 if step == Step.FIGHT else 0.0
	var tip := me + Vector2(92 - bend * 0.4, -128 + bend)
	if step == Step.AIM:
		tip = me + Vector2(40 - power * 70.0, -140)
	Art.hero(self, me, 1.25, [Vector2(14, -48), Vector2(24, -42)], [Vector2(-12, 0), Vector2(14, 0)], 1.0, 1 if step == Step.SHOW else 0, -4 * strain)
	var grip := me + Vector2(26, -56)
	draw_polyline(PackedVector2Array([grip, grip.lerp(tip, 0.5) + Vector2(-6, -bend * 0.5), tip]), Color("7a4f2c"), 6)
	match step:
		Step.FLY:
			var f := clampf(clock / 0.5, 0.0, 1.0)
			var at := tip.lerp(water(power), f) + Vector2(0, -sin(f * PI) * 90)
			draw_line(tip, at, Color(1, 1, 1, 0.8), 2)
			draw_circle(at, 7, Color("ef4444"))
		Step.WAIT, Step.BITE:
			var dip := 14.0 if step == Step.BITE else (5.0 * maxf(0.0, sin(_nibble * 20.0)) if _nibble < 0.25 else sin(t * 2.4) * 2.0)
			var at := water(power) + Vector2(0, dip)
			draw_line(tip, at, Color(1, 1, 1, 0.7), 2)
			for r in 2:
				draw_arc(water(power) + Vector2(0, 6), 14 + fposmod(t * 16.0 + r * 14, 28), 0, TAU, 24, Color(1, 1, 1, 0.25), 2)
			draw_circle(at, 8, Color.WHITE)
			draw_circle(at + Vector2(0, -3), 7, Color("ef4444"))
			if step == Step.BITE:
				write("！", at + Vector2(0, -36), 74, GOLD)
		Step.FIGHT:
			var at := _fish_at()
			draw_line(tip, at, Color(1, 1 - strain, 1 - strain, 0.9), 2.5)
			Art.ellipse(self, at + Vector2(0, 14), Vector2(38, 13), Color(0.05, 0.15, 0.25, 0.45))
			if warn > 0.0 or dash > 0.0:
				for i in 5:
					draw_circle(at + Vector2(sin(t * 23.0 + i * 1.7) * 38, -absf(cos(t * 17.0 + i)) * 26), 5, Color(1, 1, 1, 0.8))
			_paint_strain()
		Step.SHOW:
			_paint_catch()
	if step == Step.AIM:
		_paint_aim()
	_paint_tip()


func _paint_aim() -> void:
	var bar := Rect2(w * 0.5 - 160, h * (0.86 if h > w else 0.80), 320, 30)
	draw_rect(bar.grow(5), Color(0.06, 0.08, 0.14, 0.85))
	for i in 3:
		draw_rect(Rect2(bar.position + Vector2(bar.size.x * i / 3.0, 0), Vector2(bar.size.x / 3.0 - 2, bar.size.y)), [Color("5eead4"), Color("38bdf8"), Color("4f46e5")][i])
		write(Pond.SPOTS[i], bar.position + Vector2(bar.size.x * (i + 0.5) / 3.0, -14), 20)
	draw_rect(Rect2(bar.position.x + bar.size.x * power - 4, bar.position.y - 8, 8, bar.size.y + 16), Color.WHITE)


func _paint_strain() -> void:
	var bar := Rect2(w * 0.5 - 180, h * (0.86 if h > w else 0.80), 360, 26)
	draw_rect(bar.grow(5), Color(0.06, 0.08, 0.14, 0.85))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * minf(strain, 1.0), bar.size.y)), BAD if strain > 0.8 else (GOLD if strain > 0.5 else GOOD))
	write("拉力", bar.position + Vector2(0, -12), 19, Color.WHITE, -1)
	write("還有 %d 公尺" % ceili(line * 20.0), Vector2(bar.end.x, bar.position.y - 12), 19, Color.WHITE, 1)


func _paint_catch() -> void:
	var f := Pond.fish(hooked["id"])
	var rank: Dictionary = Pond.RANKS[f["rank"]]
	var mid := Vector2(w * 0.5, h * 0.36)
	var grow := minf(1.0, clock * 5.0)
	draw_circle(mid, 116 * grow, Color(0.04, 0.08, 0.14, 0.82))
	draw_arc(mid, 116 * grow, 0, TAU, 48, rank["color"], 5)
	paint_fish(self, mid + Vector2(0, -12), 1.5 * grow, f)
	write(f["name"], mid + Vector2(0, 54), 26, rank["color"])
	write("%s　%d 公分" % [rank["name"], hooked["size"]], mid + Vector2(0, 84), 19)


func _paint_tip() -> void:
	var text := ""
	match step:
		Step.WAIT:
			text = "等浮標沉下去⋯⋯"
		Step.BITE:
			text = "快點！"
		Step.FIGHT:
			text = "魚在衝，放開！" if dash > 0.0 or warn > 0.0 else "按住收線"
	if text != "":
		write(text, Vector2(w * 0.5, h * 0.95), 26, BAD if step == Step.FIGHT and (dash > 0.0 or warn > 0.0) else Color.WHITE)


## 釣魚不計時：上面改顯示剩幾竿。
func _paint_hud() -> void:
	write("剩 %d 竿" % maxi(casts, 0), Vector2(76, 46), 28, Color.WHITE, -1)
	write("釣到 %d 條" % caught.size(), Vector2(w - 16, 46), 24, GOLD, 1)
	if t < 0.0:
		write(hint, Vector2(w * 0.5, h * 0.36), 24)
		write(str(ceili(-t / 0.6)), Vector2(w * 0.5, h * 0.36 + 100), 80, GOLD)
	elif _over or _outro > 0.0:
		write(_end_text(), Vector2(w * 0.5, h * 0.42), 60, GOLD)
