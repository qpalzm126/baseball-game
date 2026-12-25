extends "res://scripts/dojo/drill.gd"
## 師父的暗號：師父像三壘教練一樣在身上比暗號，看完照順序點回去。
## 記對一輪就多一個動作，記錯就少一個。紅色的是假動作，不用點。

enum Phase { SHOW, ANSWER, REST }

const SPOTS := [                  # 位置（以師父的腰為原點、放大前的單位）和名字
	[Vector2(0, -196), "帽子"], [Vector2(0, -122), "鼻子"], [Vector2(-88, -52), "左肩"], [Vector2(88, -52), "右肩"],
	[Vector2(0, 8), "腰帶"], [Vector2(-62, 112), "左膝"], [Vector2(62, 112), "右膝"],
]
const TUNE := [12, 9, 4, 7, 0, 2, -3]
const REACH := 62.0              # 點在多近算點到
const LONGEST := 9

var phase := Phase.REST
var clock := 0.0                 # 這個階段過了多久
var signs: Array[Dictionary] = []      # {"spot", "fake"}
var answer: Array[int] = []      # 要點的順序
var at := 0                      # 示範到第幾個／點到第幾個
var length := 3
var round_no := 0

var _lit := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _lit_color := Color.WHITE
var _hands: Array[Vector2] = [Vector2(-70, 40), Vector2(70, 40)]
var _mood := 0


func _begin() -> void:
	duration = 45.0
	par = [330.0, 385.0, 430.0][level]
	length = 3 + level
	hint = "看師父比的順序，照著點回去"
	clock = 1.0


func beat() -> float:
	return maxf(0.34, 0.62 - level * 0.07 - round_no * 0.02)


func limit() -> float:
	return 2.2 + answer.size() * 0.75


func _next() -> void:
	round_no += 1
	signs.clear()
	answer.clear()
	var last := -1
	for i in length:
		var s := rng.randi_range(0, SPOTS.size() - 1)
		while s == last:
			s = rng.randi_range(0, SPOTS.size() - 1)
		last = s
		signs.append({"spot": s, "fake": false})
	# 第四輪（難度高就更早）開始混進假動作
	if round_no + level * 2 >= 4:
		var n := 1 if length < 6 else 2
		for _i in n:
			signs[rng.randi_range(1, signs.size() - 1)]["fake"] = true
	for s in signs:
		if not s["fake"]:
			answer.append(s["spot"])
	_enter(Phase.SHOW)


func _enter(p: Phase) -> void:
	phase = p
	clock = 0.0
	at = 0


func _step(dt: float) -> void:
	clock += dt
	for i in _lit.size():
		_lit[i] = maxf(0.0, _lit[i] - dt * 2.6)
	match phase:
		Phase.REST:
			if clock >= 1.0:
				_next()
		Phase.SHOW:
			if clock >= 0.35 + at * beat():
				if at >= signs.size():
					_enter(Phase.ANSWER)
					cue.emit("tick", 1.4)
					return
				var s := signs[at]
				_light(s["spot"], BAD if s["fake"] else GOLD)
				cue.emit("thud" if s["fake"] else "pluck", 1.0 if s["fake"] else _note(s["spot"]))
				at += 1
		Phase.ANSWER:
			if clock > limit():
				_wrong("太慢了")


func _note(spot_no: int) -> float:
	return pow(2.0, TUNE[spot_no] / 12.0)


func _light(i: int, color: Color) -> void:
	_lit[i] = 1.0
	_lit_color = color
	var side := 0 if SPOTS[i][0].x < 0.0 or (SPOTS[i][0].x == 0.0 and i % 2 == 0) else 1
	_hands[side] = SPOTS[i][0]
	_hands[1 - side] = Vector2(-70 if side == 1 else 70, 40)


func _wrong(text: String) -> void:
	miss(spot(answer[at]) + Vector2(0, -44), "%s，是%s" % [text, SPOTS[answer[at]][1]], 7)
	cue.emit("thud", 0.8)
	length = maxi(3, length - 1)
	_mood = -1
	_enter(Phase.REST)


func _press(p: Vector2) -> void:
	if phase != Phase.ANSWER:
		return
	var i := spot_at(p)
	if i < 0:
		return
	if i != answer[at]:
		_light(i, BAD)
		_wrong("不對")
		return
	_light(i, GOOD)
	cue.emit("pluck", _note(i))
	hit(5, spot(i) + Vector2(0, -44), "", GOOD)
	at += 1
	if at < answer.size():
		return
	var quick := clock < answer.size() * 0.6 + 0.6
	hit(answer.size() * (4 if quick else 3), spot(4) + Vector2(0, -90), "又快又對" if quick else "全對")
	burst(spot(1), GOLD, 18, 300)
	cue.emit("gong", 1.6)
	length = mini(LONGEST, length + 1)
	_mood = 1
	_enter(Phase.REST)


func _unhandled_key_input(event: InputEvent) -> void:
	# 鍵盤：數字鍵 1–7 對應由上到下、由左到右的位置
	if event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_7:
		touch(spot(event.keycode - KEY_1), true)
		touch(spot(event.keycode - KEY_1), false)
		get_viewport().set_input_as_handled()


func _zoom() -> float:
	return clampf((h - TOP - 90.0) / 400.0, 0.8, 1.45)


func _mid() -> Vector2:
	return Vector2(w * 0.5, TOP + 30 + 225.0 * _zoom() + maxf(0.0, h - TOP - 660.0) * 0.35)


func spot(i: int) -> Vector2:
	return _mid() + (SPOTS[i][0] as Vector2) * _zoom()


## 離點的地方最近的位置，太遠是 -1。
func spot_at(p: Vector2) -> int:
	var best := -1
	var near := REACH * _zoom()
	for i in SPOTS.size():
		var d := spot(i).distance_to(p)
		if d < near:
			near = d
			best = i
	return best


# ---------------------------------------------------------------- 畫面

func _scenery() -> Dictionary:
	return {"sky_a": Color("f2ae6d"), "sky_b": Color("fdeccd"), "sun": Vector3(0.8, 0.2, 34), "sun_color": Color("e8593d"),
		"far_color": Color("bd9488"), "near_color": Color("7a6a66"), "mist": Color("fbdcb8"), "hills": 0.70, "rise": 0.24, "seed": 0.8}


func _paint_backdrop(c: CanvasItem) -> void:
	var y := _mid().y + 120 * _zoom()
	for m: Array in [["ground", y / h], ["ground_a", Color("c08f62")], ["ground_b", Color("8f5f3a")]]:
		_ink.set_shader_parameter(m[0], m[1])
	_repaint_scenery()
	# 三壘壘包和教練區的白線
	c.draw_line(Vector2(w * 0.12, h), Vector2(w * 0.26, y + 10), Color(1, 1, 1, 0.8), 5)
	c.draw_line(Vector2(w * 0.26, y + 10), Vector2(w * 0.74, y + 10), Color(1, 1, 1, 0.8), 5)
	c.draw_line(Vector2(w * 0.74, y + 10), Vector2(w * 0.88, h), Color(1, 1, 1, 0.8), 5)


func _paint() -> void:
	var z := _zoom()
	var m := _mid()
	var bob := sin(t * 2.4) * 2.0
	_at(m, 0.0, Vector2(z, z))
	var robe := Color("6d3fc4")
	var dark := Color("43247f")
	Art.ellipse(self, Vector2(0, 176), Vector2(122, 16), Color(0, 0, 0, 0.26))
	for part: Array in [[6.0, Art.INK, Art.INK], [0.0, dark, dark.darkened(0.12)]]:
		var o: float = part[0]
		for side: float in [-1.0, 1.0]:
			Art.limb(self, Vector2(side * 24, 20), Vector2(side * 62, 112), 44 + o, part[1])
			Art.limb(self, Vector2(side * 62, 112), Vector2(side * 56, 162), 34 + o, part[2])
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(side * 34, 34), Vector2(side * 66, 106), dark.lightened(0.14), 5)      # 褲子的皺褶
		draw_arc(Vector2(side * 60, 108), 19, 0.4 if side > 0 else PI - 1.6, 1.6 if side > 0 else PI - 0.4, 8, dark.darkened(0.35), 3)
		for i in 3:
			draw_line(Vector2(side * 59 - 17, 132 + i * 10), Vector2(side * 59 + 17, 129 + i * 10), Color("d8cfe8"), 5)
		Art.ellipse(self, Vector2(side * 66, 172), Vector2(33, 15), Art.INK)
		Art.ellipse(self, Vector2(side * 66, 170), Vector2(29, 11), Color("38425a"))
		Art.ellipse(self, Vector2(side * 60, 166), Vector2(15, 4), Color("5d6a86"))
		draw_line(Vector2(side * 66 - 27, 178), Vector2(side * 66 + 27, 178), Color("d6d3c8"), 3)
	draw_colored_polygon(PackedVector2Array([Vector2(-64, -83), Vector2(64, -83), Vector2(74, -68), Vector2(59, 44), Vector2(-59, 44), Vector2(-74, -68)]), Art.INK)
	draw_polygon(PackedVector2Array([Vector2(-62, -79), Vector2(62, -79), Vector2(70, -67), Vector2(56, 40), Vector2(-56, 40), Vector2(-70, -67)]),
		PackedColorArray([robe.lightened(0.12), robe, robe.darkened(0.12), robe.darkened(0.30), robe.darkened(0.12), robe.lightened(0.06)]))
	draw_colored_polygon(PackedVector2Array([Vector2(-26, -79), Vector2(26, -79), Vector2(2, -24)]), Color("efe9f7"))
	for l: Array in [[Vector2(30, -80), Vector2(-14, 6)], [Vector2(-30, -80), Vector2(16, 6)]]:
		draw_line(l[0], l[1], Art.INK, 14)
		draw_line(l[0], l[1], Color("e6c15a"), 9)
	for f: Array in [[-48, -40, -38, -4], [46, -46, 36, -6], [-34, 22, -40, 38], [30, 22, 36, 38]]:
		draw_line(Vector2(f[0], f[1]), Vector2(f[2], f[3]), robe.darkened(0.34), 3)
	draw_rect(Rect2(-60, -3, 120, 23), Art.INK)
	draw_rect(Rect2(-57, 0, 114, 17), Color("e0a526"))
	draw_rect(Rect2(-57, 0, 114, 5), Color("f8d568"))
	for s: float in [-1.0, 1.0]:
		var end := Vector2(s * 15 + sin(t * 2.0) * 3, 62)
		draw_line(Vector2(0, 10), end, Art.INK, 13)
		draw_line(Vector2(0, 10), end, Color("e0a526"), 8)
	draw_circle(Vector2(0, 8), 15, Art.INK)
	draw_circle(Vector2(0, 8), 12, Color("3f9d74"))
	draw_circle(Vector2(-3, 5), 4, Color("a8e6c8"))
	# 頭：白眉、長鬍子、球帽
	var head := Vector2(0, -132 + bob)
	for s: float in [-1.0, 1.0]:
		draw_circle(head + Vector2(s * 51, 6), 13, Art.INK)
		draw_circle(head + Vector2(s * 51, 6), 10, Art.SKIN.darkened(0.08))
	draw_circle(head, 55, Art.INK)
	draw_circle(head, 52, Color("e3ae83"))
	Art.ellipse(self, head + Vector2(0, -3), Vector2(48, 47), Art.SKIN)
	var sway := sin(t * 1.7) * 5.0
	var beard := PackedVector2Array([Vector2(-42, 16), Vector2(-20, 25), Vector2(0, 21), Vector2(20, 25), Vector2(42, 16), Vector2(36, 48), Vector2(20, 76), Vector2(sway, 106), Vector2(-20, 76), Vector2(-36, 48)])
	var edge := PackedVector2Array()
	for p in beard:
		edge.append(head + (p - Vector2(0, 50)) * 1.07 + Vector2(0, 50))
	draw_colored_polygon(edge, Art.INK)
	draw_colored_polygon(Transform2D(0, head) * beard, Color("f4f2ee"))
	for i in 5:
		draw_line(head + Vector2(-24 + i * 12, 38), head + Vector2((-24 + i * 12) * 0.4 + sway * 0.7, 80 - absf(i - 2) * 8), Color("c4c0cc"), 2.5)
	draw_circle(head + Vector2(0, 11), 11, Color("d99b72"))
	draw_circle(head + Vector2(-1, 9), 9, Art.SKIN)
	for side: float in [-1.0, 1.0]:
		Art.ellipse(self, head + Vector2(side * 31, 13), Vector2(9, 6), Color("ef8a72", 0.45))
		var brow := head + Vector2(side * 38, -13 if _mood >= 0 else -4)
		draw_line(head + Vector2(side * 9, -9), brow, Art.INK, 12)
		draw_line(head + Vector2(side * 9, -9), brow, Color("f4f2ee"), 8)
		draw_line(brow, brow + Vector2(side * 7, 14), Color("f4f2ee"), 5)
		if _mood > 0 and phase == Phase.REST:
			draw_arc(head + Vector2(side * 20, 6), 7, PI, TAU, 8, Art.INK, 4)
		else:
			Art.ellipse(self, head + Vector2(side * 20, 3), Vector2(5, 6.5), Art.INK)
			draw_circle(head + Vector2(side * 20 + 1.8, 0.5), 2, Color.WHITE)
		draw_line(head + Vector2(side * 4, 24), head + Vector2(side * 36, 33), Color("c4c0cc"), 12)
		draw_line(head + Vector2(side * 4, 23), head + Vector2(side * 36, 31), Color.WHITE, 8)
	for part: Array in [[4.0, Art.INK], [0.0, Art.CAP]]:
		var cap := PackedVector2Array()
		for i in 17:
			cap.append(head + Vector2(0, -26) + Vector2.from_angle(PI + PI * i / 16.0) * (Vector2(54, 50) + Vector2.ONE * float(part[0])))
		draw_colored_polygon(cap, part[1])
	draw_arc(head + Vector2(0, -26), 43, PI + 0.35, PI + 1.05, 10, Art.CAP.lightened(0.42), 7)
	for x: float in [-24.0, 24.0]:
		draw_polyline(PackedVector2Array([head + Vector2(0, -75), head + Vector2(x * 0.8, -60), head + Vector2(x, -30)]), Art.CAP.darkened(0.25), 2.5)
	draw_circle(head + Vector2(0, -76), 5, Art.CAP.darkened(0.3))
	draw_circle(head + Vector2(0, -50), 13, Color("fbbf24"))
	draw_circle(head + Vector2(0, -50), 8, Art.CAP)
	Art.ellipse(self, head + Vector2(0, -27), Vector2(66, 14), Art.INK)
	Art.ellipse(self, head + Vector2(0, -28), Vector2(62, 10), Art.CAP.darkened(0.3))
	Art.ellipse(self, head + Vector2(0, -31), Vector2(50, 5), Art.CAP.darkened(0.05))
	# 手臂在最上面，比到哪裡手就到哪裡
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var to: Vector2 = _hands[side]
		var from := Vector2(s * 60, -62)
		var elbow := (from + to) * 0.5 + Vector2(s * 46, 14)
		var wrist := to + (elbow - to).normalized() * 18
		for part: Array in [[6.0, Art.INK, Art.INK], [0.0, robe.lightened(0.04), robe.lightened(0.10)]]:
			var o: float = part[0]
			Art.limb(self, from, elbow, 30 + o, part[1])
			Art.limb(self, elbow, wrist, 25 + o, part[2])
		var cross := (wrist - elbow).normalized().orthogonal()
		draw_line(from.lerp(elbow, 0.2) + Vector2(0, -8), from.lerp(elbow, 0.8) + Vector2(0, -8), robe.lightened(0.28), 4)
		draw_line(elbow + cross * 9, elbow.lerp(wrist, 0.5) + cross * 3, robe.darkened(0.25), 3)
		draw_line(wrist - cross * 15, wrist + cross * 15, Color("e6c15a"), 8)
		draw_circle(to, 20, Art.INK)
		draw_circle(to, 17, Art.SKIN)
		for i in 3:
			var finger := (to - wrist).normalized().rotated((i - 1) * 0.55)
			draw_line(to + finger * 6, to + finger * 15, Color("c98f66"), 2.5)
	_base()
	for i in SPOTS.size():
		var p := spot(i)
		if _lit[i] > 0.0:
			draw_circle(p, (34 + 16 * (1.0 - _lit[i])) * z, Color(_lit_color, _lit[i] * 0.55))
			draw_arc(p, (40 + 22 * (1.0 - _lit[i])) * z, 0, TAU, 32, Color(_lit_color, _lit[i]), 6)
		elif phase == Phase.ANSWER:
			draw_arc(p, 32 * z, 0, TAU, 32, Color(1, 1, 1, 0.75), 4)
	_paint_steps()


## 下方一排圓點：這一輪有幾個、點到第幾個，還有現在該看還是該點。
func _paint_steps() -> void:
	if t < 0.0:
		return
	# 橫拿時師父的腳會擋到，改放左邊空的地方
	var x := w * 0.5 if h > w else maxf(150.0, w * 0.17)
	var y := h - 34.0 if h > w else h * 0.5
	var text := "準備⋯⋯"
	if phase == Phase.SHOW:
		text = "看仔細" if not signs.any(func(s: Dictionary) -> bool: return s["fake"]) else "紅色是假動作"
	elif phase == Phase.ANSWER:
		text = "換你！"
		var f := clampf(1.0 - clock / limit(), 0.0, 1.0)
		draw_rect(Rect2(x - 120, y + 16, 240, 7), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(x - 120, y + 16, 240 * f, 7), GOOD if f > 0.3 else BAD)
		for i in answer.size():
			draw_circle(Vector2(x + (i - (answer.size() - 1) * 0.5) * 26, y), 9, GOOD if i < at else Color(0, 0, 0, 0.35))
	write(text, Vector2(x, y - 20), 24, GOLD if phase == Phase.ANSWER else Color.WHITE)
