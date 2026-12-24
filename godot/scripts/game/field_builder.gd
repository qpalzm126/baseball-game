extends RefCounted
## 用程式產生球場裡面：天空、燈光、草皮、紅土、壘包；牆以外的看台、計分板和遠景在 stadium.gd。
## 尺寸是真實比例（公尺）：兩側 99 m（325 ft），中外野 122 m（400 ft）。

const Stadium := preload("res://scripts/game/stadium.gd")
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
uniform vec3 track : source_color = vec3(0.56, 0.38, 0.25);
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// 一條一條的割草紋，邊緣依遠近柔化才不會閃
float stripe(float v) {
	float w = clamp(fwidth(v) * 1.5, 0.015, 0.5);
	float t = abs(fract(v) - 0.5) * 2.0;
	return smoothstep(0.5 - w, 0.5 + w, t);
}
void fragment() {
	vec2 q = wpos.xz;
	float px = fwidth(q.x) + fwidth(q.y);
	float s1 = stripe((q.x + q.y) / 11.3);
	float s2 = stripe((q.x - q.y) / 11.3);
	float checker = s1 + s2 - 2.0 * s1 * s2;
	vec3 c = mix(grass_a, grass_b, checker);
	float blades = noise(q * vec2(34.0, 21.0)) - 0.5;
	float clumps = noise(q * 2.3) * 0.6 + noise(q * 0.31) * 0.4;
	c *= 0.90 + 0.16 * clumps + 0.30 * blades * (1.0 - smoothstep(0.012, 0.07, px));
	// 牆前的警戒區。牆的距離跟 wall_radius、outer_wall_radius 是同一條公式
	float deg = abs(degrees(atan(q.x, -q.y)));
	float k = min(deg / 45.0, 1.0);
	float wall = deg <= 45.0 ? 99.0 + 23.0 * (1.0 - k * k) : mix(99.0, 24.0, clamp((deg - 45.0) / 90.0, 0.0, 1.0));
	float inside = wall - length(q) - 4.6 + 0.12 * noise(q * 3.0);
	float dirt = 1.0 - smoothstep(-0.05 - px, 0.05 + px, inside);
	c = mix(c, track * (0.88 + 0.2 * noise(q * 0.9)), dirt);
	c = mix(c, vec3(0.05, 0.10, 0.05), step(inside, -8.0));   // 看台後面看不到的地方是樹叢
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2 * (1.0 - dirt);
}
"""


## 觀眾：每人只有一張面向鏡頭的四邊形，人的形狀在著色器裡畫，比畫方塊省。
## 每個人用自己的相位上下跳、舉手，excitement（0–1）決定多激動；main 依歡呼聲大小調整。
const CROWD_SHADER := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float excitement = 0.0;
varying flat vec3 shirt;
varying flat vec4 who;     // 膚色、頭髮、舉手、帽子
varying vec2 p;
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	float beat = TIME * (7.0 + 4.0 * hash(id));
	float keen = smoothstep(hash(id + 0.5) * 0.7, 1.0, excitement * 1.3);
	float hop = max(0.0, sin(beat + id * 1.73)) * keen;
	who = vec4(hash(id + 1.0), hash(id + 2.0), keen * (0.75 + 0.25 * sin(beat * 1.3)), hash(id + 3.0));
	shirt = COLOR.rgb;
	p = vec2(VERTEX.x, VERTEX.y);
	// 只繞垂直軸轉向鏡頭
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 to_cam = normalize(vec3(CAMERA_POSITION_WORLD.x - c.x, 0.0, CAMERA_POSITION_WORLD.z - c.z));
	vec3 right = vec3(to_cam.z, 0.0, -to_cam.x);
	float sway = 0.02 * sin(TIME * 1.3 + id);
	vec3 w = c + right * (VERTEX.x + sway * VERTEX.y) + vec3(0.0, VERTEX.y + hop * 0.22, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(to_cam + vec3(0.0, 0.7, 0.0)));
}
float seg(vec2 q, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(q - a - d * clamp(dot(q - a, d) / dot(d, d), 0.0, 1.0));
}
void fragment() {
	float soft = fwidth(p.x);
	// 身體、頭、手（從放在腿上到高舉）
	float body = max(abs(p.x) - 0.19 + 0.35 * max(p.y - 0.18, 0.0), p.y - 0.30);
	float head = length((p - vec2(0.0, 0.43)) / vec2(0.88, 1.0)) - 0.125;
	vec2 q = vec2(abs(p.x), p.y);
	vec2 elbow = mix(vec2(0.25, 0.02), vec2(0.27, 0.42), who.z);
	vec2 hand = mix(vec2(0.12, -0.12), vec2(0.22, 0.68), who.z);
	float upper = seg(q, vec2(0.17, 0.22), elbow) - 0.055;
	float fore = seg(q, elbow, hand) - 0.042;
	float d = min(min(body, head), min(upper, fore));
	if (d > soft * 0.35) { discard; }
	vec3 skin = mix(vec3(0.78, 0.50, 0.34), vec3(0.24, 0.12, 0.07), who.x * who.x);
	vec3 col = shirt * (0.8 + 0.4 * smoothstep(-0.3, 0.3, p.y));
	if (upper < 0.0 && body > 0.0) { col = shirt * 0.8; }
	if (fore < 0.0 && upper > 0.0) { col = skin; }
	if (head < 0.0) {
		col = skin;
		vec3 top = who.w > 0.5 ? shirt * 0.6 + 0.04 : mix(vec3(0.02, 0.015, 0.01), vec3(0.20, 0.10, 0.04), who.y * who.y);
		if (p.y > 0.455) { col = top; }
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
"""


## 紅土：大塊的深淺、細小的砂粒，和耙過的痕跡。
const DIRT_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base : source_color = vec3(0.60, 0.42, 0.28);
varying vec3 wpos;
varying flat float flat_edge;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_edge = abs(NORMAL.y) < 0.05 ? 1.0 : 0.0;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 q = wpos.xz;
	float far = smoothstep(0.004, 0.03, fwidth(q.x) + fwidth(q.y));
	float patches = noise(q * 0.55) * 0.6 + noise(q * 2.1) * 0.4;
	float sand = hash(floor(q * 55.0));
	float rake = sin(length(q - vec2(0.0, -18.44)) * 26.0 + noise(q * 1.5) * 4.0);
	vec3 c = base * (0.88 + 0.22 * patches);
	c *= 1.0 + (1.0 - far) * (0.16 * (sand - 0.5) + 0.03 * rake);
	if (flat_edge > 0.5) { NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }   // 圓盤的側邊當成平地，不要變成一圈黑線
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""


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
	_lines(root)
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
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	root.set_meta("environment", env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	root.add_child(sun)
	root.set_meta("sun", sun)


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
	var dirt := ShaderMaterial.new()
	dirt.shader = Shader.new()
	dirt.shader.code = DIRT_SHADER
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
