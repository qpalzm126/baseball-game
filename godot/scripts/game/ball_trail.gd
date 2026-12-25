extends MeshInstance3D
## 球的飛行軌跡：一條面向鏡頭、尾端漸細漸淡的光帶。

const MAX_POINTS := 90
const MIN_SPACING := 0.25

var width := 0.05
var color := Color(1.0, 1.0, 1.0, 0.75)
var _points: Array[Vector3] = []
var _im := ImmediateMesh.new()


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/trail.gdshader")
	material_override = m


func clear() -> void:
	_points.clear()
	_im.clear_surfaces()


func add_point(p: Vector3) -> void:
	if _points.is_empty() or _points[-1].distance_to(p) >= MIN_SPACING:
		_points.append(p)
		if _points.size() > MAX_POINTS:
			_points.pop_front()
	else:
		_points[-1] = p


## 鏡頭拉近（視角變窄）時，遠處的球和軌跡放大的倍數要跟著縮小，不然球會比人的頭還大。
static func zoom(cam: Camera3D) -> float:
	return minf(1.0, pow(tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(20.0)), 0.7))


func rebuild(cam: Camera3D) -> void:
	_im.clear_surfaces()
	if _points.size() < 2 or cam == null:
		return
	var cam_pos := cam.global_position
	var w := maxf(width, 0.0)
	var far := 0.05 * zoom(cam)
	var bold := width >= 0.07      # 擊出去的球、特殊球：尾巴留得久一點；一般投球照舊，不擋視線
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var p := _points[i]
		var tangent := (_points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]).normalized()
		var to_cam := (cam_pos - p).normalized()
		var side := tangent.cross(to_cam).normalized()
		var f := float(i) / float(n - 1)
		var dist_scale := clampf(cam_pos.distance_to(p) * far, 1.0, 9.0)    # 飛遠了也看得到
		var half := w * (lerpf(0.3, 1.0, f) if bold else f) * dist_scale * 1.7      # 外圈是光暈，看起來的粗細和以前一樣
		var c := Color(color.r, color.g, color.b, color.a * (pow(f, 1.2) if bold else f * f))
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(0.0, f))
		_im.surface_add_vertex(p - side * half)
		_im.surface_set_uv(Vector2(1.0, f))
		_im.surface_add_vertex(p + side * half)
	_im.surface_end()
