extends Node3D
## 外野看台上空的煙火：全壘打、贏球時放。每一發是一次性的 CPUParticles3D（網頁版的 Compatibility 渲染器也支援）。

const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const COLORS := [Color("fbbf24"), Color("f87171"), Color("60a5fa"), Color("86efac"), Color("f0abfc"), Color("ffffff")]

signal burst(distance: float)

var _material: StandardMaterial3D
var _mesh: QuadMesh


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	_material.disable_fog = true
	var dot := GradientTexture2D.new()
	dot.width = 32
	dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	dot.gradient = g
	_material.albedo_texture = dot
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(2.6, 2.6)
	_mesh.material = _material


## count 發煙火，在 duration 秒內陸續放完。
func launch(count: int, duration: float) -> void:
	for i in count:
		var delay := duration * float(i) / maxf(count, 1) + randf_range(0.0, 0.25)
		get_tree().create_timer(delay, true, false, true).timeout.connect(_burst)


func _burst() -> void:
	var p := CPUParticles3D.new()
	p.mesh = _mesh
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 140
	p.lifetime = 2.6
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 16.0
	p.initial_velocity_max = 20.0
	p.gravity = Vector3(0, -5.0, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var c: Color = COLORS[randi() % COLORS.size()]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.7, 1.0])
	g.colors = PackedColorArray([Color.WHITE, c, c, Color(c.r, c.g, c.b, 0.0)])
	p.color_ramp = g
	var a := randf_range(-35.0, 35.0)
	var r := randf_range(135.0, 150.0)
	p.position = FieldBuilder.dir_of(a) * r + Vector3(0, randf_range(42.0, 60.0), 0)
	add_child(p)
	p.emitting = true
	burst.emit(p.position.length())
	get_tree().create_timer(p.lifetime + 0.5, true, false, true).timeout.connect(p.queue_free)


## 空中目標被打中的小爆炸。
func pop(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 60
	p.lifetime = 1.2
	p.spread = 180.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 18.0
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	p.color_initial_ramp = _confetti()
	add_child(p)
	p.global_position = at
	p.emitting = true
	burst.emit(at.length())
	get_tree().create_timer(p.lifetime + 0.5, true, false, true).timeout.connect(p.queue_free)


static func _confetti() -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	g.colors = PackedColorArray([COLORS[0], COLORS[1], COLORS[2], COLORS[3]])
	return g
