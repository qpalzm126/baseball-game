extends Node3D
## 中外野的大計分板：線上得分、好壞球出局數，全壘打時整面閃字。
## 內容畫在離屏畫面上，只有改變時才重畫一次。

const WIDTH := 34.0
const HEIGHT := 12.75
const PIXELS := Vector2i(1024, 384)
const ScreenShader := preload("res://shaders/scoreboard.gdshader")

var _view: SubViewport
var _face: Face
var _screen: ShaderMaterial
var _flash_left := 0.0


class Face extends Control:
	const INK := Color(0.97, 0.98, 1.0)
	const DIM := Color(0.45, 0.52, 0.62)
	var count := [0, 0, 0]
	var data := {}
	var shout := ""
	var shout_color := Color.WHITE
	var lit := true

	func _draw() -> void:
		var f := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.025, 0.05))
		if shout != "":
			draw_rect(Rect2(Vector2.ZERO, size), shout_color if lit else Color(0.02, 0.04, 0.09))
			_text(f, shout, Vector2(size.x * 0.5, 236), 150, Color(0.03, 0.04, 0.08) if lit else shout_color)
			return
		if data.is_empty():
			_text(f, "BASEBALL", Vector2(size.x * 0.5, 170), 120, Color("fbbf24"))
			_count(f, 300.0)
			return
		var innings: int = maxi(int(data["innings"]), 3)
		var first := maxi(innings - 9, 0)      # 延長賽只留最近九局
		var shown := innings - first
		var cell := minf(62.0, 470.0 / shown)
		var x0 := 300.0
		for i in shown:
			_text(f, str(first + i + 1), Vector2(x0 + cell * (i + 0.5), 56), 34, DIM)
		for k in 3:
			_text(f, ["R", "H", "E"][k], Vector2(810.0 + k * 78.0, 56), 34, DIM)
		for t in 2:
			var y := 138.0 + t * 88.0
			draw_rect(Rect2(20, y - 60, 984, 78), Color(0.05, 0.08, 0.14))
			draw_rect(Rect2(20, y - 60, 10, 78), data["colors"][t])
			draw_string(f, Vector2(46, y - 2), data["names"][t], HORIZONTAL_ALIGNMENT_LEFT, 240, 54, INK)
			var line: Array = data["line"][t]
			for i in shown:
				if first + i < line.size():
					_text(f, str(line[first + i]), Vector2(x0 + cell * (i + 0.5), y - 2), 50, INK)
			_text(f, str(data["score"][t]), Vector2(810, y), 60, Color("fbbf24"))
			_text(f, str(data["hits"][t]), Vector2(888, y - 2), 50, INK)
			_text(f, str(data["errors"][t]), Vector2(966, y - 2), 50, INK)
		_count(f, 322.0)

	func _count(f: Font, y: float) -> void:
		var x := 170.0
		for k in 3:
			_text(f, ["B", "S", "O"][k], Vector2(x, y + 18), 54, DIM)
			for i in ([3, 2, 2] as Array)[k]:
				var on: bool = i < count[k]
				draw_circle(Vector2(x + 54.0 + i * 50.0, y), 19.0, ([Color("22c55e"), Color("facc15"), Color("ef4444")] as Array)[k] if on else Color(0.12, 0.16, 0.22))
			x += 290.0 if k == 0 else 240.0

	func _text(f: Font, s: String, at: Vector2, px: int, c: Color) -> void:
		draw_string(f, at - Vector2(500, 0), s, HORIZONTAL_ALIGNMENT_CENTER, 1000, px, c)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = SubViewport.new()
	_view.size = PIXELS
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	_face = Face.new()
	_face.size = PIXELS
	_view.add_child(_face)

	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.10, 0.12, 0.15)
	frame.roughness = 0.7
	var box := BoxMesh.new()
	box.size = Vector3(WIDTH + 1.6, HEIGHT + 1.6, 1.4)
	_part(box, frame, Vector3(0.0, 0.0, -0.8))
	for x in [-11.0, 11.0]:
		var leg := BoxMesh.new()
		leg.size = Vector3(1.4, 18.0, 1.0)
		_part(leg, frame, Vector3(x, -HEIGHT * 0.5 - 8.0, -1.0))
	# 外框的亮邊、頂上的燈和兩側的音響
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.16, 0.36, 0.78)
	trim.emission_enabled = true
	trim.emission = Color(0.05, 0.14, 0.36)
	var rail := BoxMesh.new()
	rail.size = Vector3(WIDTH + 2.4, 0.5, 1.8)
	for y: float in [-1.0, 1.0]:
		_part(rail, trim, Vector3(0.0, y * (HEIGHT * 0.5 + 0.95), -0.8))
	var speaker := BoxMesh.new()
	speaker.size = Vector3(2.4, HEIGHT - 1.0, 1.6)
	for x: float in [-1.0, 1.0]:
		_part(speaker, frame, Vector3(x * (WIDTH * 0.5 + 2.3), 0.0, -0.9))
	_screen = ShaderMaterial.new()
	_screen.shader = ScreenShader
	_screen.set_shader_parameter("face", _view.get_texture())
	var quad := QuadMesh.new()
	quad.size = Vector2(WIDTH, HEIGHT)
	_part(quad, _screen, Vector3.ZERO)


func _part(mesh: Mesh, material: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta / maxf(Engine.time_scale, 0.01)
	var lit := fmod(_flash_left, 0.7) > 0.35
	if _flash_left <= 0.0:
		_face.shout = ""
		_redraw()
	elif lit != _face.lit:
		_face.lit = lit
		_redraw()


## line 是 main 的線上得分資料；不是比賽（練習、全壘打大賽）就給空的。
func show_state(balls: int, strikes: int, outs: int, line: Dictionary) -> void:
	_face.count = [balls, strikes, outs]
	_face.data = line.duplicate(true)
	_redraw()


func flash(text: String, color: Color, seconds := 5.0) -> void:
	_face.shout = text
	_face.shout_color = color
	_face.lit = true
	_flash_left = seconds
	_redraw()


func _redraw() -> void:
	_face.queue_redraw()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
