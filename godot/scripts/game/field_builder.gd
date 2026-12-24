extends RefCounted
## 用程式產生整個球場：天空、燈光、草皮、紅土、壘包、全壘打牆、看台與觀眾。
## 尺寸是真實比例（公尺）：兩側 99 m（325 ft），中外野 122 m（400 ft）。

const FENCE_HEIGHT := 2.6
const LINE_DISTANCE := 99.0
const CENTER_DISTANCE := 122.0
const RUBBER_Z := -18.44
const BASE_DIST := 27.43

const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 grass_a : source_color = vec3(0.19, 0.43, 0.15);
uniform vec3 grass_b : source_color = vec3(0.24, 0.52, 0.18);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d1 = step(0.5, fract((wpos.x + wpos.z) / 11.3));
	float d2 = step(0.5, fract((wpos.x - wpos.z) / 11.3));
	float checker = abs(d1 - d2);
	vec3 c = mix(grass_a, grass_b, checker);
	float n = hash(floor(wpos.xz * 9.0)) * 0.6 + hash(floor(wpos.xz * 2.0)) * 0.4;
	c *= 0.93 + 0.1 * n;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
"""


## 某個方向（度，0 = 中外野，負 = 左外野）的全壘打牆距離。
## 觀眾：每個人用自己的相位上下跳，excitement（0–1）決定跳多高；main 依歡呼聲大小調整。
const CROWD_SHADER := """
shader_type spatial;
uniform float excitement = 0.0;
varying vec3 tint;
void vertex() {
	float phase = float(INSTANCE_ID) * 1.73;
	float hop = max(0.0, sin(TIME * (8.0 + mod(float(INSTANCE_ID), 5.0)) + phase));
	VERTEX.y += excitement * hop * 0.45;
	VERTEX.x *= 1.0 + excitement * 0.15 * hop;
	tint = COLOR.rgb;
}
void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
}
"""
static func wall_radius(spray_deg: float) -> float:
	var a := clampf(absf(spray_deg) / 45.0, 0.0, 1.0)
	return LINE_DISTANCE + (CENTER_DISTANCE - LINE_DISTANCE) * (1.0 - a * a)


## 包含界外區的圍牆距離（界外區的牆往本壘靠近）。
static func outer_wall_radius(angle_deg: float) -> float:
	var a := absf(angle_deg)
	if a <= 45.0:
		return wall_radius(angle_deg)
	return lerpf(LINE_DISTANCE, 24.0, clampf((a - 45.0) / 90.0, 0.0, 1.0))


static func dir_of(angle_deg: float) -> Vector3:
	var r := deg_to_rad(angle_deg)
	return Vector3(sin(r), 0.0, -cos(r))


static func build(root: Node3D) -> void:
	_environment(root)
	_ground(root)
	_infield(root)
	_lines(root)
	_wall_and_stands(root)


static func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


static func _add_mesh(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_y := 0.0, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _box(root: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _add_mesh(root, b, mat, pos, rot_y)


static func _disc(root: Node3D, radius: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 0.02
	c.radial_segments = 48
	return _add_mesh(root, c, mat, pos, 0.0, false)


## 平面多邊形（凸多邊形，以第一點為中心扇形三角化）。
static func _polygon(root: Node3D, pts: PackedVector2Array, y: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, pts.size() - 1):
		for p in [pts[0], pts[i], pts[i + 1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
	var mi := _add_mesh(root, st.commit(), mat, Vector3.ZERO, 0.0, false)
	return mi


static func _environment(root: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.70, 0.80, 0.90)
	sky_mat.ground_horizon_color = Color(0.70, 0.80, 0.90)
	sky_mat.ground_bottom_color = Color(0.25, 0.30, 0.25)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.80, 0.88)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	root.add_child(sun)


static func _ground(root: Node3D) -> void:
	var grass := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GRASS_SHADER
	grass.shader = sh
	var plane := PlaneMesh.new()
	plane.size = Vector2(420.0, 420.0)
	_add_mesh(root, plane, grass, Vector3(0.0, 0.0, -80.0), 0.0, false)
	root.set_meta("grass_material", grass)


static func _infield(root: Node3D) -> void:
	var dirt := _mat(Color(0.60, 0.42, 0.28), 1.0)
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	root.set_meta("dirt_material", dirt)
	var grass: Material = root.get_meta("grass_material")

	# 內野紅土：從本壘沿兩條界外線到以投手板為圓心、半徑 29 m 的弧
	var pts := PackedVector2Array()
	pts.append(Vector2(0.0, 0.0))
	for i in range(-36, 37):
		var a := deg_to_rad(i * 2.0)
		pts.append(Vector2(sin(a) * 29.0, RUBBER_Z - cos(a) * 29.0))
	_polygon(root, pts, 0.006, dirt)

	# 內野草皮（內縮的菱形）
	var c := Vector2(0.0, -BASE_DIST * 0.7071)
	var diamond := PackedVector2Array()
	for p in [Vector2(0.0, 0.0), Vector2(-19.4, -19.4), Vector2(0.0, -38.8), Vector2(19.4, -19.4)]:
		diamond.append(c + (p - c) * 0.83)
	_polygon(root, diamond, 0.011, grass)

	# 本壘區、壘包周圍、投手丘
	_disc(root, 3.96, dirt, Vector3(0.0, 0.016, 0.0))
	for b in [Vector3(19.4, 0, -19.4), Vector3(0, 0, -38.8), Vector3(-19.4, 0, -19.4)]:
		_disc(root, 2.4, dirt, b + Vector3(0, 0.016, 0))
	var mound := CylinderMesh.new()
	mound.top_radius = 1.4
	mound.bottom_radius = 2.74
	mound.height = 0.25
	mound.radial_segments = 40
	_add_mesh(root, mound, dirt, Vector3(0.0, 0.125, RUBBER_Z), 0.0, false)

	var white := _mat(Color(0.96, 0.96, 0.94), 0.6)
	_box(root, Vector3(0.61, 0.04, 0.15), white, Vector3(0.0, 0.26, RUBBER_Z))
	for b in [Vector3(19.4, 0.04, -19.4), Vector3(0, 0.04, -38.8), Vector3(-19.4, 0.04, -19.4)]:
		_box(root, Vector3(0.38, 0.08, 0.38), white, b, PI / 4.0)

	# 本壘板（五角形）
	var plate := PackedVector2Array([Vector2(0.0, 0.0), Vector2(-0.216, -0.215), Vector2(0.216, -0.215), Vector2(0.216, 0.0), Vector2(0.0, 0.215), Vector2(-0.216, 0.0)])
	var wp := white.duplicate() as StandardMaterial3D
	wp.cull_mode = BaseMaterial3D.CULL_DISABLED
	_polygon(root, plate, 0.03, wp)


static func _lines(root: Node3D) -> void:
	var line := _mat(Color(0.97, 0.97, 0.95), 0.7)
	# 界外線
	for sgn in [-1.0, 1.0]:
		var d := dir_of(45.0 * sgn)
		var length := LINE_DISTANCE
		var mi := _box(root, Vector3(0.08, 0.012, length), line, d * (length * 0.5 + 0.3) + Vector3(0, 0.024, 0), atan2(d.x, d.z))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 打擊區
	for sgn in [-1.0, 1.0]:
		var x0: float = 0.366 * sgn
		var x1: float = 1.586 * sgn
		var xc: float = (x0 + x1) * 0.5
		for z in [-0.915, 0.915]:
			_box(root, Vector3(1.22, 0.012, 0.06), line, Vector3(xc, 0.024, z))
		for x in [x0, x1]:
			_box(root, Vector3(0.06, 0.012, 1.83), line, Vector3(x, 0.024, 0.0))


static func _wall_and_stands(root: Node3D) -> void:
	var wall := _mat(Color(0.07, 0.26, 0.16), 0.7)
	var cap := _mat(Color(0.98, 0.80, 0.12), 0.5)
	var pole := _mat(Color(0.98, 0.82, 0.10), 0.4)
	var stands_st := SurfaceTool.new()
	stands_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var seats: Array[Transform3D] = []
	var colors: Array[Color] = []
	var palette := [Color("e2e8f0"), Color("1e3a8a"), Color("b91c1c"), Color("f59e0b"), Color("0f172a"), Color("f8fafc"), Color("047857"), Color("7c3aed"), Color("fb7185")]

	var step := 2.0
	var a := -180.0
	while a < 180.0:   # 一整圈，本壘後方也有擋球網後的看台
		var a2 := a + step
		var r1 := outer_wall_radius(a)
		var r2 := outer_wall_radius(a2)
		var p1 := dir_of(a) * r1
		var p2 := dir_of(a2) * r2
		var mid := (p1 + p2) * 0.5
		var seg := p2 - p1
		var rot := atan2(seg.x, seg.z) + PI / 2.0
		var length := seg.length() + 0.08
		var h := FENCE_HEIGHT if absf(a + step * 0.5) <= 45.0 else 1.2
		_box(root, Vector3(length, h, 0.35), wall, mid + Vector3(0, h * 0.5, 0), rot)
		_box(root, Vector3(length, 0.1, 0.4), cap, mid + Vector3(0, h + 0.05, 0), rot)

		# 中外野的「打者之眼」：深色區塊，不放觀眾
		var center_angle := a + step * 0.5
		var batters_eye := absf(center_angle) < 7.0
		var outward := Vector3(mid.x, 0, mid.z).normalized()
		var rows := 14 if absf(center_angle) <= 45.0 else 18
		for row in rows:
			var depth := 1.6 + row * 1.25
			var height := h + 0.6 + row * 0.85
			var pos := mid + outward * depth + Vector3(0, height * 0.5, 0)
			var basis := Basis(Vector3.UP, rot)
			var xf := Transform3D(basis, pos)
			_append_box(stands_st, xf, Vector3(length * (1.0 + depth / maxf(r1, 20.0)), height, 1.3))
			if batters_eye:
				continue
			var seat_count := int(length / 0.62)
			for k in seat_count:
				if randf() < 0.22:
					continue
				var along := (float(k) + 0.5) / seat_count - 0.5
				var sp := mid + outward * depth + seg.normalized() * (along * length) + Vector3(0, height + 0.35, 0)
				var sb := Basis(Vector3.UP, rot + randf_range(-0.2, 0.2)).scaled(Vector3(1, randf_range(0.85, 1.15), 1))
				seats.append(Transform3D(sb, sp))
				colors.append(palette[randi() % palette.size()])
		a = a2

	var stands_mat := _mat(Color(0.30, 0.33, 0.38), 0.85)
	stands_st.generate_normals()
	_add_mesh(root, stands_st.commit(), stands_mat, Vector3.ZERO, 0.0, false)

	# 打者之眼的深色背板
	var eye := _mat(Color(0.05, 0.12, 0.10), 0.95)
	var eye_pos := dir_of(0.0) * (CENTER_DISTANCE + 9.0)
	_box(root, Vector3(30.0, 14.0, 1.0), eye, eye_pos + Vector3(0, 7.0, 0))

	var person := BoxMesh.new()
	person.size = Vector3(0.42, 0.62, 0.36)
	mm.mesh = person
	mm.instance_count = seats.size()
	for i in seats.size():
		mm.set_instance_transform(i, seats[i])
		mm.set_instance_color(i, colors[i])
	var crowd_mat := ShaderMaterial.new()
	var crowd_shader := Shader.new()
	crowd_shader.code = CROWD_SHADER
	crowd_mat.shader = crowd_shader
	root.set_meta("crowd_material", crowd_mat)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = crowd_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)

	# 界外標竿
	for sgn in [-1.0, 1.0]:
		var c := CylinderMesh.new()
		c.top_radius = 0.12
		c.bottom_radius = 0.12
		c.height = 16.0
		_add_mesh(root, c, pole, dir_of(45.0 * sgn) * (LINE_DISTANCE + 0.3) + Vector3(0, 8.0, 0))

	# 距離標示
	for pair in [[-45.0, "325"], [-22.5, "375"], [0.0, "400"], [22.5, "375"], [45.0, "325"]]:
		var ang: float = pair[0]
		var lbl := Label3D.new()
		lbl.text = pair[1]
		lbl.font_size = 300
		lbl.outline_size = 0
		lbl.modulate = Color(0.97, 0.97, 0.9)
		var p := dir_of(ang) * (wall_radius(ang) - 1.2)
		lbl.position = p + Vector3(0, 1.4, 0)
		lbl.rotation.y = atan2(-p.x, -p.z)
		root.add_child(lbl)


static func _append_box(st: SurfaceTool, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var faces := [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
	for f in faces:
		var q: Array = []
		for idx in f:
			q.append(xf * corners[idx])
		for tri in [[0, 2, 1], [0, 3, 2]]:
			for k in tri:
				st.add_vertex(q[k])
