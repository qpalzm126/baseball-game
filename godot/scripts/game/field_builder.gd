extends RefCounted
## 用程式產生球場裡面：天空、燈光、草皮、紅土、壘包；牆以外的看台、計分板和遠景在 stadium.gd。
## 尺寸是真實比例（公尺）：兩側 99 m（325 ft），中外野 122 m（400 ft）。

const Stadium := preload("res://scripts/game/stadium.gd")
const FENCE_HEIGHT := 2.6
const LINE_DISTANCE := 99.0
const CENTER_DISTANCE := 122.0
const RUBBER_Z := -18.44
const BASE_DIST := 27.43
const GRASS_A := Color(0.19, 0.36, 0.12)
const GRASS_B := Color(0.27, 0.46, 0.17)
const DIRT := Color(0.56, 0.36, 0.23)

const GroundShader := preload("res://shaders/ground.gdshader")
const GroundNoise := preload("res://assets/stadium/ground_noise.png")


## 某個方向（度，0 = 中外野，負 = 左外野）的全壘打牆距離。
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
	var stadium := Stadium.new()
	root.add_child(stadium)
	stadium.build(root.get_meta("environment"), root.get_meta("sun"))
	root.set_meta("stadium", stadium)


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
	env.adjustment_enabled = true       # AgX 偏灰，補一點對比和飽和度
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.18
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.80, 0.88)
	env.fog_density = 0.0005
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	root.set_meta("environment", env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -38.0, 0.0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	root.add_child(sun)
	root.set_meta("sun", sun)


## 草皮、紅土和粉筆線都在同一個著色器裡（shaders/ground.gdshader），只畫一次。
static func _ground(root: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = GroundShader
	m.set_shader_parameter("noise_tex", GroundNoise)
	m.set_shader_parameter("grass_a", GRASS_A)
	m.set_shader_parameter("grass_b", GRASS_B)
	m.set_shader_parameter("base", DIRT)
	var plane := PlaneMesh.new()
	plane.size = Vector2(420.0, 420.0)
	_add_mesh(root, plane, m, Vector3(0.0, 0.0, -80.0), 0.0, false)
	root.set_meta("ground_material", m)


static func _infield(root: Node3D) -> void:
	var ground: Material = root.get_meta("ground_material")
	var mound := CylinderMesh.new()
	mound.top_radius = 1.4
	mound.bottom_radius = 2.74
	mound.height = 0.25
	mound.radial_segments = 40
	_add_mesh(root, mound, ground, Vector3(0.0, 0.125, RUBBER_Z), 0.0, false)

	var white := _mat(Color(0.96, 0.96, 0.94), 0.6)
	_box(root, Vector3(0.61, 0.04, 0.15), white, Vector3(0.0, 0.26, RUBBER_Z))
	for b in [Vector3(19.4, 0.04, -19.4), Vector3(0, 0.04, -38.8), Vector3(-19.4, 0.04, -19.4)]:
		_box(root, Vector3(0.38, 0.08, 0.38), white, b, PI / 4.0)

	# 本壘板（五角形）
	var plate := PackedVector2Array([Vector2(-0.216, -0.215), Vector2(0.216, -0.215), Vector2(0.216, 0.0), Vector2(0.0, 0.215), Vector2(-0.216, 0.0)])
	var wp := white.duplicate() as StandardMaterial3D
	wp.cull_mode = BaseMaterial3D.CULL_DISABLED
	_polygon(root, plate, 0.03, wp)
