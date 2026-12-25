extends RefCounted
## 特殊球場：改變球的飛行與滾動，也換掉天空、燈光和草皮的樣子。打擊和投球兩邊的條件一樣。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")

## gravity、air（空氣密度）、bounce（落地反彈）、roll（滾動減速）是相對平地白天的倍率；wind 是風速（m/s，方向每場隨機）。
## control：兩隊投手的控球誤差倍率。look 沒寫的項目用原本的球場。
const LIST := [
	{"name": "藍天", "desc": "標準的白天球場。"},
	{"name": "夜間", "desc": "燈光下的夜戰，球的飛行跟白天一樣。",
		"look": {"top": Color(0.01, 0.02, 0.07), "horizon": Color(0.07, 0.1, 0.2), "sun": 0.95, "sun_color": Color(0.88, 0.93, 1.0), "ambient": 1.5, "fog": Color(0.08, 0.1, 0.18), "stars": 0.5}},
	{"name": "高原", "desc": "空氣稀薄：球飛得更遠，變化球比較不會彎。", "air": 0.8,
		"look": {"top": Color(0.1, 0.3, 0.75), "horizon": Color(0.95, 0.72, 0.5), "sun": 1.35, "sun_color": Color(1.0, 0.86, 0.66), "ambient": 0.85, "fog": Color(0.9, 0.72, 0.56)}},
	{"name": "海風", "desc": "每場風向不同，高飛球會被吹走。看好左上的風向再出手。", "wind": 8.0,
		"look": {"top": Color(0.16, 0.5, 0.72), "horizon": Color(0.72, 0.9, 0.93), "sun": 1.3, "ambient": 1.0, "fog": Color(0.75, 0.9, 0.94)}},
	{"name": "雨天", "desc": "球濕手滑，兩隊投手控球都變差；草地濕，滾地球跑不遠。", "roll": 2.2, "bounce": 0.75, "control": 1.35, "rain": true,
		"look": {"top": Color(0.25, 0.29, 0.35), "horizon": Color(0.48, 0.52, 0.57), "sun": 0.45, "sun_color": Color(0.8, 0.86, 0.95), "ambient": 0.95, "fog": Color(0.48, 0.52, 0.57), "fog_density": 0.004, "grass": 0.8}},
	{"name": "彈簧草皮", "desc": "球落地會彈很高、滾很快，安打容易變長打。", "bounce": 1.55, "roll": 0.5,
		"look": {"top": Color(0.3, 0.25, 0.7), "horizon": Color(0.98, 0.72, 0.8), "sun": 1.15, "sun_color": Color(1.0, 0.9, 0.86), "fog": Color(0.95, 0.75, 0.82), "grass_a": Color(0.05, 0.42, 0.4), "grass_b": Color(0.08, 0.52, 0.47)}},
	{"name": "月球", "desc": "重力只有七成，輕輕一碰就飛出牆外。兩隊都一樣！", "gravity": 0.7,
		"look": {"top": Color(0.0, 0.0, 0.015), "horizon": Color(0.02, 0.02, 0.05), "sun": 1.5, "sun_color": Color(1.0, 0.98, 0.94), "ambient": 1.7, "fog": Color(0.05, 0.05, 0.08), "stars": 1.0, "earth": true,
			"dirt": Color(0.3, 0.3, 0.32), "grass_a": Color(0.36, 0.36, 0.39), "grass_b": Color(0.44, 0.44, 0.47)}},
]

static var _defaults := {}


## 風：大致往外野、往本壘或橫吹，(x, 0, z)。
static func roll_wind(park: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	if not park.has("wind"):
		return Vector3.ZERO
	var a := rng.randf() * TAU
	return Vector3(sin(a), 0.0, -cos(a)) * float(park["wind"]) * rng.randf_range(0.7, 1.1)


## 換上球場的物理。之後的投球、飛行和守備模擬全部跟著變。
static func apply_physics(park: Dictionary, wind := Vector3.ZERO) -> void:
	BallPhysics.gravity_scale = park.get("gravity", 1.0)
	BallPhysics.air_scale = park.get("air", 1.0)
	BallPhysics.bounce_scale = park.get("bounce", 1.0)
	BallPhysics.roll_scale = park.get("roll", 1.0)
	BallPhysics.wind = wind


## 換上球場的樣子：直接改 FieldBuilder 建好的環境、太陽和草皮。
static func apply_look(root: Node3D, park: Dictionary) -> void:
	var env: Environment = (root.find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment).environment
	var sun: DirectionalLight3D = root.find_children("*", "DirectionalLight3D", false, false)[0]
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var grass: ShaderMaterial = root.get_meta("grass_material")
	var dirt: Material = root.get_meta("dirt_material")
	if _defaults.is_empty():
		_defaults = {"dirt": _dirt_color(dirt), "top": sky.sky_top_color, "horizon": sky.sky_horizon_color, "sun": sun.light_energy, "sun_color": sun.light_color,
			"ambient": env.ambient_light_energy, "fog": env.fog_light_color, "fog_density": env.fog_density,
			"grass_a": _param(grass, "grass_a", Color(0.19, 0.43, 0.15)), "grass_b": _param(grass, "grass_b", Color(0.24, 0.52, 0.18))}
	var look: Dictionary = _defaults.merged(park.get("look", {}), true)
	sky.sky_top_color = look["top"]
	sky.sky_horizon_color = look["horizon"]
	sky.ground_horizon_color = look["horizon"]
	sun.light_energy = look["sun"]
	sun.light_color = look["sun_color"]
	env.ambient_light_energy = look["ambient"]
	# 天空很暗的時候環境光不能跟著天空走，不然球員會全黑
	var dark: bool = look.has("stars")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if dark else Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.36, 0.4, 0.5)
	env.fog_light_color = look["fog"]
	env.fog_density = look["fog_density"]
	if dirt is ShaderMaterial:
		(dirt as ShaderMaterial).set_shader_parameter("base", look["dirt"])
	else:
		(dirt as StandardMaterial3D).albedo_color = look["dirt"]
	var wet: float = look.get("grass", 1.0)
	grass.set_shader_parameter("grass_a", (look["grass_a"] as Color) * Color(wet, wet, wet))
	grass.set_shader_parameter("grass_b", (look["grass_b"] as Color) * Color(wet, wet, wet))
	sky.sky_cover = _stars() if dark else null
	sky.sky_cover_modulate = Color(1, 1, 1, look.get("stars", 0.0))
	_toggle(root, "Earth", look.get("earth", false), _make_earth)
	_toggle(root, "Rain", park.get("rain", false), _make_rain)


## 紅土可能是一般材質，也可能是有紋理的 shader（顏色參數叫 base）。
static func _dirt_color(m: Material) -> Color:
	return _param(m, "base", Color(0.60, 0.42, 0.28)) if m is ShaderMaterial else (m as StandardMaterial3D).albedo_color


static func _param(m: ShaderMaterial, key: String, fallback: Color) -> Color:
	var v: Variant = m.get_shader_parameter(key)
	return v if v is Color else fallback


static func _toggle(root: Node3D, id: String, on: bool, make: Callable) -> void:
	var node := root.get_node_or_null(id)
	if node == null and on:
		node = make.call()
		node.name = id
		root.add_child(node)
	if node:
		node.visible = on
		if node is CPUParticles3D:
			node.emitting = on


static var _star_tex: Texture2D


static func _stars() -> Texture2D:
	if _star_tex == null:
		var img := Image.create(2048, 1024, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 1500:
			var b := pow(rng.randf(), 3.0) * 0.85 + 0.15
			img.set_pixel(rng.randi() % 2048, rng.randi() % 512, Color(b, b, b * rng.randf_range(0.9, 1.1), 1.0))
		_star_tex = ImageTexture.create_from_image(img)
	return _star_tex


## 月球外野上空的地球。
static func _make_earth() -> Node3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 26.0
	s.height = 52.0
	m.mesh = s
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled;
varying vec3 p;
float n(vec3 v) { return sin(v.x * 3.1 + sin(v.y * 2.3)) * sin(v.y * 4.2 + 1.3) + sin(v.z * 3.7 + v.x * 2.0) * 0.6; }
void vertex() { p = normalize(VERTEX); }
void fragment() {
	vec3 q = p * 1.6 + vec3(TIME * 0.01, 0.0, 0.0);
	vec3 c = mix(vec3(0.05, 0.22, 0.6), vec3(0.12, 0.42, 0.16), smoothstep(0.25, 0.4, n(q)));
	c = mix(c, vec3(0.95), smoothstep(0.55, 0.9, n(q.yzx * 2.1 + 3.0)));
	c = mix(c, vec3(0.95), smoothstep(0.86, 0.94, abs(p.y)));
	float light = clamp(dot(p, normalize(vec3(-0.5, 0.45, 0.75))) * 1.2 + 0.15, 0.03, 1.0);
	ALBEDO = c * light;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(62.0, 96.0, -330.0)
	return m


static func _make_rain() -> Node3D:
	var p := CPUParticles3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.012, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 0.88, 1.0, 0.32)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mesh.material = mat
	p.mesh = mesh
	p.amount = 420
	p.lifetime = 0.7
	p.preprocess = 0.7
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(11, 0.5, 11)
	p.direction = Vector3.DOWN
	p.spread = 1.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 17.0
	p.initial_velocity_max = 21.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## 雨只下在鏡頭附近，每幀跟著鏡頭走。
static func follow(root: Node3D, cam: Camera3D) -> void:
	var rain := root.get_node_or_null("Rain") as Node3D
	if rain and rain.visible:
		var ahead := -cam.global_basis.z
		rain.position = cam.global_position + Vector3(ahead.x, 0, ahead.z).normalized() * 11.0 + Vector3(0, 6.5, 0)
