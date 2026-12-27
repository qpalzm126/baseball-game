extends MeshInstance3D
## 球的飛行軌跡：一條面向鏡頭、尾端漸細漸淡的光帶。

const MAX_POINTS := 90
const MIN_SPACING := 0.25
## 一幀移動超過這麼遠不是飛過去的，是球被放到別的地方（暴傳後回到投手手上）：不連線，重新開始。
const TELEPORT := 8.0
## 鏡頭在球的正後方時，拋物線過了最高點會在畫面上對折，看起來像撞到天花板。
## 所以跟球現在的方向差太多的舊軌跡要淡掉：轉過 BEND_FROM 開始淡，到 BEND_TO 完全看不見。
const BEND_FROM := deg_to_rad(20.0)
const BEND_TO := deg_to_rad(65.0)
const BEND_TIME := 0.2         # 最快這麼多秒淡完，彈地時才不會整條突然消失

var width := 0.05
var color := Color(1.0, 1.0, 1.0, 0.75)
var hide_bend := false         # 擊出去的球才開；投球的彎曲要留著看
var _points: Array[Vector3] = []
var _shown: Array[float] = []  # 每一點還看得見多少，只會變淡，不會再亮回來
var _im := ImmediateMesh.new()


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/trail.gdshader")
	material_override = m


func clear() -> void:
	_points.clear()
	_shown.clear()
	_im.clear_surfaces()


## 最後一點永遠是球現在的位置；它離前一個固定的點超過 MIN_SPACING，就把它固定下來，再開一個新的跟著球。
## 距離要跟固定的點比：跟上一幀的位置比的話，球慢的時候（高飛球的最高點）永遠不夠遠，整段弧線會被拉成一條直線。
func add_point(p: Vector3) -> void:
	if not _points.is_empty() and _points[-1].distance_to(p) > TELEPORT:
		clear()
	if _points.size() < 2:
		_points.append(p)
		_shown.append(1.0)
		return
	_points[-1] = p
	if _points[-2].distance_to(p) >= MIN_SPACING:
		_points.append(p)
		_shown.append(1.0)
		if _points.size() > MAX_POINTS:
			_points.pop_front()
			_shown.pop_front()


## 鏡頭拉近（視角變窄）時，遠處的球和軌跡放大的倍數要跟著縮小，不然球會比人的頭還大。
static func zoom(cam: Camera3D) -> float:
	return minf(1.0, pow(tan(deg_to_rad(cam.fov) * 0.5) / tan(deg_to_rad(20.0)), 0.7))


## 從球往回走，畫面上的線累計轉了多少，轉太多的部分慢慢淡掉。
func _fade_bend(cam: Camera3D, delta: float) -> void:
	var bend := 0.0
	var dir := Vector2.ZERO
	for i in range(_points.size() - 2, -1, -1):
		if not cam.is_position_behind(_points[i]) and not cam.is_position_behind(_points[i + 1]):
			var d := cam.unproject_position(_points[i]) - cam.unproject_position(_points[i + 1])
			if dir != Vector2.ZERO and d != Vector2.ZERO:
				bend += absf(dir.angle_to(d))
			if d != Vector2.ZERO:
				dir = d
		var target := 1.0 - smoothstep(BEND_FROM, BEND_TO, bend)
		_shown[i] = minf(_shown[i], maxf(target, _shown[i] - delta / BEND_TIME))


func rebuild(cam: Camera3D, delta: float) -> void:
	_im.clear_surfaces()
	if _points.size() < 2 or cam == null:
		return
	if hide_bend:
		_fade_bend(cam, delta)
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
		var c := Color(color.r, color.g, color.b, color.a * (pow(f, 1.2) if bold else f * f) * _shown[i])
		_im.surface_set_color(c)
		_im.surface_set_uv(Vector2(0.0, f))
		_im.surface_add_vertex(p - side * half)
		_im.surface_set_uv(Vector2(1.0, f))
		_im.surface_add_vertex(p + side * half)
	_im.surface_end()
