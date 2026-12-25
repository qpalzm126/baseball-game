extends "res://scripts/dojo/drill.gd"
## 瀑布打坐（接觸／控球）：按住吸氣、放開吐氣，讓氣珠留在流動的光帶裡。待越久「入定」加成越高。

const AHEAD := 2.6               # 看得到未來幾秒的光帶
const BEHIND := 0.9

var y := 0.5                     # 氣珠高度 0（下）– 1（上）
var vy := 0.0
var half := 0.13                 # 光帶半寬
var calm := 0.0                  # 連續待在光帶裡幾秒
var inside := false
var shove := 0.0                 # 還有幾秒漂流木會掉下來撞到
var shove_dir := 1.0
var _next_shove := 7.0
var _phase := 0.0
var _trail: Array[float] = []
var _tone := 0.0


func _begin() -> void:
	duration = 35.0
	par = [600.0, 570.0, 530.0][level]
	half = [0.135, 0.115, 0.095][level]
	hint = "按住往上、放開往下，留在光帶裡"
	_phase = rng.randf() * 10.0
	y = center(0.0)


func center(at: float) -> float:
	var u := maxf(at, 0.0) * (0.85 + level * 0.14) + _phase
	var grow := clampf(0.4 + at / 20.0, 0.4, 1.0)
	return 0.5 + (sin(u) * 0.2 + sin(u * 1.73 + 1.0) * 0.12) * grow


func _step(dt: float) -> void:
	vy += (2.5 if holding else -2.5) * dt
	vy *= exp(-2.2 * dt)
	y += vy * dt
	if y < 0.02 or y > 0.98:
		y = clampf(y, 0.02, 0.98)
		vy = 0.0
	_trail.append(y)
	if _trail.size() > 40:
		_trail.pop_front()
	_next_shove -= dt
	if _next_shove <= 0.0 and shove <= 0.0 and t < duration - 3.0:
		shove = 1.1
		shove_dir = -1.0 if rng.randf() < 0.5 else 1.0
		_next_shove = rng.randf_range(5.0, 7.5) - level
		cue.emit("tick", 0.6)
	if shove > 0.0:
		shove -= dt
		if shove <= 0.0:
			vy += shove_dir * (0.42 + level * 0.08)
			_shake = 7.0
			burst(_orb(), Color("e0f2fe"), 16)
			cue.emit("splash", 1.0)
	var off := absf(y - center(t))
	inside = off <= half
	if inside:
		calm += dt
		combo = int(calm)
		best_combo = maxi(best_combo, combo)
		points += (14.0 if off < half * 0.45 else 9.0) * combo_mult() * dt
		_tone -= dt
		if _tone <= 0.0:
			_tone = 1.0
			cue.emit("pluck", pow(2.0, [0, 4, 7, 9, 12][int(calm) % 5] / 12.0) * 0.75)
	else:
		if calm > 2.0:
			pop("分心了", _orb() + Vector2(0, -40), BAD)
			cue.emit("thud", 1.2)
			slip()
		calm = 0.0
		combo = 0


func _field() -> Rect2:
	return Rect2(0, TOP + 30, w, h * (0.52 if h > w else 0.42))


func _px(at: float) -> float:
	return w * remap(at, t - BEHIND, t + AHEAD, 0.0, 1.0)


func _py(v: float) -> float:
	var f := _field()
	return f.end.y - v * f.size.y


func _orb() -> Vector2:
	return Vector2(_px(t), _py(y))


func _scenery() -> Dictionary:
	return {"sky_a": Color("12303f"), "sky_b": Color("5d98a0"), "sun": Vector3.ZERO,
		"far_color": Color("3f7480"), "near_color": Color("143440"), "mist": Color("7fb4b9"), "hills": 0.62, "rise": 0.42, "seed": 0.55}


func _paint_backdrop(c: CanvasItem) -> void:
	var fall := _fall()
	c.draw_polygon(PackedVector2Array([fall.position, Vector2(fall.end.x, 0), fall.end, Vector2(fall.position.x, fall.end.y)]),
		PackedColorArray([Color("cfeef2"), Color("a9dbe4"), Color("6fb6c6"), Color("7fc3d0")]))
	for i in 26:      # 水簾裡深淺不一的水紋
		var x := fall.position.x + fmod(i * 67.0, fall.size.x)
		var y := fmod(i * 211.0, fall.size.y * 0.7)
		c.draw_rect(Rect2(x, y, 3 + i % 4 * 3, fall.size.y * (0.25 + i % 3 * 0.1)), Color(Color("3f8fa3") if i % 2 else Color.WHITE, 0.10))
	# 兩邊的山壁用石頭一塊一塊疊起來，越上面越後面
	var step := 62.0
	var rows := int(h * 0.96 / step) + 1
	for row in rows:
		var y := row * step
		var f := row / float(rows)
		for side: float in [-1.0, 1.0]:
			var edge := fall.position.x if side < 0 else fall.end.x
			var reach := edge if side < 0 else w - edge
			var top := h * (0.10 if side < 0 else 0.04)      # 山壁外側的高度，越往外越低
			for n in range(int(reach / 74.0) + 1, -1, -1):
				if y < top + n * 38.0 - 40.0 and n > 0:
					continue
				var id := row * 31 + n * 7 + (500 if side > 0 else 0)
				var jut := float(absi(hash(id)) % 22)
				var tone := Color("2c4650").lerp(Color("4c6468"), 0.25 + 0.45 * (1.0 - f)).darkened(0.05 * (absi(hash(id * 3)) % 4))
				Art.rock(c, Vector2(edge + side * (30 + n * 74 - jut), y + float(absi(hash(id * 5)) % 20)), Vector2(56, 44), tone, id, 0.8 if absi(hash(id * 7)) % 4 == 0 else 0.0)
	# 水潭
	c.draw_polygon(PackedVector2Array([Vector2(0, h * 0.9), Vector2(w, h * 0.9), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("63aebb"), Color("63aebb"), Color("1c5c6d"), Color("1c5c6d")]))
	for i in 12:
		Art.ellipse(c, Vector2(fmod(i * 97.0, w), h * 0.91 + fmod(i * 31.0, h * 0.08)), Vector2(34 + i % 4 * 12, 2.2), Color(1, 1, 1, 0.16))
	var seat := Vector2(w * 0.5, h * 0.89)
	Art.rock(c, seat + Vector2(-w * 0.36, 24), Vector2(66, 34), Color("50666b"), 901, 0.9)
	Art.rock(c, seat + Vector2(w * 0.38, 30), Vector2(74, 36), Color("4a5f66"), 902, 0.9)
	Art.rock(c, seat + Vector2(0, 26), Vector2(104, 36), Color("62777c"), 903)


func _fall() -> Rect2:
	return Rect2(w * 0.5 - 105, 0, 210, h * 0.92)


func _paint() -> void:
	var fall := _fall()
	for i in 26:
		var wide := 2.0 + i * 7 % 5 * 1.5
		var long := 60.0 + i % 5 * 46.0
		var sp := 420.0 + (i * 53 % 7) * 80.0
		var yy := fposmod(maxf(t, 0.0) * sp + i * 137.0, fall.size.y + long) - long
		var top := maxf(0.0, yy)
		draw_rect(Rect2(fall.position.x + 6 + fmod(i * 83.0, fall.size.x - 16), top, wide, minf(fall.end.y, yy + long) - top), Color(1, 1, 1, 0.16 + i % 3 * 0.09))
	var seat := Vector2(w * 0.5, h * 0.89)
	# 落到潭裡的水花和水氣
	for i in 14:
		var f := fposmod(maxf(t, 0.0) * 0.8 + i * 0.37, 1.0)
		draw_circle(Vector2(fall.position.x + fmod(i * 59.0, fall.size.x), h * 0.925 - f * 34), 9 + f * 16, Color(1, 1, 1, 0.20 * (1.0 - f)))
	if calm > 1.0:
		var glow := minf(calm / 10.0, 1.0)
		for i in 3:
			draw_circle(seat + Vector2(0, -48), 52 + i * 18 + sin(t * 3.0) * 4, Color(GOLD, 0.10 * glow))
	Art.hero(self, seat + Vector2(0, sin(maxf(t, 0.0) * 2.0) * 1.5 - minf(calm, 10.0)), 1.35, [Vector2(-22, -14), Vector2(22, -14)], [], 1.0, 0, 0.0, true)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			draw_circle(seat + Vector2(side * (38 + i * 9), 4 - fposmod(t * 60.0 + i * 23, 26)), 7 - i, Color(1, 1, 1, 0.45))
	if shove > 0.0:
		var py := lerpf(-40, seat.y - 90, 1.0 - shove / 1.1)
		_at(Vector2(w * 0.5, py), 0.35)
		draw_rect(Rect2(-44, -12, 88, 24), Color("8a5a33"))
		draw_circle(Vector2(44, 0), 12, Color("d9ab72"))
		_base()
	_paint_band()


func _paint_band() -> void:
	var f := _field()
	var dark := Color(0.02, 0.07, 0.11, 0.50)
	var clear := Color(dark, 0.0)
	draw_rect(f, dark)
	for e: Array in [[f.position.y - 34, f.position.y, clear, dark], [f.end.y, f.end.y + 34, dark, clear]]:
		draw_polygon(PackedVector2Array([Vector2(0, e[0]), Vector2(w, e[0]), Vector2(w, e[1]), Vector2(0, e[1])]), PackedColorArray([e[2], e[2], e[3], e[3]]))
	var col := GOLD if inside else Color("7dd3fc")
	var n := 40
	var prev := 0.0
	for i in n + 1:
		var at := t - BEHIND + (AHEAD + BEHIND) * i / n
		var c := center(at)
		var x := _px(at)
		if i > 0:
			var x0 := _px(at - (AHEAD + BEHIND) / n)
			for r: Array in [[1.0, 0.28], [0.45, 0.32]]:
				var hh: float = half * r[0]
				draw_colored_polygon(PackedVector2Array([Vector2(x0, _py(prev + hh)), Vector2(x, _py(c + hh)), Vector2(x, _py(c - hh)), Vector2(x0, _py(prev - hh))]), Color(col, r[1]))
			for e: float in [1.0, -1.0]:
				draw_line(Vector2(x0, _py(prev + half * e)), Vector2(x, _py(c + half * e)), Color(col.lightened(0.4), 0.75), 2.5)
		prev = c
	for i in _trail.size():
		var x := _px(t) - (_trail.size() - 1 - i) * w * 0.006
		draw_circle(Vector2(x, _py(_trail[i])), 2.0 + 9.0 * i / _trail.size(), Color(1, 1, 1, 0.25 * i / _trail.size()))
	var o := _orb()
	draw_circle(o, 24 + sin(t * 8.0) * 2, Color(col, 0.3))
	draw_circle(o, 15, Color.WHITE)
	draw_circle(o, 11, col)
	if shove > 0.0:
		var tip := o + Vector2(0, -shove_dir * 62)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-14, -shove_dir * 14), tip + Vector2(14, -shove_dir * 14)]), BAD)
		write("漂流木！", o + Vector2(0, -78 if shove_dir > 0 else 100), 22, BAD)
	elif calm >= 3.0:
		write("入定 %d 秒" % int(calm), Vector2(w * 0.5, f.position.y + 30), 24, GOLD)
