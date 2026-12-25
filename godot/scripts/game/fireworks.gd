extends Node3D
## 外野看台上空的煙火：全壘打、贏球時放。每一發是一個網格，火花的位置和尾巴都在 shader 裡算，只要畫一次。

const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const FireworkShader := preload("res://shaders/firework.gdshader")
const COLORS := [Color("fbbf24"), Color("f87171"), Color("60a5fa"), Color("86efac"), Color("f0abfc"), Color("ffffff")]
const SPARKS := 150
const JOINTS := 6             # 每條尾巴分幾節，才彎得過來
const RISE := 0.55            # 從看台後面升到炸開要幾秒

signal burst(distance: float)

static var _shape: ArrayMesh

var _live: Array = []         # [節點, 材質, 現在幾秒, 幾秒後收掉, 炸開了沒]


func _ready() -> void:
	if _shape == null:
		_shape = _build_shape()
	# 先畫一發看不見的，讓 shader 在開場就編譯好，第一支全壘打才不會頓一下
	_add(Vector3(0.0, 40.0, -140.0), {}, 50.0, 0.0)
	_live[-1][3] = 50.3
	_live[-1][4] = true


func _process(delta: float) -> void:
	for i in range(_live.size() - 1, -1, -1):
		var f: Array = _live[i]
		f[2] += delta
		(f[1] as ShaderMaterial).set_shader_parameter("age", f[2])
		if not f[4] and f[2] >= 0.0:
			f[4] = true
			burst.emit((f[0] as Node3D).position.length())
		if f[2] > f[3]:
			(f[0] as Node3D).queue_free()
			_live.remove_at(i)


## count 發煙火，在 duration 秒內陸續放完。
func launch(count: int, duration: float) -> void:
	for i in count:
		var delay := duration * float(i) / maxf(count, 1) + randf_range(0.0, 0.25)
		get_tree().create_timer(delay, true, false, true).timeout.connect(_burst)


func _burst() -> void:
	var a := randf_range(-35.0, 35.0)
	var r := randf_range(135.0, 150.0)
	var at := FieldBuilder.dir_of(a) * r + Vector3(0, randf_range(42.0, 60.0), 0)
	_add(at, style(randi() % 4), -RISE)


## 四種花樣：圓球、光環、金色垂柳、雙色。
static func style(kind: int) -> Dictionary:
	var first := randi() % COLORS.size()
	var c: Color = COLORS[first]
	var other: Color = COLORS[(first + 1 + randi() % (COLORS.size() - 1)) % COLORS.size()]
	match kind:
		1:
			return {"color_a": c, "color_b": other, "ring": 1.0, "inner": 0.3, "radius": 29.0, "axis": Vector3(randf_range(-0.5, 0.5), 0.6, randf_range(0.4, 1.0)).normalized()}
		2:
			return {"color_a": Color("ffcf6b"), "color_b": Color("fff1c4"), "inner": 0.25, "radius": 28.0, "gravity": 6.5, "tail": 0.85, "life": 3.2, "width": 0.42}
		3:
			return {"color_a": c, "color_b": other, "inner": 0.4, "radius": 32.0}
	return {"color_a": c, "color_b": c, "radius": randf_range(25.0, 32.0)}


## 空中目標被打中的小爆炸。
func pop(at: Vector3) -> void:
	_add(at, {"confetti": 1.0, "radius": 9.0, "gravity": 8.0, "life": 1.3, "tail": 0.12, "width": 0.24}, 0.0)


func _add(at: Vector3, look: Dictionary, age: float, extra := 0.2) -> void:
	var m := ShaderMaterial.new()
	m.shader = FireworkShader
	for key: String in look:
		m.set_shader_parameter(key, look[key])
	m.set_shader_parameter("age", age)
	var node := MeshInstance3D.new()
	node.mesh = _shape
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-40, -60, -40), Vector3(80, 100, 80))
	node.position = at
	add_child(node)
	_live.append([node, m, age, float(look.get("life", 2.4)) + extra, false])


static func _build_shape() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SPARKS:
		# 黃金角：火花平均散在球面上
		var y := 1.0 - 2.0 * (i + 0.5) / SPARKS
		var around := i * 2.39996
		var dir := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
		for j in JOINTS:
			var a := float(j) / JOINTS
			var b := float(j + 1) / JOINTS
			for uv: Vector2 in [Vector2(0, a), Vector2(1, a), Vector2(1, b), Vector2(0, a), Vector2(1, b), Vector2(0, b)]:
				_point(st, dir, uv, Vector2(i, 0.0))
	for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		_point(st, Vector3.UP, uv, Vector2(0.0, 1.0))
	return st.commit()


static func _point(st: SurfaceTool, dir: Vector3, uv: Vector2, id: Vector2) -> void:
	st.set_normal(dir)
	st.set_uv(uv)
	st.set_uv2(id)
	st.add_vertex(dir)
