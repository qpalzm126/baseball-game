extends "res://scripts/dojo/drill.gd"
## 奇遇的插圖，一個 id 一張（見 scripts/dojo/encounter.gd）。只給 make_dojo_pictures.gd 拍照用，不進遊戲。
## 畫面是 960 × 540，主角站在右邊三分之二，左邊留給淡出。

const DAY := {"sky_a": Color("84bfd8"), "sky_b": Color("eef4e2"), "sun": Vector3(0.82, 0.18, 36), "sun_color": Color("fff0bd"),
	"far_color": Color("9ebcc4"), "near_color": Color("5f8d7c"), "mist": Color("e4efe0"), "hills": 0.66, "rise": 0.34,
	"ground": 0.66, "ground_a": Color("9cb573"), "ground_b": Color("5a7a45")}
const DUSK := {"sky_a": Color("ec9a62"), "sky_b": Color("fde6c2"), "sun": Vector3(0.80, 0.24, 44), "sun_color": Color("e9573c"),
	"far_color": Color("b98f8d"), "near_color": Color("6d5e66"), "mist": Color("f8d5b0"), "hills": 0.66, "rise": 0.32,
	"ground": 0.66, "ground_a": Color("b08a5c"), "ground_b": Color("6e5237")}
const NIGHT := {"sky_a": Color("0d1530"), "sky_b": Color("3b4a7a"), "sun": Vector3(0.80, 0.22, 44), "sun_color": Color("fdf0cd"), "stars": 1.0,
	"far_color": Color("3c4a78"), "near_color": Color("18213f"), "mist": Color("46568a"), "hills": 0.68, "rise": 0.34,
	"ground": 0.68, "ground_a": Color("48557c"), "ground_b": Color("20294a")}
const SKY := {"beggar": DUSK, "cat": DAY, "chess": DAY, "ghost": NIGHT, "peddler": DUSK, "bridge": DAY, "well": NIGHT, "scroll": DAY,
	"monkey": DAY, "tea": DUSK, "umpire": DUSK, "waterfall": DAY, "kid": DAY, "mirror": NIGHT}
const STAND := [Vector2(-12, 0), Vector2(14, 0)]

var id := ""


func _scenery() -> Dictionary:
	var look: Dictionary = SKY[id].duplicate()
	look["seed"] = fmod(absi(hash(id)) * 0.137, 1.0)
	if id == "mirror":
		look["ground"] = 2.0
	return look


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	call("_" + id)


func _shadow(at: Vector2, r: float) -> void:
	Art.ellipse(self, at, Vector2(r, r * 0.16), Color(0, 0, 0, 0.28))


func _box(box: Rect2, color: Color, line := 4.0) -> void:
	draw_rect(box.grow(line), Art.INK)
	Art.wood(self, box, color, int(box.position.x), box.size.x > box.size.y)


func _poly(points: Array, color: Color, line := 5.0) -> void:
	var pts := PackedVector2Array(points)
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, Art.INK, line)


## 球棒：從握把到棒頭。
func _bat(from: Vector2, to: Vector2, wide := 13.0) -> void:
	draw_line(from, to, Art.INK, wide + 7)
	draw_line(from.lerp(to, 0.45), to, Color("d29a58"), wide)
	draw_line(from, from.lerp(to, 0.5), Color("d29a58"), wide * 0.6)
	draw_circle(to, wide * 0.5, Color("d29a58"))
	draw_circle(from, wide * 0.55, Color("8a5a2c"))
	draw_line(from.lerp(to, 0.5), from.lerp(to, 0.95), Color("f0c68d"), wide * 0.22)


func _baseball(at: Vector2, r: float) -> void:
	draw_circle(at, r + 3, Art.INK)
	draw_circle(at, r, Color("fbf8ef"))
	for e: float in [-1.0, 1.0]:
		draw_arc(at + Vector2(e * r * 1.15, 0), r * 0.75, PI * 0.5 + e * PI * 0.5 - 0.8, PI * 0.5 + e * PI * 0.5 + 0.8, 10, Color("dc2626"), r * 0.12)


func _beggar() -> void:
	_poly([Vector2(330, 150), Vector2(560, 60), Vector2(790, 40), Vector2(930, 130), Vector2(900, 160), Vector2(360, 176)], Color("5e5650"))
	for i in 9:
		draw_line(Vector2(400 + i * 58, 100 + absf(i - 5) * 6), Vector2(385 + i * 62, 164), Color("3d3733"), 4)
	draw_rect(Rect2(410, 172, 450, 210), Color("3a2c25"))
	for x: float in [404, 610, 838]:
		_box(Rect2(x, 170, 28, 220), Color("8b3a2f"))
	for i in 5:      # 蜘蛛網
		draw_line(Vector2(838, 176), Vector2(838 - 70 * cos(i * 0.36), 176 + 70 * sin(i * 0.36)), Color(1, 1, 1, 0.45), 2)
	for r: float in [30, 52]:
		draw_arc(Vector2(838, 176), r, PI * 0.5, PI, 8, Color(1, 1, 1, 0.45), 2)
	Art.lantern(self, Vector2(520, 226), 24, Color("dc2626"))
	_shadow(Vector2(735, 470), 110)
	Art.master(self, Vector2(735, 470), 3.0, 0.4, Color("8a6f4e"))
	for p: Vector2 in [Vector2(700, 430), Vector2(752, 452), Vector2(728, 400)]:      # 補丁
		draw_rect(Rect2(p, Vector2(22, 20)), Color("b9986a"))
		draw_rect(Rect2(p, Vector2(22, 20)), Color("5b452c"), false, 2)
	_poly([Vector2(806, 342), Vector2(850, 330), Vector2(860, 380), Vector2(814, 392)], Color("2f5fb3"))      # 秘笈
	draw_rect(Rect2(822, 344, 12, 34), Color("f4ead0"))
	Art.ellipse(self, Vector2(590, 470), Vector2(40, 12), Art.INK)
	Art.ellipse(self, Vector2(590, 467), Vector2(34, 9), Color("c9d3df"))


func _cat() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(520, 356), Vector2(620, 356), Vector2(900, 540), Vector2(300, 540)]), Color("d8c08c", 0.8))
	for p: Array in [[380, 0.9], [860, 1.5], [940, 1.1]]:
		Art.pine(self, Vector2(p[0], 380), p[1], Color("3f7a55"))
	_shadow(Vector2(650, 486), 120)
	Art.cat(self, Vector2(650, 484), 4.2, 0.3)
	for i in 8:      # 發亮的東西
		var a := TAU * i / 8.0
		draw_line(Vector2(596, 372) + Vector2.from_angle(a) * 26, Vector2(596, 372) + Vector2.from_angle(a) * 42, Color("fde047"), 5)
	draw_circle(Vector2(596, 372), 40, Color(1, 0.9, 0.3, 0.25))
	draw_circle(Vector2(596, 372), 17, Art.INK)
	draw_circle(Vector2(596, 372), 13, Color("fde047"))


func _chess() -> void:
	Art.pine(self, Vector2(690, 420), 3.6, Color("3b7250"))
	for x: float in [545, 855]:
		_shadow(Vector2(x, 476), 80)
	Art.master(self, Vector2(545, 474), 2.5, 0.0, Color("2f7a68"), false)
	Art.master(self, Vector2(855, 474), 2.5, 2.0, Color("9a4a3a"), false)
	_shadow(Vector2(700, 500), 130)
	_box(Rect2(655, 420, 90, 74), Color("8f8a80"))
	_poly([Vector2(604, 398), Vector2(796, 398), Vector2(820, 430), Vector2(580, 430)], Color("e2bd7c"))
	_poly([Vector2(700, 402), Vector2(746, 413), Vector2(700, 426), Vector2(654, 413)], Color("7fa65a"), 2)      # 內野
	for p: Array in [[700, 404, 1], [746, 413, 1], [654, 413, 1], [700, 424, 0], [620, 412, 0], [782, 410, 0], [776, 422, 1]]:
		Art.ellipse(self, Vector2(p[0], p[1]), Vector2(9, 5), Art.INK)
		Art.ellipse(self, Vector2(p[0], p[1] - 2), Vector2(8, 4.4), Color("f8fafc") if p[2] else Color("33415a"))


func _ghost() -> void:
	draw_circle(Vector2(768, 119), 88, Color(1, 0.96, 0.8, 0.10))
	_shadow(Vector2(560, 474), 90)
	Art.hero(self, Vector2(560, 470), 2.4, [Vector2(-18, -40), Vector2(20, -44)], STAND, 1.0)
	for i in 3:      # 影子揮棒
		draw_arc(Vector2(790, 330), 150 - i * 16, -2.5, -0.2, 24, Color(0.75, 0.85, 1.0, 0.36 - i * 0.09), 12)
	for g: Array in [[14, 0.16], [0, 0.55]]:
		var tone := Color(0.72, 0.82, 1.0, g[1])
		var o := Vector2(790 + g[0], 470)
		draw_circle(o + Vector2(0, -170), 40, tone)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-30, -134), o + Vector2(30, -134), o + Vector2(38, -60), o + Vector2(20, -10), o + Vector2(6, -34), o + Vector2(-10, -4), o + Vector2(-26, -36), o + Vector2(-42, -12)]), tone)
		draw_line(o + Vector2(10, -112), o + Vector2(-46, -128), tone, 18)
	draw_line(Vector2(744, 342), Vector2(650, 250), Color(0.8, 0.9, 1.0, 0.75), 13)
	for e: float in [-13.0, 13.0]:
		draw_circle(Vector2(786 + e, 300), 6, Color("1b2550"))


func _peddler() -> void:
	_shadow(Vector2(700, 494), 230)
	Art.master(self, Vector2(720, 440), 2.7, 1.0, Color("b0344a"), false)
	for x: float in [508, 868]:
		_box(Rect2(x, 150, 16, 330), Color("8a5a33"))
	for i in 8:      # 紅白棚子
		_poly([Vector2(490 + i * 51, 110), Vector2(541 + i * 51, 110), Vector2(541 + i * 51, 168), Vector2(515 + i * 51, 186), Vector2(490 + i * 51, 168)], Color("c62f3f") if i % 2 else Color("f7ecd9"), 3)
	_box(Rect2(492, 402, 408, 90), Color("9a6a3f"))
	for i in 5:
		var at := Vector2(544 + i * 76, 392)
		Art.ellipse(self, at + Vector2(0, 5), Vector2(34, 10), Art.INK)
		Art.ellipse(self, at + Vector2(0, 2), Vector2(30, 8), Color("e6ddc8"))
		for n in 6:
			var p := at + Vector2(-16 + n % 3 * 16 + n / 3 * 8 - 4, -6 - n / 3 * 13)
			draw_circle(p, 10, Art.INK)
			draw_circle(p, 8, Color("e11d48"))
			draw_circle(p + Vector2(-2.5, -3), 2.4, Color("fecdd3"))
	_poly([Vector2(620, 424), Vector2(770, 424), Vector2(770, 476), Vector2(620, 476)], Color("f7ecd9"), 3)
	_baseball(Vector2(695, 450), 18)


func _bridge() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(250, 540), Vector2(330, 356), Vector2(960, 356), Vector2(960, 540)]), Color("234a5c"))
	for i in 14:
		Art.ellipse(self, Vector2(420 + i * 97 % 520, 470 + i * 31 % 66), Vector2(44, 3), Color(1, 1, 1, 0.25))
	for side: Array in [[330, 11], [950, 30]]:
		for i in 5:
			Art.rock(self, Vector2(side[0] + (i % 2) * 24, 380 + i * 38), Vector2(72, 42), Color("7b8480"), side[1] + i, 0.9 if i == 0 else 0.0)
	draw_line(Vector2(300, 400), Vector2(960, 400), Art.INK, 50)
	Art.wood(self, Rect2(300, 380, 660, 40), Color("9a6a3f"), 3)
	draw_line(Vector2(300, 384), Vector2(960, 384), Color("8fb56b"), 5)
	Art.hero(self, Vector2(470, 380), 2.1, [Vector2(-20, -40), Vector2(22, -46)], STAND, 1.0)
	_bat(Vector2(776, 300), Vector2(860, 196), 14)
	Art.hero(self, Vector2(760, 380), 2.5, [Vector2(20, -38), Vector2(8, -34)], [Vector2(-20, 0), Vector2(20, 0)], -1.0)


func _well() -> void:
	Art.pine(self, Vector2(910, 400), 1.9, Color("2e5a4c"))
	for i in 4:
		draw_circle(Vector2(700, 380), 180 - i * 34, Color(0.45, 0.85, 1.0, 0.08))
	for x: float in [596, 788]:
		_box(Rect2(x, 170, 18, 220), Color("7a5232"))
	_poly([Vector2(556, 176), Vector2(700, 104), Vector2(846, 176)], Color("6a4a38"))
	draw_line(Vector2(700, 178), Vector2(700, 300), Color("cbb48a"), 5)
	_box(Rect2(676, 286, 48, 40), Color("9a6a3f"))
	_shadow(Vector2(700, 492), 170)
	for row in 3:
		for i in 6:
			Art.rock(self, Vector2(588 + i * 45 + row % 2 * 12, 410 + row * 32), Vector2(28, 20), Color("8490a0"), row * 9 + i, 0.6 if i % 3 == 0 else 0.0)
	Art.ellipse(self, Vector2(700, 388), Vector2(136, 30), Art.INK)
	Art.ellipse(self, Vector2(700, 386), Vector2(128, 25), Color("98a4b4"))
	Art.ellipse(self, Vector2(700, 389), Vector2(102, 17), Color("0c2238"))
	Art.ellipse(self, Vector2(700, 392), Vector2(70, 9), Color("7dd3fc", 0.6))
	Art.hero(self, Vector2(490, 480), 2.2, [Vector2(-12, -44), Vector2(18, -58)], STAND, 1.0)
	for i in 3:      # 回聲
		draw_arc(Vector2(700, 356), 34 + i * 26, -2.2, -0.94, 14, Color(0.7, 0.93, 1.0, 0.7 - i * 0.18), 6)


func _scroll() -> void:
	Art.pine(self, Vector2(900, 380), 2.1, Color("3f7a55"))
	for i in 7:      # 風
		var y := 90.0 + i * 47
		draw_polyline(PackedVector2Array([Vector2(330 + i * 40, y), Vector2(480 + i * 34, y - 14), Vector2(600 + i * 30, y + 6), Vector2(660 + i * 30, y - 6)]), Color(1, 1, 1, 0.5), 5)
	_shadow(Vector2(600, 474), 90)
	Art.hero(self, Vector2(600, 470), 2.5, [Vector2(-32, -62), Vector2(34, -76)], STAND, 1.0, 1)
	for p: Array in [[770, 190, 0.25, 1.5], [440, 130, -0.4, 0.8], [880, 330, 0.7, 0.7]]:
		draw_set_transform(Vector2(p[0], p[1]) * k, p[2], Vector2.ONE * p[3] * k)
		_poly([Vector2(-60, -72), Vector2(-20, -78), Vector2(24, -70), Vector2(60, -76), Vector2(60, 70), Vector2(20, 78), Vector2(-24, 70), Vector2(-60, 76)], Color("f6ead0"), 4)
		_baseball(Vector2(0, -16), 26)
		for i in 3:      # 握球的手指
			draw_line(Vector2(-14 + i * 14, -52), Vector2(-10 + i * 10, -20), Color("d99b72"), 9)
		for i in 3:
			draw_line(Vector2(-40, 30 + i * 14), Vector2(40 - i * 14, 30 + i * 14), Color("6b5a43"), 4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))


func _monkey() -> void:
	Art.pine(self, Vector2(740, 520), 4.4, Color("3f7a55"))
	draw_line(Vector2(560, 330), Vector2(950, 316), Art.INK, 30)
	draw_line(Vector2(560, 330), Vector2(950, 316), Color("5f4430"), 22)
	var fur := Color("8f5f38")
	var at := Vector2(760, 306)
	draw_arc(at + Vector2(70, -10), 50, -1.2, 1.8, 16, Art.INK, 19)
	draw_arc(at + Vector2(70, -10), 50, -1.2, 1.8, 16, fur, 12)
	_bat(at + Vector2(-50, -90), at + Vector2(-150, -196), 17)
	for e: float in [-1.0, 1.0]:
		Art.limb(self, at + Vector2(e * 26, -18), at + Vector2(e * 44, 4), 30, Art.INK)
		Art.limb(self, at + Vector2(e * 26, -18), at + Vector2(e * 44, 4), 22, fur)
		Art.limb(self, at + Vector2(e * 26, -78), at + Vector2(-50 + e * 6, -88 + e * 8), 27, Art.INK)
		Art.limb(self, at + Vector2(e * 26, -78), at + Vector2(-50 + e * 6, -88 + e * 8), 19, fur)
	Art.ellipse(self, at + Vector2(0, -50), Vector2(48, 54), Art.INK)
	Art.ellipse(self, at + Vector2(0, -50), Vector2(43, 49), fur)
	Art.ellipse(self, at + Vector2(-4, -44), Vector2(27, 34), Color("e8bd8d"))
	var head := at + Vector2(0, -132)
	for e: float in [-1.0, 1.0]:
		draw_circle(head + Vector2(e * 50, 0), 21, Art.INK)
		draw_circle(head + Vector2(e * 50, 0), 16, Color("e8bd8d"))
	draw_circle(head, 51, Art.INK)
	draw_circle(head, 46, fur)
	for e: float in [-1.0, 1.0]:
		Art.ellipse(self, head + Vector2(e * 16, -4), Vector2(21, 23), Color("f0cb9f"))
		Art.ellipse(self, head + Vector2(e * 15, -4), Vector2(6, 8), Art.INK)
		draw_circle(head + Vector2(e * 15 + 2, -7), 2.4, Color.WHITE)
	Art.ellipse(self, head + Vector2(0, 18), Vector2(29, 19), Color("f0cb9f"))
	_poly([head + Vector2(-17, 16), head + Vector2(17, 16), head + Vector2(8, 29), head + Vector2(-8, 29)], Color("9f1239"), 3)
	draw_line(head + Vector2(-12, 19), head + Vector2(12, 19), Color.WHITE, 5)
	Art.hero(self, Vector2(500, 512), 1.7, [Vector2(-26, -78), Vector2(28, -84)], STAND, 1.0, -1)


func _tea() -> void:
	for x: float in [470, 900]:
		_box(Rect2(x, 170, 18, 310), Color("8a5a33"))
	_poly([Vector2(430, 184), Vector2(520, 84), Vector2(850, 84), Vector2(946, 184)], Color("c9a45e"))
	for i in 12:
		draw_line(Vector2(530 + i * 28, 92), Vector2(452 + i * 42, 178), Color("8f6d33"), 4)
	_poly([Vector2(500, 196), Vector2(570, 196), Vector2(570, 306), Vector2(535, 290), Vector2(500, 306)], Color("2f7a4c"))      # 茶旗
	Art.ellipse(self, Vector2(535, 238), Vector2(18, 13), Color("f7ecd9"))
	draw_arc(Vector2(554, 236), 8, -1.4, 1.4, 8, Color("f7ecd9"), 5)
	_shadow(Vector2(780, 480), 110)
	Art.hero(self, Vector2(796, 440), 2.4, [Vector2(-34, -66), Vector2(24, -40)], STAND, -1.0, 1, 0.0, false, Color("3a2618"))      # 老闆娘
	_box(Rect2(640, 408, 280, 30), Color("9a6a3f"))
	for x: float in [660, 880]:
		_box(Rect2(x, 440, 18, 60), Color("8a5a33"))
	_poly([Vector2(852, 368), Vector2(900, 368), Vector2(908, 404), Vector2(844, 404)], Color("6b4a3a"))
	draw_arc(Vector2(910, 386), 12, -1.5, 1.5, 8, Art.INK, 5)
	for c: Array in [[610, 260, 0.5], [530, 344, -0.5], [690, 396, 0.0]]:      # 飛過來的茶碗
		draw_set_transform(Vector2(c[0], c[1]) * k, c[2], Vector2(k, k))
		_poly([Vector2(-27, -12), Vector2(27, -12), Vector2(15, 16), Vector2(-15, 16)], Color("e8eef4"), 4)
		Art.ellipse(self, Vector2(0, -12), Vector2(26, 7), Color("7fa65a"))
		draw_line(Vector2(-18, 2), Vector2(18, 2), Color("2f5fb3"), 3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	for i in 3:
		draw_arc(Vector2(560, 330), 130 + i * 14, -0.9, -0.3, 8, Color(1, 1, 1, 0.5), 4)


func _umpire() -> void:
	for e: float in [-1.0, 1.0]:
		draw_line(Vector2(700 + e * 60, 400), Vector2(700 + e * 260, 540), Color(1, 1, 1, 0.75), 7)
	_shadow(Vector2(730, 478), 120)
	Art.master(self, Vector2(730, 476), 3.4, 0.0, Color("334155"), false)
	_poly([Vector2(690, 342), Vector2(770, 342), Vector2(782, 400), Vector2(730, 424), Vector2(678, 400)], Color("1e293b"))      # 護胸
	for i in 3:
		draw_line(Vector2(690, 360 + i * 18), Vector2(770, 360 + i * 18), Color("64748b"), 4)
	Art.limb(self, Vector2(782, 340), Vector2(850, 270), 38, Art.INK)      # 舉手判好球
	Art.limb(self, Vector2(782, 340), Vector2(850, 270), 30, Color("475569"))
	draw_circle(Vector2(862, 254), 23, Art.INK)
	draw_circle(Vector2(862, 254), 19, Art.SKIN)
	draw_colored_polygon(PackedVector2Array([Vector2(676, 252), Vector2(784, 252), Vector2(776, 224), Vector2(730, 210), Vector2(684, 224)]), Color("111827"))
	draw_rect(Rect2(500, 210, 110, 150), Color(1, 1, 1, 0.16))      # 好球帶
	draw_rect(Rect2(500, 210, 110, 150), Color("fde68a"), false, 5)
	for i in 5:
		draw_circle(Vector2(400 + i * 36, 176 + i * 9), 8 + i * 1.5, Color(1, 1, 1, 0.12 + i * 0.07))
	_baseball(Vector2(604, 214), 21)


func _waterfall() -> void:
	draw_rect(Rect2(480, 0, 390, 470), Color("1a1512"))
	for i in 5:
		draw_circle(Vector2(676, 330), 190 - i * 32, Color(1.0, 0.72, 0.28, 0.09))
	_shadow(Vector2(690, 440), 90)
	Art.hero(self, Vector2(690, 432), 2.3, [Vector2(-22, -14), Vector2(22, -14)], [], 1.0, 0, 0.0, true)
	for i in 3:      # 打呼
		var p := Vector2(760 + i * 26, 270 - i * 38)
		var s := 10.0 + i * 5
		draw_polyline(PackedVector2Array([p, p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(s, s)]), Color("fde68a"), 5)
	for i in 22:
		var x := 476.0 + i * 18
		var open := absf(x - 680) < 120
		draw_rect(Rect2(x, 0, 19, 120 + i * 37 % 60 if open else 480), Color("bfe6ee") if i % 2 else Color("8cc9d8"))
	for i in 16:
		draw_rect(Rect2(480 + i * 61 % 380, i * 47 % 90, 5, 60), Color(1, 1, 1, 0.6))
	for i in 7:
		Art.rock(self, Vector2(440 - i % 2 * 30, 30 + i * 74), Vector2(76, 54), Color("5c6f6c"), 50 + i, 0.9 if i % 2 else 0.0)
		Art.rock(self, Vector2(906 + i % 2 * 26, 20 + i * 74), Vector2(76, 54), Color("56696a"), 70 + i, 0.9 if i % 3 == 0 else 0.0)
	draw_rect(Rect2(0, 470, w, 70), Color("3f93a6"))
	for i in 12:
		Art.ellipse(self, Vector2(330 + i * 57, 474 + i % 3 * 8), Vector2(38, 9), Color(1, 1, 1, 0.55))


func _kid() -> void:
	Art.pine(self, Vector2(930, 380), 1.7, Color("3f7a55"))
	_shadow(Vector2(560, 474), 100)
	Art.hero(self, Vector2(560, 470), 2.7, [Vector2(-22, -34), Vector2(26, -50)], STAND, 1.0, 1)
	_baseball(Vector2(640, 326), 16)
	_shadow(Vector2(780, 474), 80)
	Art.hero(self, Vector2(780, 470), 1.7, [Vector2(-18, -42), Vector2(-26, -52)], STAND, -1.0, 1)
	var g := Vector2(726, 384)      # 比頭還大的手套
	for i in 4:
		var a := -2.3 + i * 0.42
		Art.limb(self, g, g + Vector2.from_angle(a) * 56, 30, Art.INK)
	for i in 4:
		var a := -2.3 + i * 0.42
		Art.limb(self, g, g + Vector2.from_angle(a) * 56, 22, Color("a9622c"))
	Art.limb(self, g + Vector2(20, 0), g + Vector2(44, -30), 32, Art.INK)
	Art.limb(self, g + Vector2(20, 0), g + Vector2(44, -30), 24, Color("a9622c"))
	draw_circle(g, 40, Art.INK)
	draw_circle(g, 35, Color("a9622c"))
	draw_circle(g + Vector2(-2, -4), 23, Color("7c4218"))
	for i in 3:
		draw_line(g + Vector2(4 + i * 7, -40), g + Vector2(16 + i * 7, -26), Color("e8bd8d"), 3)


func _mirror() -> void:
	var top := 540 * 0.68
	draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)]), PackedColorArray([Color("6f82b8"), Color("6f82b8"), Color("16204a"), Color("16204a")]))
	for i in 8:
		Art.ellipse(self, Vector2(768 + sin(i * 2.0) * 10, top + 10 + i * 19), Vector2(46 - i * 3, 3), Color("fdf0cd", 0.6 - i * 0.05))
	var foot := Vector2(600, 372)
	for i in 4:
		Art.ellipse(self, foot + Vector2(0, 16), Vector2(110 + i * 46, 16 + i * 8), Color(1, 1, 1, 0.06))
	draw_set_transform(Vector2(0, (foot.y + 12) * 2) * k, 0.0, Vector2(k, -k * 0.92))      # 倒影慢半拍，姿勢不一樣
	Art.hero(self, Vector2(600, 392), 2.4, [Vector2(-34, -70), Vector2(34, -76)], STAND, 1.0, 1)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	draw_rect(Rect2(0, foot.y + 14, w, 170), Color(0.16, 0.23, 0.48, 0.42))
	for i in 7:
		Art.ellipse(self, Vector2(600 + sin(i * 1.7) * 40, foot.y + 34 + i * 20), Vector2(84 - i * 6, 2.4), Color(1, 1, 1, 0.22))
	Art.rock(self, foot + Vector2(0, 18), Vector2(100, 24), Color("5f6b8c"), 8, 0.5)
	Art.hero(self, foot, 2.4, [Vector2(-20, -38), Vector2(20, -38)], STAND, 1.0)
