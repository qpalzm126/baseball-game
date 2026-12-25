extends Node3D
## 全壘打大賽的空中目標：外野上空的熱氣球和飛碟，被球打中會爆開並加分，過一會兒換個地方再出現。

const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const COLORS := [Color("ef4444"), Color("3b82f6"), Color("facc15"), Color("22c55e")]
const BALLOONS := 4
const BALLOON_POINTS := 2
const UFO_POINTS := 4
const RESPAWN := 6.0
## 判定半徑比看起來大一點，球很小、飛很快，擦到邊也算。
const BALLOON_REACH := 10.0
const UFO_REACH := 11.0

signal hit(points: int, title: String, at: Vector3)

var _targets: Array[Dictionary] = []
var _clock := 0.0


func _ready() -> void:
	for i in BALLOONS:
		var node := _balloon(COLORS[i])
		add_child(node)
		_targets.append({"node": node, "points": BALLOON_POINTS, "title": "打中熱氣球！", "reach": BALLOON_REACH, "back": 0.0, "home": Vector3.ZERO, "slot": i})
	var ufo := _ufo()
	add_child(ufo)
	_targets.append({"node": ufo, "points": UFO_POINTS, "title": "打下飛碟！", "reach": UFO_REACH, "back": 0.0, "home": Vector3.ZERO, "slot": -1})
	reset()


func reset() -> void:
	for t in _targets:
		_place(t)


## 熱氣球各佔外野的一個扇區，全壘打常飛過的高度；飛碟更高更遠。
func _place(t: Dictionary) -> void:
	t["back"] = 0.0
	(t["node"] as Node3D).visible = true
	(t["node"] as Node3D).scale = Vector3.ONE
	if int(t["slot"]) < 0:
		t["home"] = Vector3(0, randf_range(24.0, 31.0), 0)
		return
	var a := -30.0 + 20.0 * int(t["slot"]) + randf_range(-7.0, 7.0)
	t["home"] = FieldBuilder.dir_of(a) * (FieldBuilder.wall_radius(a) + randf_range(-12.0, 6.0)) + Vector3(0, randf_range(12.0, 23.0), 0)


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	for t in _targets:
		var node: Node3D = t["node"]
		if float(t["back"]) > 0.0:
			t["back"] = float(t["back"]) - delta
			if float(t["back"]) <= 0.0:
				_place(t)
			continue
		var home: Vector3 = t["home"]
		if int(t["slot"]) < 0:
			var a := sin(_clock * 0.22) * 32.0
			node.position = FieldBuilder.dir_of(a) * (FieldBuilder.wall_radius(a) + 8.0) + home
			node.rotation.y = _clock * 1.5
		else:
			node.position = home + Vector3(sin(_clock * 0.5 + int(t["slot"])) * 2.0, sin(_clock * 0.8 + int(t["slot"]) * 2.0) * 1.2, 0)


## 球從 a 飛到 b 的這一段有沒有打中目標。
func check(a: Vector3, b: Vector3) -> void:
	for t in _targets:
		if float(t["back"]) > 0.0:
			continue
		var node: Node3D = t["node"]
		var center := node.global_position
		if Geometry3D.get_closest_point_to_segment(center, a, b).distance_to(center) <= float(t["reach"]):
			t["back"] = RESPAWN
			var tw := create_tween()
			tw.tween_property(node, "scale", Vector3.ONE * 1.5, 0.08)
			tw.tween_property(node, "scale", Vector3.ONE * 0.01, 0.12)
			tw.tween_callback(node.hide)
			hit.emit(t["points"], t["title"], center)


static func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m


static func _part(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3, size := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


static func _balloon(c: Color) -> Node3D:
	var n := Node3D.new()
	_part(n, _sphere(5.0), _mat(c, 0.25), Vector3.ZERO, Vector3(1, 1.12, 1))
	_part(n, _sphere(5.05), _mat(Color.WHITE, 0.2), Vector3.ZERO, Vector3(1.0, 0.18, 1.0))
	var cone := CylinderMesh.new()
	cone.top_radius = 3.4
	cone.bottom_radius = 1.0
	cone.height = 3.6
	_part(n, cone, _mat(c.darkened(0.15), 0.2), Vector3(0, -5.2, 0))
	var basket := BoxMesh.new()
	basket.size = Vector3(1.8, 1.4, 1.8)
	_part(n, basket, _mat(Color(0.5, 0.33, 0.18)), Vector3(0, -8.6, 0))
	var rope := BoxMesh.new()
	rope.size = Vector3(0.12, 1.6, 0.12)
	for x: float in [-0.8, 0.8]:
		_part(n, rope, _mat(Color(0.3, 0.25, 0.2)), Vector3(x, -7.4, 0))
	return n


static func _ufo() -> Node3D:
	var n := Node3D.new()
	_part(n, _sphere(6.0), _mat(Color(0.7, 0.74, 0.8), 0.1), Vector3.ZERO, Vector3(1, 0.22, 1))
	_part(n, _sphere(2.8), _mat(Color(0.4, 0.95, 0.8), 0.6), Vector3(0, 1.0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		_part(n, _sphere(0.55), _mat(Color("f0abfc") if i % 2 else Color("fde047"), 2.0), Vector3(cos(a) * 5.0, -0.5, sin(a) * 5.0))
	return n
