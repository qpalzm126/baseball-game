extends "res://scripts/dojo/drill.gd"
## 木人樁：跟著節奏打。四隻木手輪流亮起來，外圈縮到內圈的瞬間點那一邊。

const LEAD := 1.15               # 圈圈提早多久出現
const PERFECT := 0.06
const OK := 0.14
const PAD := 46.0
## 每小節四拍，一格半拍：數字是同時亮的木手，-1 休息。難度越高越後面的節奏型越常出現。
const BARS := [
	[0, -1, 1, -1, 2, -1, 3, -1],
	[0, -1, 1, -1, 0, -1, 1, -1],
	[2, -1, 2, -1, 3, -1, 3, -1],
	[0, -1, 3, -1, 1, 1, 2, -1],
	[0, 1, -1, 2, 3, -1, 0, -1],
	[2, 3, 2, -1, 0, 1, 0, -1],
	[0, 0, 1, 1, 2, 2, 3, -1],
	[0, 2, 1, 3, 0, 3, 1, 2],
]
const TUNE := [0, 4, 7, 9, 12, 9, 7, 4]      # 半音，五聲音階

var notes: Array[Dictionary] = []    # {"pad", "at"（該打的時間）, "hit"}
var _made := 0.0
var _bar := 0
var _beat := 0
var _next_beat := 0.0
var _hit := [0.0, 0.0, 0.0, 0.0]     # 每隻木手被打到的晃動
var _punch := 0.0
var _punch_pad := 0


func _begin() -> void:
	duration = 36.0
	par = [1000.0, 1250.0, 1500.0][level]
	hint = "圈圈縮到木手上時，點那一邊"
	_made = 1.2


## 半拍的長度，越後面越快。
func half_beat(at: float) -> float:
	return 60.0 / (92.0 + level * 12.0 + clampf(at / duration, 0.0, 1.0) * 26.0) * 0.5


func _make_bar() -> void:
	var top := mini(BARS.size() - 1, 2 + level + _bar / 3)
	var bar: Array = BARS[rng.randi_range(maxi(0, top - 4), top)]
	var flip := rng.randi_range(0, 3)      # 左右、上下對調，同一個節奏型也不會一樣
	for p: int in bar:
		if p >= 0 and _made < duration - 0.6:
			notes.append({"pad": p ^ flip, "at": _made})
		_made += half_beat(_made)
	_bar += 1


func _step(dt: float) -> void:
	while _made < minf(t + 4.0, duration):
		_make_bar()
	for i in 4:
		_hit[i] = maxf(0.0, _hit[i] - dt * 4.0)
	_punch = maxf(0.0, _punch - dt * 5.0)
	if t >= _next_beat:
		_next_beat = t + half_beat(t) * 2.0
		_beat += 1
		cue.emit("wood", 1.0 if _beat % 4 == 1 else 0.75)
	for n in notes:
		if t - n["at"] > OK:
			n["gone"] = true
			miss(pad(n["pad"]) + Vector2(0, -40), "漏掉", 3)
	notes = notes.filter(func(n: Dictionary) -> bool: return not n.has("gone"))


func _mid() -> Vector2:
	return Vector2(w * 0.5, h * (0.52 if h > w else 0.55))


## 0 左上、1 右上、2 左下、3 右下。
func pad(i: int) -> Vector2:
	var gap := Vector2(minf(w * 0.31, 190), minf(h * 0.13, 95))
	return _mid() + Vector2(gap.x * (1 if i & 1 else -1), gap.y * (1 if i & 2 else -1))


func pad_at(at: Vector2) -> int:
	return int(at.x > _mid().x) + 2 * int(at.y > _mid().y)


func _unhandled_key_input(event: InputEvent) -> void:
	# 鍵盤：Q W／A S 對應四隻木手，空白鍵打最近的那一隻
	if event is InputEventKey and event.pressed and not event.echo:
		var i := [KEY_Q, KEY_W, KEY_A, KEY_S, KEY_SPACE].find(event.keycode)
		if i >= 0:
			if i == 4 and not notes.is_empty():
				i = notes[0]["pad"]
			touch(pad(i % 4), true)
			touch(pad(i % 4), false)
			get_viewport().set_input_as_handled()


func _press(at: Vector2) -> void:
	var p := pad_at(at)
	_punch = 1.0
	_punch_pad = p
	var best := {}
	for n in notes:
		if n["pad"] == p and absf(n["at"] - t) <= OK and (best.is_empty() or n["at"] < best["at"]):
			best = n
	var spot := pad(p)
	if best.is_empty():
		cue.emit("thud", 1.3)
		# 只有明顯打錯才斷連擊，兩個音中間多點一下不罰
		if not notes.is_empty() and notes[0]["at"] - t < 0.3:
			miss(spot + Vector2(0, -40), "打錯了", 5)
		return
	notes.erase(best)
	_hit[p] = 1.0
	var perfect := absf(best["at"] - t) <= PERFECT
	hit(12 if perfect else 7, spot + Vector2(0, -40), "完美" if perfect else "", GOLD if perfect else GOOD)
	burst(spot, Color("d9ab72"), 12 if perfect else 5, 220, 4)
	cue.emit("wood", 1.5)
	cue.emit("pluck", pow(2.0, TUNE[combo % TUNE.size()] / 12.0))


func _paint_backdrop(c: CanvasItem) -> void:
	var y := h * 0.80
	var plank := w / 7.0
	for i in 7:
		Art.wood(c, Rect2(plank * i, 0, plank, y), Color("5b3f2c").darkened(0.05 * (i * 5 % 4)), 20 + i, false)
		c.draw_rect(Rect2(plank * i - 2, 0, 4, y), Color("1f140d"))
	for top: float in [0.0, 0.52]:      # 橫樑
		c.draw_rect(Rect2(0, h * top - 3, w, 34), Color("1f140d"))
		Art.wood(c, Rect2(0, h * top, w, 28), Color("6f4b31"), 40 + int(top * 10.0))
	# 圓窗外的夕陽
	var win := Vector2(w * 0.5, h * 0.22)
	var r := minf(110.0, h * 0.14)
	c.draw_circle(win, r + 13, Color("1f140d"))
	c.draw_circle(win, r + 9, Color("80573a"))
	c.draw_circle(win, r, Color("f4c58d"))
	c.draw_circle(win + Vector2(r * 0.28, -r * 0.1), r * 0.30, Color("ec7a52"))
	Art.ellipse(c, win + Vector2(0, r * 0.62), Vector2(r * 0.76, r * 0.24), Color("a97f7f"))
	Art.ellipse(c, win + Vector2(-r * 0.2, r * 0.76), Vector2(r * 0.52, r * 0.17), Color("6f5a66"))
	for i in 3:
		var u := (i - 1) * r * 0.5
		var half := sqrt(r * r - u * u)
		c.draw_line(win + Vector2(u, -half), win + Vector2(u, half), Color("4a3020"), 5)
		c.draw_line(win + Vector2(-half, u), win + Vector2(half, u), Color("4a3020"), 5)
	for side: float in [0.13, 0.87]:
		c.draw_line(Vector2(w * side, 0), Vector2(w * side, h * 0.2), Color("120c08"), 3)
		Art.lantern(c, Vector2(w * side, h * 0.23), 30, Color("dc2626"))
	# 地板越近越寬，窗戶的光灑在中間
	var at := y
	for i in 5:
		var tall := (h - y) * (0.12 + i * 0.04)
		Art.wood(c, Rect2(0, at, w, tall), Color("96683f").darkened(0.04 * (i % 2)), 60 + i)
		c.draw_rect(Rect2(0, at + tall - 2, w, 3), Color("4a301c"))
		c.draw_rect(Rect2(w * fmod(0.23 + i * 0.41, 1.0), at, 3, tall), Color("4a301c"))
		at += tall
	Art.ellipse(c, Vector2(w * 0.5, y + (h - y) * 0.45), Vector2(w * 0.36, (h - y) * 0.26), Color(1.0, 0.82, 0.52, 0.13))
	c.draw_rect(Rect2(0, y - 4, w, 12), Color(0, 0, 0, 0.30))


func _paint() -> void:
	var m := _mid()
	var floor_at := h * 0.84
	# 木人：柱子、頭和四隻手
	var wood := Color("a9713f")
	var sway := Vector2((_hit[1] + _hit[3] - _hit[0] - _hit[2]) * -5.0, 0)
	var tall := floor_at - m.y + 170
	var post := m + Vector2(-34, -170) + sway
	Art.ellipse(self, Vector2(m.x, floor_at + 2), Vector2(64, 13), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(post - Vector2(3, 0), Vector2(74, tall + 3)), Art.INK)
	draw_polygon(PackedVector2Array([post, post + Vector2(20, 0), post + Vector2(20, tall), post + Vector2(0, tall)]), PackedColorArray([wood, wood.lightened(0.22), wood.lightened(0.16), wood.darkened(0.1)]))
	draw_polygon(PackedVector2Array([post + Vector2(20, 0), post + Vector2(68, 0), post + Vector2(68, tall), post + Vector2(20, tall)]), PackedColorArray([wood.lightened(0.22), wood.darkened(0.35), wood.darkened(0.42), wood.lightened(0.16)]))
	for i in 6:
		var top := 84.0 + i * 53 % 7 * 24.0
		draw_line(post + Vector2(9 + i * 10, top), post + Vector2(8 + i * 10, minf(top + 90, tall)), Color(wood.darkened(0.45), 0.55), 2)
	for y: float in [-100.0, 40.0]:      # 麻繩
		draw_rect(Rect2(m + Vector2(-39, y - 3) + sway, Vector2(78, 18)), Art.INK)
		for i in 3:
			draw_rect(Rect2(m + Vector2(-37, y - 1 + i * 5) + sway, Vector2(74, 4)), Color("d8b67c").darkened(i * 0.12))
	Art.ellipse(self, m + Vector2(0, -170) + sway, Vector2(37, 13), Art.INK)
	Art.ellipse(self, m + Vector2(0, -170) + sway, Vector2(34, 10), wood.lightened(0.36))
	Art.ellipse(self, m + Vector2(2, -170) + sway, Vector2(19, 5), wood.lightened(0.16))
	var face := m + Vector2(0, -134) + sway
	for e: float in [-12.0, 12.0]:
		draw_line(face + Vector2(e - 6, -7 + e * 0.25), face + Vector2(e + 6, -7 - e * 0.25), Art.INK, 4)
		draw_circle(face + Vector2(e, 3), 3.5, Art.INK)
	draw_arc(face + Vector2(0, 22), 7, PI + 0.3, TAU - 0.3, 8, Art.INK, 3)
	for i in 4:
		var p := pad(i)
		var root := Vector2(m.x + (30 if i & 1 else -30), p.y + 10) + sway
		var end := p + Vector2(0, _hit[i] * 9)
		draw_line(root, end, Art.INK, 30)
		draw_line(root, end, wood.darkened(0.18), 24)
		draw_line(root + Vector2(0, -7), end + Vector2(0, -7), wood.lightened(0.15), 5)
		draw_circle(p + Vector2(0, 5), PAD, Color(0, 0, 0, 0.28))
		draw_circle(p, PAD - 2, Art.INK)
		draw_circle(p, PAD - 5, Color("a9743f").lightened(_hit[i] * 0.4))
		draw_circle(p + Vector2(-1, -2), PAD - 10, Color("e2b981").lightened(_hit[i] * 0.5))
		for r: float in [18.0, 27.0]:
			draw_arc(p, PAD - r, 0, TAU, 24, Color("a9743f", 0.8), 2)
	for n in notes:
		var left: float = n["at"] - t
		if left > LEAD:
			continue
		var p := pad(n["pad"])
		var f := clampf(left / LEAD, 0.0, 1.0)
		var c := GOLD if absf(left) <= PERFECT else Color.WHITE
		draw_circle(p, PAD - 5, Color("ef4444", 0.75 * (1.0 - f)))
		draw_arc(p, PAD + 92 * f, 0, TAU, 40, Color(c, 1.0 - f * 0.7), 6)
	# 拳頭從下面打過來
	for side in 2:
		var home := Vector2(w * (0.36 if side == 0 else 0.64), h * 0.93)
		var on := _punch if (_punch_pad & 1) == side else 0.0
		var at := home.lerp(pad(_punch_pad) + Vector2(0, 26), on)
		_paint_fist(Vector2(home.x, h + 40), at, 1.0 if side == 0 else -1.0)


## 自己的手：寬袖子、纏手帶、拳頭。inner 是大拇指在哪一邊。
func _paint_fist(from: Vector2, at: Vector2, inner: float) -> void:
	var dir := (at - from).normalized()
	var side := dir.orthogonal()
	var cuff := at - dir * minf(58.0, from.distance_to(at) * 0.5)
	for part: Array in [[4.0, Art.INK], [0.0, Art.ROBE]]:
		var o: float = part[0]
		draw_colored_polygon(PackedVector2Array([from + side * (34 + o), from - side * (34 + o), cuff - side * (23 + o) + dir * o, cuff + side * (23 + o) + dir * o]), part[1])
	draw_colored_polygon(PackedVector2Array([from + side * 34, from + side * 12, cuff + side * 9, cuff + side * 23]), Art.ROBE.darkened(0.16))
	draw_line(from - side * 8, cuff - side * 8, Art.ROBE.darkened(0.12), 3)
	draw_line(cuff - side * 23, cuff + side * 23, Color("1e3a8a"), 7)
	draw_line(cuff, at, Art.INK, 32)
	draw_line(cuff, at, Color("e7dcc6"), 26)
	for i in 3:
		var p := cuff.lerp(at, 0.2 + i * 0.22)
		draw_line(p - side * 13 + dir * 4, p + side * 13 - dir * 3, Color("b3a488"), 2)
	draw_circle(at, 29, Art.INK)
	draw_circle(at, 26, Art.SKIN)
	Art.ellipse(self, at + Vector2(0, 10), Vector2(22, 13), Color("e3ae83"))
	for i in 4:
		var p := at + Vector2(-16.5 + i * 11, -15 + absf(i - 1.5) * 3)
		draw_circle(p, 8.5, Art.INK)
		draw_circle(p, 6.8, Art.SKIN)
	Art.limb(self, at + Vector2(inner * 20, 4), at + Vector2(inner * 3, 7), 14, Art.INK)
	Art.limb(self, at + Vector2(inner * 20, 4), at + Vector2(inner * 3, 7), 10, Art.SKIN)
