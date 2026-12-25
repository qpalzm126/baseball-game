extends SceneTree
## 把每個小遊戲的畫面拍成選單用的小圖，存到 assets/dojo/。改過小遊戲的畫面後重跑一次：
##   godot --rendering-method gl_compatibility -s res://tools/make_dojo_pictures.gd
## 需要能開視窗（沒有螢幕的機器用 xvfb-run）。跑完再 --headless --import。

const Dojo := preload("res://scripts/dojo/dojo.gd")
const Art := preload("res://scripts/dojo/dojo_art.gd")
const Drill := preload("res://scripts/dojo/drill.gd")
const EventScene := preload("res://tools/dojo_event_scene.gd")
const SIZE := Vector2i(360, 200)

## [開始後幾秒拍, 左上角 x, y, 寬]，畫面是 1280 × 720。高度照 SIZE 的比例。
const SHOTS := {
	"chop": [0.6, 400, 175, 700], "breath": [0.8, 370, 415, 540], "run": [0.7, 60, 270, 560],
	"flies": [1.6, 480, 50, 660], "shuriken": [4.0, 230, 210, 880], "dummy": [0.5, 300, 52, 690],
	"lotus": [0.3, 90, 196, 660], "signs": [1.2, 370, 130, 560], "tribulation": [1.6, 330, 270, 640], "fishing": [0.3, 0, 180, 640],
}


func _init() -> void:
	await process_frame
	root.size = Vector2i(1280, 720)
	for d: Dictionary in Dojo.DRILLS + [Dojo.TRIBULATION, Dojo.FISHING]:
		var g: Drill = load(d["script"]).new()
		g.rng.seed = 4
		root.add_child(g)
		g.set_process(false)
		g.t = -0.01
		var shot: Array = SHOTS[d["id"]]
		for i in int(shot[0] * 60.0):
			g.advance(1.0 / 60.0)
		if d["id"] == "flies":      # 筷子伸出去
			g.touch(Vector2(g.w * 0.62, g.h * 0.32), true)
			g._pops.clear()
		if d["id"] == "lotus":      # 跳在半空中
			g.touch(Vector2.ZERO, true)
			for i in 30:
				g.advance(1.0 / 60.0)
			g.touch(Vector2.ZERO, false)
			for i in 16:
				g.advance(1.0 / 60.0)
		g.queue_redraw()
		await _save(d["id"], Rect2i(shot[1], shot[2], shot[3], shot[3] * SIZE.y / SIZE.x))
		g.queue_free()
		await process_frame
	for scene: Array in [["caves", CaveScene.new()], ["tourney", DuelScene.new()]]:
		root.add_child(scene[1])
		await _save(scene[0], Rect2i(0, 0, 1280, 1280 * SIZE.y / SIZE.x))
		scene[1].queue_free()
		await process_frame
	for e: Dictionary in Dojo.Encounter.LIST:
		var scene := EventScene.new()
		scene.id = e["id"]
		root.add_child(scene)
		scene.set_process(false)
		await _save("event_" + scene.id, Rect2i(320, 0, 960, 720), Vector2i(400, 300))
		scene.queue_free()
		await process_frame
	quit()


func _save(id: String, box: Rect2i, size := SIZE) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image().get_region(box)
	img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	img.save_webp("res://assets/dojo/%s.webp" % id, true, 0.86)


class CaveScene extends Drill:
	func _paint_backdrop(c: CanvasItem) -> void:
		c.draw_rect(Rect2(0, 0, w, h), Color("20262b"))
		for row in 7:
			for i in 12:
				Art.rock(c, Vector2(i * 92.0 - row % 2 * 46, row * 82.0 + 20), Vector2(62, 52), Color("4b5458").darkened(0.05 * (i * 7 % 4)), row * 20 + i, 0.8 if (i + row * 3) % 5 == 0 else 0.0)
		var mid := Vector2(w * 0.60, h * 0.74)
		Art.ellipse(c, mid + Vector2(0, -90), Vector2(192, 246), Art.INK)
		Art.ellipse(c, mid + Vector2(0, -84), Vector2(180, 232), Color("16110f"))
		for i in 6:
			c.draw_circle(mid + Vector2(0, -80), 170 - i * 24, Color(1.0, 0.72, 0.28, 0.09))
		c.draw_rect(Rect2(0, h * 0.74, w, h * 0.26), Color("2b2a27"))
		for i in 12:
			Art.rock(c, Vector2(i * 90.0, h * 0.79 + i % 3 * 12), Vector2(56, 20), Color("4b4a45"), 300 + i, 0.6)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		var mid := Vector2(w * 0.60, h * 0.76)
		draw_circle(mid + Vector2(0, -74), 86, Color(1.0, 0.85, 0.4, 0.28))
		Art.hero(self, mid, 1.9, [Vector2(-22, -14), Vector2(22, -14)], [], 1.0, 0, 0.0, true)


class DuelScene extends Drill:
	func _scenery() -> Dictionary:
		return {"sky_a": Color("8f1d2c"), "sky_b": Color("f3a35c"), "sun": Vector3(0.6, 0.42, 92), "sun_color": Color("ffd98a"),
			"far_color": Color("8a4350"), "near_color": Color("4a2233"), "mist": Color("e08a5a"), "hills": 0.72, "rise": 0.28,
			"ground": 0.72, "ground_a": Color("8d5a44"), "ground_b": Color("4a2b2a"), "seed": 0.3}

	func _paint_backdrop(c: CanvasItem) -> void:
		for i in 5:
			var at := Vector2(w * (0.12 + i * 0.22), h * 0.74)
			c.draw_line(at, at + Vector2(0, -250), Art.INK, 9)
			c.draw_line(at, at + Vector2(0, -250), Color("80573a"), 5)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(4, -246), at + Vector2(76, -232), at + Vector2(62, -196), at + Vector2(80, -164), at + Vector2(4, -150)]), Art.INK)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(6, -241), at + Vector2(70, -228), at + Vector2(57, -196), at + Vector2(73, -168), at + Vector2(6, -155)]), Color("b91c1c") if i % 2 else Color("1d4ed8"))
			c.draw_circle(at + Vector2(32, -198), 15, Color("fbbf24"))

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for side: float in [-1.0, 1.0]:
			var at := Vector2(w * 0.6 + side * 150, h * 0.88)
			Art.ellipse(self, at + Vector2(0, 4), Vector2(70, 12), Color(0, 0, 0, 0.35))
			Art.hero(self, at, 2.3, [Vector2(-side * 30, -52), Vector2(-side * 14, -38)], [Vector2(-17, 0), Vector2(17, 0)], -side, 0, -side * 6)
