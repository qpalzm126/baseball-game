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
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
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


func rebuild(cam: Camera3D) -> void:
	_im.clear_surfaces()
	if _points.size() < 2 or cam == null:
		return
	var cam_pos := cam.global_position
	var w := maxf(width, 0.0)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in n:
		var p := _points[i]
		var tangent := (_points[mini(i + 1, n - 1)] - _points[maxi(i - 1, 0)]).normalized()
		var to_cam := (cam_pos - p).normalized()
		var side := tangent.cross(to_cam).normalized()
		var f := float(i) / float(n - 1)
		var dist_scale := clampf(cam_pos.distance_to(p) * 0.012, 1.0, 6.0)
		var half := w * f * dist_scale
		var c := Color(color.r, color.g, color.b, color.a * f * f)
		_im.surface_set_color(c)
		_im.surface_add_vertex(p - side * half)
		_im.surface_set_color(c)
		_im.surface_add_vertex(p + side * half)
	_im.surface_end()
