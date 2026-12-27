extends MeshInstance3D
## 球路輔助：這一球實際飛的路線，和「同樣出手但完全不變化」的路線畫在一起，
## 本壘板上再標出兩者差多少。投完才顯示，下一球開始投就收掉。

const WIDTH := 0.008            # 帶子的半寬，佔畫面高度一半的比例：遠近、拉近拉遠看起來都一樣粗
const FADE_IN := 0.15
const RING := 0.075
const GHOST := Color(1.0, 1.0, 1.0, 0.5)

var _real := PackedVector3Array()
var _plain := PackedVector3Array()
var _color := Color.WHITE
var _age := 0.0
var _im := ImmediateMesh.new()


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true          # 打者站在路線前面也看得到
	material_override = m
	visible = false


## real、plain：兩條路線上的點，從出手到本壘板（最後一點在本壘板上）。
func show_pitch(real: PackedVector3Array, plain: PackedVector3Array, color: Color) -> void:
	_real = real
	_plain = plain
	_color = color
	visible = false


func clear() -> void:
	_real = PackedVector3Array()
	_plain = PackedVector3Array()
	visible = false
	_im.clear_surfaces()


## 這一球在本壘板上比不變化的球偏了多少（公尺；x 是世界座標，y 往上）。
func shift() -> Vector2:
	if _real.is_empty() or _plain.is_empty():
		return Vector2.ZERO
	var d := _real[-1] - _plain[-1]
	return Vector2(d.x, d.y)


## 每幀呼叫。on：現在該不該顯示。
func update(cam: Camera3D, on: bool, dt: float) -> void:
	on = on and _real.size() >= 2 and _plain.size() >= 2 and cam != null
	_age = _age + dt if on and visible else 0.0
	visible = on
	if not on:
		return
	var alpha := clampf(_age / FADE_IN, 0.0, 1.0)
	_im.clear_surfaces()
	_ribbon(cam, _plain, Color(GHOST, GHOST.a * alpha), true)
	_ribbon(cam, _real, Color(_color, 0.95 * alpha), false)
	# 本壘板上：不變化的球會到的位置畫空心圈，拉一條線到實際進壘點
	var from := _plain[-1]
	var to := _real[-1]
	var ring := PackedVector3Array()
	for i in 25:
		var a := TAU * i / 24.0
		ring.append(from + Vector3(cos(a), sin(a), 0.0) * RING)
	_ribbon(cam, ring, Color(GHOST, 0.9 * alpha), false)
	if from.distance_to(to) > RING:
		_ribbon(cam, PackedVector3Array([from + (to - from).normalized() * RING, to]), Color(_color, 0.95 * alpha), false)


## 面向鏡頭的帶子。dashed：每隔一段空一段。
func _ribbon(cam: Camera3D, points: PackedVector3Array, color: Color, dashed: bool) -> void:
	var cam_pos := cam.global_position
	var n := points.size()
	var open := false
	for i in n:
		if dashed and i % 4 >= 2:
			if open:
				_im.surface_end()
				open = false
			continue
		if not open:
			if i == n - 1:
				break
			_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			open = true
		var p := points[i]
		var tangent := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := tangent.cross((cam_pos - p).normalized()).normalized()
		var half := WIDTH * cam_pos.distance_to(p) * tan(deg_to_rad(cam.fov) * 0.5)
		_im.surface_set_color(color)
		_im.surface_add_vertex(p - side * half)
		_im.surface_set_color(color)
		_im.surface_add_vertex(p + side * half)
	if open:
		_im.surface_end()
