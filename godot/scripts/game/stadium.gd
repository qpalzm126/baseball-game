extends Node3D
## 球場的外圈：全壘打牆與廣告、上下層看台、屋頂、觀眾、計分板、燈塔、旗子，以及場外的雲和城市。
## 每一類只做成一個網格，畫面上多了很多東西，繪製次數反而比一塊一塊的箱子少。
## 天色由別人改（天空材質的顏色），這裡每隔一小段時間讀一次，暗了就自動開燈。

const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const Scoreboard := preload("res://scripts/game/scoreboard.gd")
const StandsShader := preload("res://shaders/stands.gdshader")
const BackdropShader := preload("res://shaders/backdrop.gdshader")
const FloodlightShader := preload("res://shaders/floodlight.gdshader")
const WallShader := preload("res://shaders/wall.gdshader")
const CrowdShader := preload("res://shaders/crowd.gdshader")
const Ads := preload("res://assets/stadium/wall_ads.png")

enum Part { TREAD, RISER, PLAIN, RIBBON, ROOF, GLASS }

const STEP := 2.5                  # 沿著看台每幾度切一段
const FOUL_WALL := 1.2
const ROW_DEPTH := 1.25
const ROW_RISE := 0.85
const FIRST_ROW := 1.0             # 第一排離牆多遠
const UPPER_FROM := 57.5           # 這個角度以外（界外側到本壘後方）才有二樓和屋頂
const EYE_HALF := 7.5              # 打者之眼：中外野這個角度以內不坐人
const CONCRETE := Color(0.42, 0.44, 0.48)
const SEAT := Color(0.07, 0.20, 0.42)
## 球迷的衣服：主隊區、客隊區，和兩邊都有的便服。便服刻意灰一點，看台才不會像彩色紙屑。
const HOME_SHIRTS := [Color("1f4fc4"), Color("f8fafc"), Color("3b82f6"), Color("eef3fa"), Color("1e3a8a")]
const AWAY_SHIRTS := [Color("dc2626"), Color("fbf5ee"), Color("b91c1c"), Color("ef5a47")]
const PLAIN_SHIRTS := [Color("64748b"), Color("cbd5e1"), Color("1f2937"), Color("e7c98f"), Color("4d9068"), Color("f0a53a"), Color("c26a8c"), Color("6fb3c9")]
const DUGOUT_AT := 106.0           # 休息區的中心在幾度，兩邊各一個
const DUGOUT_HALF := 9.0
const TOWERS := [-152.0, -100.0, -30.0, 30.0, 100.0, 152.0]

var crowd_material: ShaderMaterial
var scoreboard: Scoreboard

var _env: Environment
var _sun: DirectionalLight3D
var _stands_material: ShaderMaterial
var _backdrop_material: ShaderMaterial
var _light_material: ShaderMaterial
var _backdrop: MeshInstance3D
var _halos: MeshInstance3D
var _seats: Array[Transform3D] = []
var _shirts: Array[Color] = []
var _check := 0.0


func build(env: Environment, sun: DirectionalLight3D) -> void:
	name = "Stadium"
	_env = env
	_sun = sun
	_build_wall()
	_build_ads()
	_build_stands()
	_build_dugouts()
	_build_crowd()
	_build_poles()
	_build_towers()
	_build_flags()
	_build_backdrop()
	scoreboard = Scoreboard.new()
	add_child(scoreboard)
	scoreboard.position = Vector3(0.0, 22.5, -(FieldBuilder.CENTER_DISTANCE + 23.0))   # 在看台後面，空出外野上空給飛球和大賽的目標
	_match_sky()


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		_match_sky()


## 觀眾有多激動（0–1），看台的燈帶也跟著跑。
func set_excitement(v: float) -> void:
	crowd_material.set_shader_parameter("excitement", v)
	_stands_material.set_shader_parameter("party", smoothstep(0.35, 0.8, v))


## 現在多暗：0 白天，1 晚上。
func darkness() -> float:
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	var h := sky.sky_horizon_color
	return clampf(1.0 - (h.get_luminance() - 0.12) / 0.25, 0.0, 1.0)


func _match_sky() -> void:
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	var night := darkness()
	for m: ShaderMaterial in [_stands_material, _backdrop_material, _light_material]:
		m.set_shader_parameter("night", night)
	_halos.visible = night > 0.01
	_backdrop_material.set_shader_parameter("horizon", sky.sky_horizon_color)
	_backdrop_material.set_shader_parameter("sunlight", _sun.light_color)
	# 在月球上打球的時候，外面沒有雲也沒有城市
	var earth := get_parent().get_node_or_null("Earth") as Node3D if get_parent() else null
	_backdrop.visible = earth == null or not earth.visible


# ---------------------------------------------------------------- 網格工具

static func _at(angle: float, depth: float, y: float) -> Vector3:
	return FieldBuilder.dir_of(angle) * (FieldBuilder.outer_wall_radius(angle) + depth) + Vector3(0.0, y, 0.0)


static func _wall_height(angle: float) -> float:
	return FieldBuilder.FENCE_HEIGHT if absf(angle) < 45.0 else FOUL_WALL


## 一片四邊形：a、b 在下，c、d 在上（c 在 b 上方）。
static func _quad(st: SurfaceTool, v: Array[Vector3], uv: Array[Vector2], normal: Vector3, color := Color.WHITE, part := 0.0) -> void:
	# 正面要朝法線那一側，不然雙面材質會把法線翻過去，整面變成背光
	var facing := (v[1] - v[0]).cross(v[2] - v[0]).dot(normal) < 0.0
	for i: int in ([0, 1, 2, 0, 2, 3] if facing else [0, 2, 1, 0, 3, 2]):
		st.set_normal(normal)
		st.set_uv(uv[i])
		st.set_uv2(Vector2(part, 0.0))
		st.set_color(color)
		st.add_vertex(v[i])


## 沿著場邊掃出一條帶子，剖面從 (depth, y) = from 到 to。
static func _band(st: SurfaceTool, a0: float, a1: float, from: Vector2, to: Vector2, color: Color, part: Part, u0: float, u1: float) -> void:
	var out := FieldBuilder.dir_of((a0 + a1) * 0.5)
	var d := to - from
	var normal := (Vector3.UP * d.x - out * d.y).normalized()
	_quad(st, [_at(a0, from.x, from.y), _at(a1, from.x, from.y), _at(a1, to.x, to.y), _at(a0, to.x, to.y)],
		[Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, d.length()), Vector2(u0, d.length())], normal, color, part)


func _mesh(st: SurfaceTool, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _vertex_material(rough := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- 牆

func _build_wall() -> void:
	var st := _start()
	var green := Color(0.12, 0.38, 0.26)
	var a := -180.0
	var k := 0
	while a < 180.0:
		var b := a + STEP * 0.5
		var h := _wall_height((a + b) * 0.5)
		# 一塊一塊的護墊，深淺交錯
		var pad := green if k % 2 == 0 else green.lightened(0.045)
		_band(st, a, b, Vector2.ZERO, Vector2(0.0, h), pad, Part.PLAIN, 0.0, 1.0)
		_band(st, a, b, Vector2(-0.05, h - 0.02), Vector2(-0.05, h + 0.1), Color(0.98, 0.80, 0.12), Part.PLAIN, 0.0, 1.0)
		_band(st, a, b, Vector2(-0.05, h + 0.1), Vector2(0.35, h + 0.1), Color(0.98, 0.80, 0.12), Part.PLAIN, 0.0, 1.0)
		a = b
		k += 1
	var m := ShaderMaterial.new()
	m.shader = WallShader
	m.set_shader_parameter("noise_tex", FieldBuilder.GroundNoise)
	_mesh(st, m)


func _build_ads() -> void:
	var st := _start()
	var spots: Array[Vector2] = []   # (角度, 寬度公尺)
	for x in [15.5, 28.2, 34.2, 40.2]:
		spots.append(Vector2(-x, 9.4))
		spots.append(Vector2(x, 9.4))
	for x in [58.0, 66.0, 74.0, 84.0, 157.0, 169.5]:      # 最後兩個在本壘正後方，投球視角看得到
		spots.append(Vector2(-x, 4.2))
		spots.append(Vector2(x, 4.2))
	for i in spots.size():
		var mid := spots[i].x
		var cell := i % 8
		var h := spots[i].y / 4.0
		var y0 := (_wall_height(mid) - h) * 0.5
		var half := rad_to_deg(spots[i].y * 0.5 / FieldBuilder.outer_wall_radius(mid))
		for s in 4:
			var t0 := s / 4.0
			var t1 := (s + 1) / 4.0
			var a0 := lerpf(mid - half, mid + half, t0)
			var a1 := lerpf(mid - half, mid + half, t1)
			var o := Vector2(cell % 2, cell / 2) * Vector2(0.5, 0.25)
			_quad(st, [_at(a0, -0.09, y0), _at(a1, -0.09, y0), _at(a1, -0.09, y0 + h), _at(a0, -0.09, y0 + h)],
				[o + Vector2(t0 * 0.5, 0.25), o + Vector2(t1 * 0.5, 0.25), o + Vector2(t1 * 0.5, 0.0), o + Vector2(t0 * 0.5, 0.0)],
				-FieldBuilder.dir_of(mid))
	var m := _vertex_material(0.6)
	m.albedo_texture = Ads
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mesh(st, m)


# ---------------------------------------------------------------- 看台

func _build_stands() -> void:
	var st := _start()
	var a := -180.0
	var u := 0.0
	while a < 180.0:
		var b := a + STEP
		var mid := (a + b) * 0.5
		var length := _at(a, 10.0, 0.0).distance_to(_at(b, 10.0, 0.0))
		_section(st, a, b, u, u + length, absf(mid) > UPPER_FROM, absf(mid) < EYE_HALF)
		a = b
		u += length
	# 內外野看台高度不同，交界的側面補起來；二樓的兩端也是
	for sgn in [-1.0, 1.0]:
		_side(st, 45.0 * sgn, 14, FieldBuilder.FENCE_HEIGHT)
		_side(st, 45.0 * sgn, 18, FOUL_WALL)
		var out := FieldBuilder.dir_of(UPPER_FROM * sgn + 90.0 * sgn)
		var e: float = UPPER_FROM * sgn
		_quad(st, [_at(e, 24.0, 0.0), _at(e, 33.0, 0.0), _at(e, 33.0, 37.0), _at(e, 24.0, 21.0)], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], out, CONCRETE * 0.8, Part.PLAIN)
	_stands_material = ShaderMaterial.new()
	_stands_material.shader = StandsShader
	_mesh(st, _stands_material)


func _section(st: SurfaceTool, a: float, b: float, u0: float, u1: float, upper: bool, eye: bool) -> void:
	var mid := (a + b) * 0.5
	var h := _wall_height(mid)
	var rows := 14 if absf(mid) <= 45.0 else 18
	var seat := SEAT if not eye else Color(0.03, 0.09, 0.07)
	var floor_color := CONCRETE if not eye else Color(0.05, 0.12, 0.09)
	var d := FIRST_ROW
	var y := h
	_band(st, a, b, Vector2(0.3, y), Vector2(d, y), floor_color, Part.PLAIN, u0, u1)
	for row in rows:
		var top := h + 0.6 + row * ROW_RISE
		_band(st, a, b, Vector2(d, y), Vector2(d, top), seat, Part.PLAIN if eye else Part.RISER, u0, u1)
		_band(st, a, b, Vector2(d, top), Vector2(d + ROW_DEPTH, top), floor_color, Part.PLAIN if eye else Part.TREAD, u0, u1)
		if not eye:
			_fill_row(a, b, d + 0.62, top, 0.12)
		d += ROW_DEPTH
		y = top
	if not upper:
		_band(st, a, b, Vector2(d, y), Vector2(d, y + 1.1), CONCRETE * 0.75, Part.PLAIN, u0, u1)
		return
	# 二樓：包廂玻璃、LED 燈帶、座位、屋頂
	var front := d - 5.0
	var base := y + 3.4
	_band(st, a, b, Vector2(d, y), Vector2(d, y + 2.6), CONCRETE, Part.GLASS, u0, u1)
	_band(st, a, b, Vector2(front, base), Vector2(d, y + 2.6), CONCRETE * 0.5, Part.PLAIN, u0, u1)
	_band(st, a, b, Vector2(front, base), Vector2(front, base + 1.1), Color.WHITE, Part.RIBBON, u0, u1)
	d = front
	y = base + 1.1
	for row in 9:
		var top := y + 0.95
		if row > 0:
			_band(st, a, b, Vector2(d, y), Vector2(d, top), seat, Part.RISER, u0, u1)
			y = top
		_band(st, a, b, Vector2(d, y), Vector2(d + ROW_DEPTH, y), floor_color, Part.TREAD, u0, u1)
		_fill_row(a, b, d + 0.62, y, 0.25)
		d += ROW_DEPTH
	_band(st, a, b, Vector2(d, y), Vector2(d, y + 5.6), CONCRETE * 0.6, Part.PLAIN, u0, u1)
	_band(st, a, b, Vector2(d + 1.0, y + 5.4), Vector2(front + 1.0, y + 7.4), Color(0.26, 0.29, 0.33), Part.ROOF, u0, u1)
	_band(st, a, b, Vector2(front + 1.0, y + 7.3), Vector2(front + 1.0, y + 8.1), Color(0.86, 0.89, 0.93), Part.PLAIN, u0, u1)


func _side(st: SurfaceTool, angle: float, rows: int, wall: float) -> void:
	var out := FieldBuilder.dir_of(angle + 90.0 * signf(angle))
	var u: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for row in rows:
		var d := FIRST_ROW + row * ROW_DEPTH
		var top := wall + 0.6 + row * ROW_RISE
		_quad(st, [_at(angle, d, 0.0), _at(angle, d + ROW_DEPTH, 0.0), _at(angle, d + ROW_DEPTH, top), _at(angle, d, top)], u, out, CONCRETE * 0.85, Part.PLAIN)


# ---------------------------------------------------------------- 觀眾

func _fill_row(a: float, b: float, depth: float, y: float, empty: float) -> void:
	var p := _at(a, depth, y)
	var q := _at(b, depth, y)
	var n := int(p.distance_to(q) / 0.64)
	for k in n:
		if randf() < empty:
			continue
		var at := p.lerp(q, (float(k) + 0.5) / n)
		var child := randf() < 0.12
		var tall := randf_range(0.80, 0.92) if child else randf_range(1.06, 1.24)
		_seats.append(Transform3D(Basis.from_scale(Vector3(1.0, tall, 1.0)), at + Vector3(0.0, 0.35, 0.0)))
		# 三壘側是客隊球迷，越往中間越混在一起
		var away := randf() < smoothstep(20.0, 55.0, -a) * (1.0 - smoothstep(120.0, 150.0, -a)) * 0.9 + 0.05
		var fans: Array = PLAIN_SHIRTS if randf() < 0.34 else (AWAY_SHIRTS if away else HOME_SHIRTS)
		var shirt: Color = fans[randi() % fans.size()].darkened(randf() * 0.15).srgb_to_linear()
		shirt.a = 0.0 if away else 1.0
		_shirts.append(shirt)


## 兩側的休息區：屋頂、欄杆、長椅，坐著各隊的板凳球員。一壘側是主隊。
func _build_dugouts() -> void:
	var st := _start()
	var steel := Color(0.72, 0.76, 0.82)
	for sgn: float in [-1.0, 1.0]:
		var team: Color = HOME_SHIRTS[0] if sgn > 0.0 else AWAY_SHIRTS[0]
		var from := (DUGOUT_AT - DUGOUT_HALF) * sgn
		var span := DUGOUT_HALF * 2.0 * sgn / 8.0
		for i in 8:
			var a := from + span * i
			var b := a + span
			_band(st, a, b, Vector2(-0.12, 0.0), Vector2(-0.12, 2.5), Color(0.16, 0.20, 0.27), Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-3.3, 0.04), Vector2(-0.1, 0.04), Color(0.30, 0.31, 0.33), Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-0.95, 0.46), Vector2(-0.35, 0.46), Color(0.62, 0.44, 0.27), Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-0.95, 0.30), Vector2(-0.95, 0.46), Color(0.45, 0.31, 0.19), Part.PLAIN, 0.0, 1.0)
			# 屋頂：上面深色、前緣是隊色和一條白線
			_band(st, a, b, Vector2(-3.5, 2.52), Vector2(0.3, 2.72), Color(0.20, 0.24, 0.31), Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-3.4, 2.40), Vector2(0.0, 2.45), Color(0.11, 0.13, 0.17), Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-3.5, 2.12), Vector2(-3.5, 2.56), team, Part.PLAIN, 0.0, 1.0)
			_band(st, a, b, Vector2(-3.52, 2.20), Vector2(-3.52, 2.26), Color.WHITE, Part.PLAIN, 0.0, 1.0)
			# 前面的護欄：下面是軟墊，上面一根扶手
			if i != 0 and i != 7:
				_band(st, a, b, Vector2(-3.3, 0.0), Vector2(-3.3, 0.72), team.darkened(0.45), Part.PLAIN, 0.0, 1.0)
				_band(st, a, b, Vector2(-3.32, 0.98), Vector2(-3.32, 1.06), steel, Part.PLAIN, 0.0, 1.0)
			var post := _at(a, -3.3, 1.1)
			_box(st, Transform3D(Basis(), post), Vector3(0.10, 2.2, 0.10), steel)
			for n in 2:
				if randf() < 0.85:
					_seats.append(Transform3D(Basis.from_scale(Vector3(1.05, 1.2, 1.05)), _at(a + span * (0.25 + n * 0.5), -0.75, 0.80)))
					var shirt: Color = (Color("f8fafc") if sgn > 0.0 else Color("c9ced6")).srgb_to_linear()
					shirt.a = 1.0 if sgn > 0.0 else 0.0
					_shirts.append(shirt)
		for e: float in [from, from + span * 8.0]:      # 兩端的牆
			var out := FieldBuilder.dir_of(e + 90.0 * sgn)
			_quad(st, [_at(e, -3.3, 0.0), _at(e, -0.1, 0.0), _at(e, -0.1, 2.5), _at(e, -3.3, 2.5)], [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], out, Color(0.26, 0.31, 0.39), Part.PLAIN)
	_mesh(st, _vertex_material(0.75))


func _build_crowd() -> void:
	var person := QuadMesh.new()
	person.size = Vector2(0.72, 1.1)
	person.center_offset = Vector3(0.0, 0.24, 0.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = person
	mm.instance_count = _seats.size()
	for i in _seats.size():
		mm.set_instance_transform(i, _seats[i])
		mm.set_instance_color(i, _shirts[i])
	_seats.clear()
	_shirts.clear()
	crowd_material = ShaderMaterial.new()
	crowd_material.shader = CrowdShader
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = crowd_material
	mmi.custom_aabb = AABB(Vector3(-200, -2, -220), Vector3(400, 50, 340))
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------------------------------------------------------------- 標竿、打者之眼、燈塔、旗子

static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var s := Vector3.ZERO
			s[(axis + 1) % 3] = 1.0
			var t := Vector3.ZERO
			t[(axis + 2) % 3] = 1.0
			var v: Array[Vector3] = []
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(xf * ((n + s * c.x + t * c.y) * h))
			_quad(st, v, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN], xf.basis * n, color)


func _build_poles() -> void:
	var st := _start()
	var yellow := Color(0.98, 0.82, 0.10)
	for sgn in [-1.0, 1.0]:
		var p := FieldBuilder.dir_of(45.0 * sgn) * (FieldBuilder.LINE_DISTANCE + 0.3)
		var turn := Basis(Vector3.UP, atan2(-p.x, -p.z))
		_box(st, Transform3D(turn, p + Vector3(0.0, 8.0, 0.0)), Vector3(0.24, 16.0, 0.24), yellow)
		# 標竿朝界內那一側的網子
		var side: Vector3 = turn.x * (1.0 if (turn.x.x * sgn) < 0.0 else -1.0)
		for k in 7:
			_box(st, Transform3D(turn, p + side * 0.55 + Vector3(0.0, 4.2 + k * 1.9, 0.0)), Vector3(1.0, 0.07, 0.07), yellow)
		_box(st, Transform3D(turn, p + side * 1.05 + Vector3(0.0, 9.9, 0.0)), Vector3(0.07, 11.5, 0.07), yellow)
	# 打者之眼的深色背板
	_box(st, Transform3D(Basis(), Vector3(0.0, 7.0, -(FieldBuilder.CENTER_DISTANCE + 9.0))), Vector3(31.0, 14.0, 1.0), Color(0.05, 0.12, 0.10))
	_build_trees(st)
	_mesh(st, _vertex_material(0.8))


## 打者之眼前面的一排針葉樹：深色，不會干擾打者看球。每棵三層圓錐，朝光的一面亮一點。
static func _build_trees(st: SurfaceTool) -> void:
	for i in 30:
		var back := i % 2
		var x := lerpf(-15.0, 15.0, i / 29.0) + randf_range(-0.4, 0.4)
		var foot := Vector3(x, FieldBuilder.FENCE_HEIGHT + 0.3 + back * 1.8, -(FieldBuilder.CENTER_DISTANCE + 3.6 + back * 2.6))
		var tall := randf_range(4.6, 6.4) + back * 2.4
		var wide := randf_range(2.0, 2.7)
		var tone := Color(0.08, 0.21, 0.14).lerp(Color(0.13, 0.27, 0.15), randf())
		for tier in 3:
			var low := foot + Vector3(0.0, tall * tier * 0.25, 0.0)
			var tip := foot + Vector3(0.0, tall * (0.55 + tier * 0.225), 0.0)
			var r := wide * (1.0 - tier * 0.26)
			for k in 7:
				var a := TAU * k / 7.0 + tier
				var b := TAU * (k + 1) / 7.0 + tier
				var n := Vector3(sin((a + b) * 0.5), 0.45, cos((a + b) * 0.5)).normalized()
				st.set_normal(n)
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				for v: Array in [[tip, 1.35], [low + Vector3(sin(b), 0.0, cos(b)) * r, 0.62], [low + Vector3(sin(a), 0.0, cos(a)) * r, 0.62]]:
					st.set_color(Color(tone.r * v[1], tone.g * v[1], tone.b * v[1]))
					st.add_vertex(v[0])


func _build_towers() -> void:
	var st := _start()
	var lamps := _start()
	var halos := _start()
	halos.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	var steel := Color(0.34, 0.37, 0.41)
	for a: float in TOWERS:
		var tall := 44.0 if absf(a) < UPPER_FROM else 50.0
		var foot := _at(a, 25.0 if absf(a) < UPPER_FROM else 34.0, 0.0)
		var turn := Basis(Vector3.UP, atan2(-foot.x, -foot.z))
		for x in [-1.6, 1.6]:
			_box(st, Transform3D(turn, foot + turn.x * x + Vector3(0.0, tall * 0.5, 0.0)), Vector3(0.5, tall, 0.5), steel)
		var y := 12.0
		while y < tall - 4.0:
			_box(st, Transform3D(turn * Basis(Vector3.BACK, 0.72 if int(y / 4.0) % 2 == 0 else -0.72), foot + Vector3(0.0, y, 0.0)), Vector3(4.2, 0.22, 0.22), steel)
			y += 4.0
		var head := Transform3D(turn * Basis(Vector3.RIGHT, 0.35), foot + Vector3(0.0, tall + 2.5, 0.0))
		_box(st, head, Vector3(12.0, 7.2, 0.5), steel * 0.6)
		var face: Array[Vector3] = []
		for c in [Vector2(-5.7, -3.3), Vector2(5.7, -3.3), Vector2(5.7, 3.3), Vector2(-5.7, 3.3)]:
			face.append(head * Vector3(c.x, c.y, 0.32))
		var uv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		_quad(lamps, face, uv, head.basis.z)
		# 光暈：四個頂點都放在燈的中心，著色器再撐開
		var c := head * Vector3(0.0, 0.0, 1.0)
		for i in [0, 1, 2, 0, 2, 3]:
			halos.set_uv(uv[i])
			halos.set_uv2(Vector2(1.0, 0.0))
			halos.set_custom(0, Color(c.x, c.y, c.z))
			halos.add_vertex(c)
	_mesh(st, _vertex_material(0.6))
	_light_material = ShaderMaterial.new()
	_light_material.shader = FloodlightShader
	_mesh(lamps, _light_material)
	_halos = _mesh(halos, _light_material)
	_halos.extra_cull_margin = 30.0


func _build_flags() -> void:
	var st := _start()
	var poles := _start()
	var colors := [Color("1d4ed8"), Color("fbbf24"), Color("f8fafc"), Color("dc2626")]
	var i := 0
	for a in range(-42, 43, 6):
		if absf(a) < 14.0:
			continue
		var p := _at(a, FIRST_ROW + 14 * ROW_DEPTH, FieldBuilder.FENCE_HEIGHT + 12.0)
		_box(poles, Transform3D(Basis(), p + Vector3(0.0, 2.6, 0.0)), Vector3(0.12, 5.2, 0.12), Color(0.85, 0.87, 0.9))
		for s in 5:
			var x0 := s / 5.0
			var x1 := (s + 1) / 5.0
			_quad(st, [p + Vector3(x0 * 3.0, 3.4, 0.0), p + Vector3(x1 * 3.0, 3.4, 0.0), p + Vector3(x1 * 3.0, 5.1, 0.0), p + Vector3(x0 * 3.0, 5.1, 0.0)],
				[Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, 1), Vector2(x0, 1)], Vector3(0.0, 0.4, 1.0).normalized(), colors[i % 4], float(i))
		i += 1
	_mesh(poles, _vertex_material(0.5))
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
varying float fold;
void vertex() {
	float w = UV.x * 7.0 - TIME * 5.0 + UV2.x * 1.7;
	VERTEX.z += sin(w) * 0.42 * UV.x;
	VERTEX.y += (cos(w * 0.8) * 0.14 - 0.25 * UV.x) * UV.x;
	fold = cos(w) * UV.x;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (1.0 + 0.3 * fold);
	ROUGHNESS = 0.8;
}
"""
	_mesh(st, m)


# ---------------------------------------------------------------- 場外

func _build_backdrop() -> void:
	var st := _start()
	var r := 520.0
	var n := 48
	var rings := [-0.02, 0.2, 0.45, 0.75, 1.05]   # 仰角的正切
	for k in n:
		for j in rings.size() - 1:
			var v: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for c: Vector2i in [Vector2i(k, j), Vector2i(k + 1, j), Vector2i(k + 1, j + 1), Vector2i(k, j + 1)]:
				var a := TAU * c.x / n
				v.append(Vector3(sin(a) * r, float(rings[c.y]) * r, -cos(a) * r))
				uv.append(Vector2(float(c.x) / n, rings[c.y]))
			_quad(st, v, uv, Vector3.UP)
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	_backdrop_material = ShaderMaterial.new()
	_backdrop_material.shader = BackdropShader
	_backdrop_material.set_shader_parameter("noise", tex)
	_backdrop_material.render_priority = -10
	_backdrop = _mesh(st, _backdrop_material)
