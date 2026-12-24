extends Node3D
## 揮棒的殘影與擊中瞬間的星芒。都用真實時間淡出，hit-stop 期間也看得到。

const TRAIL_TIME := 0.12
const BURST_TIME := 0.20
const BURST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float age = 0.0;      // 0–1
uniform float power = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.6);
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float grow = 1.0 - pow(1.0 - age, 3.0);
	float rays = pow(abs(cos(a * 4.0 + 0.4)), 14.0) + 0.6 * pow(abs(cos(a * 3.0 + 1.3)), 24.0);
	float star = rays * smoothstep(grow, grow * 0.25, r) * smoothstep(grow * 0.15 - 0.1, grow * 0.5, r + 0.05);
	float ring = smoothstep(0.09, 0.0, abs(r - grow * 0.72)) * 0.55;
	float core = smoothstep(0.38 * (1.0 - age), 0.0, r) * 1.6;
	float fade = (1.0 - age) * (1.0 - age);
	ALBEDO = tint * (star + ring + core) * fade * power;
	ALPHA = clamp((star + ring + core) * fade * power, 0.0, 1.0);
}
"""

var _im := ImmediateMesh.new()
var _swipe := MeshInstance3D.new()
var _edges: Array = []      # [握把端, 棒頭, 時間]
var _clock := 0.0
var _burst := MeshInstance3D.new()
var _burst_mat := ShaderMaterial.new()
var _burst_age := 1.0


func _ready() -> void:
	_swipe.mesh = _im
	_swipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_swipe.material_override = m
	add_child(_swipe)
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	_burst.mesh = q
	var sh := Shader.new()
	sh.code = BURST_SHADER
	_burst_mat.shader = sh
	_burst.material_override = _burst_mat
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.visible = false
	add_child(_burst)


## 每一幀呼叫。swinging 時記下球棒的位置，拉出殘影。
func update(real_dt: float, swinging: bool, handle: Vector3, tip: Vector3) -> void:
	_clock += real_dt
	if swinging:
		_edges.append([handle.lerp(tip, 0.3), tip, _clock])
	while not _edges.is_empty() and _clock - float(_edges[0][2]) > TRAIL_TIME:
		_edges.pop_front()
	_im.clear_surfaces()
	if _edges.size() >= 2:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for e in _edges:
			var k := 1.0 - (_clock - float(e[2])) / TRAIL_TIME
			_im.surface_set_color(Color(1, 1, 1, 0.0))
			_im.surface_add_vertex(e[0])
			_im.surface_set_color(Color(1, 1, 1, 0.62 * k))
			_im.surface_add_vertex(e[1])
		_im.surface_end()
	if _burst_age < 1.0:
		_burst_age = minf(1.0, _burst_age + real_dt / BURST_TIME)
		_burst_mat.set_shader_parameter("age", _burst_age)
		_burst.visible = _burst_age < 1.0


## 擊中的星芒。quality 0–1；perfect 是金色、更大。
func burst(at: Vector3, quality: float, perfect: bool) -> void:
	_burst.position = at
	_burst.scale = Vector3.ONE * (0.45 + 0.75 * quality + (0.5 if perfect else 0.0))
	_burst_mat.set_shader_parameter("power", 0.5 + 0.6 * quality)
	_burst_mat.set_shader_parameter("tint", Color(1.0, 0.78, 0.25) if perfect else Color(1.0, 0.95, 0.82))
	_burst_mat.set_shader_parameter("age", 0.0)
	_burst_age = 0.0
	_burst.visible = true
