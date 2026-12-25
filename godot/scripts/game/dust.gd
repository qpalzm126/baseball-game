extends CPUParticles3D
## 滑壘、飛撲揚起的一團紅土。squad 輪流重複使用幾團，不必每次都建新的。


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
	fade.set_color(0, Color(0.72, 0.53, 0.37, 0.55))
	fade.set_color(1, Color(0.75, 0.58, 0.43, 0.0))
	color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	mesh = quad
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 32
	soft.height = 32
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = soft
	material_override = m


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
	restart()
