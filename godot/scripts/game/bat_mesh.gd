extends RefCounted
## 球棒的網格：握把底在原點下方 6 公分，棒頭朝 +Y。

## 輪廓：[離握把支點的距離, 半徑]。握把細、往棒頭漸粗、圓頭。
const SHAPE := [[-0.06, 0.016], [-0.02, 0.0135], [0.18, 0.0135], [0.34, 0.017], [0.48, 0.025], [0.60, 0.032],
	[0.72, 0.0335], [0.81, 0.033], [0.835, 0.029], [0.848, 0.018], [0.852, 0.0]]
const SEGMENTS := 18


static func build() -> Node3D:
	var bat := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in SHAPE:
		for k in SEGMENTS + 1:
			var a := TAU * k / SEGMENTS
			st.set_uv(Vector2(float(k) / SEGMENTS, float(ring[0])))
			st.add_vertex(Vector3(cos(a) * float(ring[1]), float(ring[0]), sin(a) * float(ring[1])))
	for i in SHAPE.size() - 1:
		for k in SEGMENTS:
			var a := i * (SEGMENTS + 1) + k
			var b := a + SEGMENTS + 1
			for v: int in [a, a + 1, b + 1, a, b + 1, b]:
				st.add_index(v)
	st.generate_normals()
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://shaders/bat.gdshader")
	_add(bat, st.commit(), wood, Vector3.ZERO, Vector3.ONE)
	var knob := SphereMesh.new()
	knob.radius = 0.024
	knob.height = 0.048
	_add(bat, knob, _plain(Color(0.15, 0.1, 0.06), 0.5), Vector3(0, -0.055, 0), Vector3(1, 0.5, 1))
	var tape := CylinderMesh.new()
	tape.top_radius = 0.0155
	tape.bottom_radius = 0.0165
	tape.height = 0.2
	_add(bat, tape, _plain(Color(0.1, 0.1, 0.12), 0.8), Vector3(0, 0.055, 0), Vector3.ONE)
	return bat


static func _add(bat: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	bat.add_child(mi)


static func _plain(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


## 讓球棒從 hands 往 dir 伸出去。
static func aim(hands: Vector3, dir: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), hands)


## 起跑時丟出去的球棒：從手上 (hands, dir) 飛到地上 (rest, rest_dir)，t 是放手之後的秒數。
## 全壘打（flip）會高高拋起來轉兩圈。
static func tossed(hands: Vector3, dir: Vector3, rest: Vector3, rest_dir: Vector3, t: float, flip: bool) -> Transform3D:
	const MIDDLE := 0.5            # 繞著棒身中間轉
	var time := 1.25 if flip else 0.5
	var u := clampf(t / time, 0.0, 1.0)
	var axis := dir.cross(rest_dir)
	axis = axis.normalized() if axis.length() > 0.01 else Vector3.RIGHT
	var turn := dir.angle_to(rest_dir) + (TAU * 2.0 if flip else 0.0)
	var now := rest_dir.rotated(axis, -(1.0 - u) * turn)
	var middle := (hands + dir * MIDDLE).lerp(rest + rest_dir * MIDDLE, u)
	middle.y += (2.0 if flip else 0.25) * 4.0 * u * (1.0 - u)
	var after := t - time
	if after > 0.0 and after < 0.36:   # 落地彈兩下
		middle.y += absf(sin(after / 0.18 * PI)) * 0.09 * (1.0 - after / 0.36)
	middle.y = maxf(middle.y, 0.035 + absf(now.y) * MIDDLE)
	return aim(middle - now * MIDDLE, now)


## 把球棒方向轉向目標。兩個方向幾乎一樣時 Vector3.slerp 會因為轉軸太短而報錯，直接混合就好。
static func turn(from: Vector3, to: Vector3, weight: float) -> Vector3:
	if from.dot(to) > 0.9999:
		return from.lerp(to, weight).normalized()
	return from.slerp(to, weight).normalized()
