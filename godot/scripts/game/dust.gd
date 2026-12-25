extends CPUParticles3D
## 滑壘、飛撲揚起的一團紅土。squad 輪流重複使用幾團，不必每次都建新的。


var _clods := CPUParticles3D.new()


func _init() -> void:
	emitting = false
	one_shot = true
	amount = 22
	lifetime = 0.9
	explosiveness = 1.0
	local_coords = false
	direction = Vector3.UP
	spread = 70.0
	gravity = Vector3(0, -1.2, 0)
	initial_velocity_min = 0.6
	initial_velocity_max = 2.0
	damping_min = 1.5
	damping_max = 2.5
	scale_amount_min = 0.5
	scale_amount_max = 1.2
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(0.35, 0.05, 0.35)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.0))
	scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.53, 0.37, 0.75))
	fade.set_color(1, Color(0.75, 0.58, 0.43, 0.0))
	color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.75, 0.75)
	mesh = quad
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/puff.gdshader")
	material_override = m
	_build_clods()


## 跟著噴起來的小土塊（或草屑），很快就掉回地上。
func _build_clods() -> void:
	_clods.emitting = false
	_clods.one_shot = true
	_clods.amount = 14
	_clods.lifetime = 0.55
	_clods.explosiveness = 1.0
	_clods.direction = Vector3.UP
	_clods.spread = 55.0
	_clods.gravity = Vector3(0, -9.8, 0)
	_clods.scale_amount_min = 0.5
	_clods.scale_amount_max = 1.3
	_clods.angle_max = 360.0
	_clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bit := QuadMesh.new()
	bit.size = Vector2(0.028, 0.022)
	_clods.mesh = bit
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_clods.material_override = m
	add_child(_clods)


const DIRT := Color(1.0, 1.0, 1.0)
const GRASS := Color(1.05, 1.6, 1.3)       # 乘上紅土色之後是淺綠：草地上噴起來的是草屑


## size：一般滑壘是 1，球落地比較小。
func puff(at: Vector3, tint := DIRT, size := 1.0) -> void:
	position = at + Vector3(0, 0.08 * size, 0)
	color = tint
	scale_amount_min = 0.5 * size
	scale_amount_max = 1.2 * size
	emission_box_extents = Vector3(0.35, 0.05, 0.35) * size
	initial_velocity_max = 2.0 * lerpf(0.6, 1.0, size)
	_clods.color = Color(0.50, 0.33, 0.21) if tint == DIRT else Color(0.27, 0.47, 0.17)
	_clods.initial_velocity_min = 1.2 * lerpf(0.6, 1.0, size)
	_clods.initial_velocity_max = 3.0 * lerpf(0.6, 1.0, size)
	_clods.restart()
	restart()
