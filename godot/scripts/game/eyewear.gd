extends RefCounted
## 動漫臉的眼鏡：程式畫的細框或運動墨鏡，掛在頭上。座標跟 player_parts.gd 一樣，-Z 是臉的方向。

const Parts := preload("res://scripts/game/player_parts.gd")
enum Kind { NONE, ROUND, SQUARE, SPORT }

## 每種鏡片的 [半寬, 半高, 方的程度（2 是橢圓，越大越方）]。
const LENS := {Kind.ROUND: [0.029, 0.027, 2.0], Kind.SQUARE: [0.031, 0.020, 4.5], Kind.SPORT: [0.041, 0.021, 3.0]}
const CENTER := Vector2(0.044, 0.0)

static var _meshes := {}
static var _mat: StandardMaterial3D


static func mesh(kind: int) -> ArrayMesh:
	if kind == Kind.NONE:
		return null
	if not _meshes.has(kind):
		_meshes[kind] = _build(kind)
	return _meshes[kind]


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color("20222b")
		_mat.roughness = 0.25
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


## 鏡框沿著臉往後彎。
static func _bend(p: Vector2) -> Vector3:
	return Vector3(p.x, p.y, -0.117 + p.x * p.x * 4.2)


static func _build(kind: int) -> ArrayMesh:
	var b := Parts.Builder.new()
	var spec: Array = LENS[kind]
	var tube := 0.0024 if kind == Kind.SPORT else 0.0018
	for side: float in [-1.0, 1.0]:
		var ring := []
		for i in 25:
			var a := TAU * i / 24.0
			var d := Vector2(cos(a), sin(a))
			var r := pow(pow(absf(d.x), spec[2]) + pow(absf(d.y), spec[2]), -1.0 / spec[2])
			ring.append(_bend(Vector2(side * CENTER.x, CENTER.y) + d * r * Vector2(spec[0], spec[1])))
		b.tube(ring, tube, 0)
		if kind == Kind.SPORT:
			var mid := _bend(Vector2(side * CENTER.x, CENTER.y))
			for ring_step: float in [0.0, 1.0]:
				for p: Vector3 in ring:
					b.vertex(mid.lerp(p, ring_step), Vector3(side * 0.35, 0.1, -1.0).normalized())
			b.grid(1, ring.size() - 1)
		var hinge := _bend(Vector2(side * (CENTER.x + spec[0]), 0.007))
		b.tube([hinge, Vector3(side * 0.095, 0.010, -0.055), Vector3(side * 0.103, 0.010, 0.0)], tube, 0)
	var inner: float = CENTER.x - spec[0]
	b.tube([_bend(Vector2(-inner, 0.003)), _bend(Vector2(0.0, 0.007)), _bend(Vector2(inner, 0.003))], tube, 0)
	return b.st.commit()
