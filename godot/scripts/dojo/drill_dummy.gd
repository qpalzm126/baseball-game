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
	Art.sky(c, w, h, Color("3b2a20"), Color("6b4a33"))
	var y := h * 0.80
	for i in 7:
		var x := w * i / 6.0
		c.draw_line(Vector2(x, 0), Vector2(x, y), Color("2a1d16"), 5)
	# 牆上的「武」字匾額用紅底金框代替，兩側掛燈籠
	for side: float in [0.13, 0.87]:
		c.draw_line(Vector2(w * side, 0), Vector2(w * side, h * 0.2), Color("1c130e"), 3)
		c.draw_circle(Vector2(w * side, h * 0.23), 40, Color(GOLD, 0.12))
		Art.ellipse(c, Vector2(w * side, h * 0.23), Vector2(24, 20), Color("dc2626"))
	c.draw_rect(Rect2(0, y, w, h - y), Color("8a6240"))
	for i in 5:
		c.draw_line(Vector2(0, y + (h - y) * i / 5.0), Vector2(w, y + (h - y) * i / 5.0), Color("74502f"), 3)


func _paint() -> void:
	var m := _mid()
	var floor_at := h * 0.84
	# 木人：柱子、頭和四隻手
	var wood := Color("a9713f")
	var sway := Vector2((_hit[1] + _hit[3] - _hit[0] - _hit[2]) * -5.0, 0)
	draw_rect(Rect2(m + Vector2(-34, -170) + sway, Vector2(68, floor_at - m.y + 170)), wood)
	draw_rect(Rect2(m + Vector2(-34, -170) + sway, Vector2(16, floor_at - m.y + 170)), wood.lightened(0.18))
	for y: float in [-100.0, 40.0]:
		draw_rect(Rect2(m + Vector2(-38, y) + sway, Vector2(76, 9)), Color("5b3a1f"))
	Art.ellipse(self, m + Vector2(0, -170) + sway, Vector2(34, 10), wood.lightened(0.3))
	var face := m + Vector2(0, -134) + sway
	for e: float in [-12.0, 12.0]:
		draw_line(face + Vector2(e - 6, -7 + e * 0.25), face + Vector2(e + 6, -7 - e * 0.25), Art.INK, 4)
		draw_circle(face + Vector2(e, 3), 3.5, Art.INK)
	draw_arc(face + Vector2(0, 22), 7, PI + 0.3, TAU - 0.3, 8, Art.INK, 3)
	for i in 4:
		var p := pad(i)
		var root := Vector2(m.x + (30 if i & 1 else -30), p.y + 10) + sway
		draw_line(root, p + Vector2(0, _hit[i] * 9), wood.darkened(0.15), 24)
		draw_circle(p, PAD, Color(0, 0, 0, 0.25))
		draw_circle(p, PAD - 5, Color("d9ab72").lightened(_hit[i] * 0.5))
		draw_arc(p, PAD - 14, 0, TAU, 28, Color("8a5a33"), 3)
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
		draw_line(Vector2(home.x, h + 30), at, Art.ROBE, 34)
		draw_circle(at, 25, Art.SKIN)
		for i in 3:
			draw_line(at + Vector2(-9 + i * 9, -20), at + Vector2(-9 + i * 9, -9), Art.SKIN.darkened(0.3), 2)
