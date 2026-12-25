extends TextureRect
## 選單後面的夜色山水：跟小遊戲用同一個水墨著色器，大小改變時才重畫一次，平常只是貼一張圖。

const InkShader := preload("res://shaders/ink.gdshader")
const InkNoise := preload("res://assets/stadium/ground_noise.png")
const LOOK := {
	"sky_a": Color("0a1220"), "sky_b": Color("13222f"), "stars": 0.4,
	"sun": Vector3.ZERO,
	"far_color": Color("192c3a"), "near_color": Color("0b1620"), "mist": Color("152734"),
	"hills": 0.94, "rise": 0.36, "seed": 0.15,
}

var _canvas := SubViewport.new()
var _ink := ShaderMaterial.new()


func _init() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_ink.shader = InkShader
	_ink.set_shader_parameter("noise_tex", InkNoise)
	for key: String in LOOK:
		_ink.set_shader_parameter(key, LOOK[key])
	var paper := ColorRect.new()
	paper.material = _ink
	paper.set_anchors_preset(PRESET_FULL_RECT)
	_canvas.disable_3d = true
	_canvas.add_child(paper)
	add_child(_canvas)
	texture = _canvas.get_texture()
	resized.connect(_repaint)


func _repaint() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var unit := minf(size.x, size.y) / 540.0
	var want := Vector2i(size / unit)
	_ink.set_shader_parameter("size", Vector2(want))
	if _canvas.size != want:
		_canvas.size = want
	_canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
