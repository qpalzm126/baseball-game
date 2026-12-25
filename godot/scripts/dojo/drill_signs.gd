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

func _paint_backdrop(c: CanvasItem) -> void:
	Art.sky(c, w, h, Color("f6c28b"), Color("fde9c8"))
	Art.sun(c, Vector2(w * 0.8, h * 0.2), 34, Color("ef6f4c"))
	Art.ridge(c, w, h, h * 0.56, 90, Color("b98f86"), 3)
	Art.ridge(c, w, h, h * 0.66, 60, Color("8f7a72"), 5)
	var y := _mid().y + 120 * _zoom()
	c.draw_rect(Rect2(0, y, w, h - y), Color("a5744a"))
	c.draw_rect(Rect2(0, y, w, 6), Color("c08f62"))
	# 三壘壘包和教練區的白線
	c.draw_line(Vector2(w * 0.12, h), Vector2(w * 0.26, y + 10), Color(1, 1, 1, 0.8), 5)
	c.draw_line(Vector2(w * 0.26, y + 10), Vector2(w * 0.74, y + 10), Color(1, 1, 1, 0.8), 5)
	c.draw_line(Vector2(w * 0.74, y + 10), Vector2(w * 0.88, h), Color(1, 1, 1, 0.8), 5)


func _paint() -> void:
	var z := _zoom()
	var m := _mid()
	var bob := sin(t * 2.4) * 2.0
	_at(m, 0.0, Vector2(z, z))
	var robe := Color("6d28d9")
	Art.ellipse(self, Vector2(0, 176), Vector2(110, 14), Color(0, 0, 0, 0.18))
	for side: float in [-1.0, 1.0]:
		Art.limb(self, Vector2(side * 24, 20), Vector2(side * 62, 112), 44, Color("4c1d95"))
		Art.limb(self, Vector2(side * 62, 112), Vector2(side * 56, 162), 34, Color("4c1d95"))
		Art.ellipse(self, Vector2(side * 66, 172), Vector2(30, 13), Art.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-66, -78), Vector2(66, -78), Vector2(54, 34), Vector2(-54, 34)]), robe)
	draw_line(Vector2(-30, -78), Vector2(8, 0), robe.lightened(0.25), 7)
	draw_line(Vector2(30, -78), Vector2(-8, 0), robe.lightened(0.25), 7)
	draw_line(Vector2(-55, 8), Vector2(55, 8), Color("fbbf24"), 18)
	draw_circle(Vector2(0, 8), 13, Color("b45309"))
	# 頭：白眉、長鬍子、球帽
	var head := Vector2(0, -132 + bob)
	draw_circle(head, 52, Art.SKIN)
	draw_colored_polygon(PackedVector2Array([head + Vector2(-34, 22), head + Vector2(34, 22), head + Vector2(16, 78), head + Vector2(0, 100), head + Vector2(-16, 78)]), Color.WHITE)
	draw_circle(head + Vector2(0, 10), 10, Art.SKIN.darkened(0.12))
	for side: float in [-1.0, 1.0]:
		draw_line(head + Vector2(side * 10, -8), head + Vector2(side * 34, -13 if _mood >= 0 else -4), Color.WHITE, 8)
		if _mood > 0 and phase == Phase.REST:
			draw_arc(head + Vector2(side * 20, 6), 7, PI, TAU, 8, Art.INK, 4)
		else:
			draw_circle(head + Vector2(side * 20, 3), 5, Art.INK)
		draw_line(head + Vector2(side * 4, 24), head + Vector2(side * 34, 32), Color.WHITE, 9)
	var cap := PackedVector2Array()
	for i in 15:
		cap.append(head + Vector2(0, -26) + Vector2.from_angle(PI + PI * i / 14.0) * Vector2(54, 56))
	draw_colored_polygon(cap, Art.CAP)
	Art.ellipse(self, head + Vector2(0, -28), Vector2(62, 10), Art.CAP.darkened(0.3))
	# 手臂在最上面，比到哪裡手就到哪裡
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var to: Vector2 = _hands[side]
		var from := Vector2(s * 60, -62)
		var elbow := (from + to) * 0.5 + Vector2(s * 46, 14)
		Art.limb(self, from, elbow, 30, robe.lightened(0.08))
		Art.limb(self, elbow, to + (elbow - to).normalized() * 16, 24, robe.lightened(0.14))
		draw_circle(to, 17, Art.SKIN)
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
