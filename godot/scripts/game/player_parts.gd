extends RefCounted
## 掛在球員骨頭上的零件網格：頭（臉、頭髮、球帽或頭盔、捕手面罩）與手套。
## 每一種只產生一次，全隊共用，一顆頭只有一次繪製。座標：-Z 是臉的方向，單位是縮放前的公尺。

const SKULL := Vector3(0.095, 0.11, 0.1)

const GLOVE := preload("res://assets/characters/glove.res")
const MITT := preload("res://assets/characters/mitt.res")

const PART_FACE := 0
const PART_SKIN := 1
const PART_HAIR := 2
const PART_HAT := 3
const PART_BRIM := 4
const PART_BUTTON := 5
const PART_BARS := 6
const PART_PAD := 7

enum Hat { CAP, HELMET, CATCHER }
enum Hair { NONE, SHORT, MEDIUM, LONG, CURLY, BOB, SPIKY, STRAIGHT, TWIN, PONY, CROP }    # BOB 以後是匯入人物用的動漫髮型

static var _heads := {}
static var _leathers := {}


class Builder:
	var st := SurfaceTool.new()
	var n := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vertex(p: Vector3, normal: Vector3, uv := Vector2.ZERO, part := 0, color := Color.WHITE) -> void:
		st.set_normal(normal)
		st.set_uv(uv)
		st.set_uv2(Vector2(part, 0.0))
		st.set_color(color)
		st.add_vertex(p)
		n += 1

	## 方位角 a（0 = 正前方 -Z，正的往 +X）、仰角 e 的單位向量。
	static func direction(a: float, e: float) -> Vector3:
		return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))

	## 把最後加入的 (rows+1)×(cols+1) 個頂點連成網格。
	func grid(rows: int, cols: int) -> void:
		var base := n - (rows + 1) * (cols + 1)
		for r in rows:
			for c in cols:
				var a := base + r * (cols + 1) + c
				var b := a + cols + 1
				for i in [a, b + 1, b, a, a + 1, b + 1]:
					st.add_index(i)

	func ellipsoid(center: Vector3, basis: Basis, radii: Vector3, part := 0, color := Color.WHITE, rows := 6, cols := 10) -> void:
		for r in rows + 1:
			var e := lerpf(-PI * 0.5, PI * 0.5, float(r) / rows)
			for c in cols + 1:
				var a := lerpf(-PI, PI, float(c) / cols)
				var d := direction(a, e)
				vertex(center + basis * (d * radii), (basis * (d / radii)).normalized(), Vector2(a, e), part, color)
		grid(rows, cols)

	## 沿著一串點拉出圓管。
	func tube(points: Array, radius: float, part: int) -> void:
		var cols := 5
		for i in points.size():
			var t: Vector3 = ((points[mini(i + 1, points.size() - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
			var x := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := x.cross(t)
			for c in cols + 1:
				var a := TAU * c / cols
				var d := x * cos(a) + y * sin(a)
				vertex((points[i] as Vector3) + d * radius, d, Vector2.ZERO, part)
		grid(points.size() - 1, cols)


## flap：頭盔護耳在哪一側，-1 = 角色左邊、1 = 右邊。anime：只要帽子，臉和頭髮用 assets/characters/anime 的。
static func head(hat: int, hair: int, flap := -1, anime := false) -> ArrayMesh:
	var key := [hat, -1 if anime else hair, flap if hat == Hat.HELMET else 0, anime]
	if _heads.has(key):
		return _heads[key]
	var b := Builder.new()
	if not anime:
		_skull(b)
		_hair(b, hair)
	match hat:
		Hat.CAP:
			_shell(b, Vector3(0.106, 0.106, 0.113), Vector3(0, 0.026, 0.002), _cap_edge)
			_brim(b, Vector3(0.106, 0.106, 0.113), Vector3(0, 0.026, 0.002), deg_to_rad(8.0), 0.084, 0.078)
			b.ellipsoid(Vector3(0, 0.133, 0.002), Basis(), Vector3(0.011, 0.007, 0.011), PART_BUTTON, Color.WHITE, 4, 8)
		Hat.HELMET:
			_shell(b, Vector3(0.121, 0.117, 0.126), Vector3(0, 0.026, 0.006), _helmet_edge.bind(float(flap)))
			_brim(b, Vector3(0.121, 0.117, 0.126), Vector3(0, 0.026, 0.006), deg_to_rad(6.0), 0.092, 0.06)
		Hat.CATCHER:
			_shell(b, Vector3(0.121, 0.117, 0.126), Vector3(0, 0.026, 0.006), _catcher_edge)
			_mask(b)
	var mesh := b.st.commit()
	_heads[key] = mesh
	return mesh


## 頭型：下巴收窄、臉頰飽滿一點。UV 存方向角，五官才不會跟著變形。
static func _skull(b: Builder) -> void:
	var rows := 16
	var cols := 24
	for r in rows + 1:
		var e := lerpf(-PI * 0.5, PI * 0.5, float(r) / rows)
		for c in cols + 1:
			var a := lerpf(-PI, PI, float(c) / cols)
			var d := Builder.direction(a, e)
			var cheek := exp(-pow((d.y + 0.28) / 0.3, 2.0)) * 0.07
			var jaw := smoothstep(-0.45, -1.0, d.y) * 0.12
			var chin := smoothstep(-0.35, -0.8, d.y) * maxf(0.0, -d.z) * 0.10
			var s := Vector3(1.0 + cheek - jaw, 1.0, 1.0 + chin)
			var n := (d / (SKULL * s)).normalized()
			b.vertex(d * SKULL * s, n, Vector2(a, e), PART_FACE)
	b.grid(rows, cols)
	b.ellipsoid(Vector3(0, -0.014, -0.101), Basis(), Vector3(0.013, 0.013, 0.012), PART_SKIN, Color.WHITE, 5, 8)
	for sx: float in [-1.0, 1.0]:
		b.ellipsoid(Vector3(sx * 0.097, -0.008, 0.006), Basis(Vector3.UP, sx * 0.35), Vector3(0.012, 0.028, 0.02), PART_SKIN, Color.WHITE, 5, 8)


static func _hair(b: Builder, style: int) -> void:
	if style == Hair.NONE:
		return
	var puff: float = [0.0, 0.004, 0.009, 0.012, 0.016][style]
	var tuft: float = [0.0, 0.0, 0.003, 0.003, 0.006][style]
	var nape: float = [0.0, -0.45, -0.62, -1.05, -0.7][style]
	var side: float = [0.0, -0.05, -0.2, -0.32, -0.22][style]
	var rows := 7
	var cols := 28
	for r in rows + 1:
		for c in cols + 1:
			var a := lerpf(-PI, PI, float(c) / cols)
			var back := smoothstep(1.15, 2.0, absf(a))
			var temple := smoothstep(0.75, 1.1, absf(a))
			var low := lerpf(lerpf(0.75, side, temple), nape, back)
			var e := lerpf(low, PI * 0.5, float(r) / rows)
			var d := Builder.direction(a, e)
			var grow := puff + tuft * sin(a * 9.0) * sin(e * 7.0 + 1.0)
			grow *= 1.0 if r > 0 else 0.35
			# 長髮蓋到後頸，往外垂
			var hang := Vector3(0, 0, 0.012 if style == Hair.LONG and r <= 1 else 0.0) * back
			b.vertex(d * (SKULL + Vector3.ONE * grow) + hang, d, Vector2(a, e), PART_HAIR)
	b.grid(rows, cols)


## 帽殼：半球往下延伸到 edge(方位角) 給的仰角。
static func _shell(b: Builder, radii: Vector3, center: Vector3, edge: Callable) -> void:
	var rows := 9
	var cols := 36
	for r in rows + 1:
		for c in cols + 1:
			var a := lerpf(-PI, PI, float(c) / cols)
			var e := lerpf(edge.call(a), PI * 0.5, float(r) / rows)
			var d := Builder.direction(a, e)
			b.vertex(center + d * radii, (d / radii).normalized(), Vector2(a, e), PART_HAT)
	b.grid(rows, cols)


static func _cap_edge(a: float) -> float:
	return lerpf(deg_to_rad(8.0), deg_to_rad(-16.0), smoothstep(0.8, 2.4, absf(a)))


static func _helmet_edge(a: float, flap: float) -> float:
	var low := lerpf(deg_to_rad(6.0), deg_to_rad(-30.0), smoothstep(0.9, 2.2, absf(a)))
	var side := a * flap      # 護耳那側是正的
	var ear := smoothstep(0.95, 1.2, side) * (1.0 - smoothstep(2.0, 2.35, side))
	return lerpf(low, deg_to_rad(-52.0), ear)


static func _catcher_edge(a: float) -> float:
	return lerpf(deg_to_rad(14.0), deg_to_rad(-38.0), smoothstep(0.8, 1.7, absf(a)))


## 帽簷：從帽殼前緣往前伸，兩側往下彎。
static func _brim(b: Builder, radii: Vector3, center: Vector3, edge: float, half: float, length: float) -> void:
	var rows := 5
	var cols := 14
	for side: float in [1.0, -1.0]:   # 上下兩面，中間留一點厚度
		for r in rows + 1:
			var v := float(r) / rows
			for c in cols + 1:
				var u := lerpf(-1.0, 1.0, float(c) / cols)
				var x := u * half
				var a := asin(clampf(x / (radii.x * cos(edge)), -0.98, 0.98))
				var inner := center + Builder.direction(a, edge) * radii * 0.985
				var reach := length * pow(maxf(1.0 - u * u, 0.0), 0.42)
				var p := inner + Vector3(0, -v * reach * 0.16 - 0.016 * u * u * (0.4 + v * 0.6), -v * reach)
				p.y += side * 0.0022
				b.vertex(p, Vector3(u * 0.35, 1.0, -0.12).normalized() * side, Vector2(a, 0.0), PART_BRIM)
		b.grid(rows, cols)


static func _mask(b: Builder) -> void:
	var at := func(a: float, e: float) -> Vector3:
		return Vector3(0, -0.012, -0.006) + Builder.direction(a, e) * Vector3(0.118, 0.135, 0.138)
	for e: float in [0.42, 0.2, -0.3, -0.55, -0.85]:
		var row := []
		var w := 1.15 if e > -0.8 else 0.8
		for i in 13:
			row.append(at.call(lerpf(-w, w, i / 12.0), e))
		b.tube(row, 0.0042, PART_BARS)
	for a: float in [-1.15, -0.62, 0.0, 0.62, 1.15]:
		var col := []
		var top := 0.42 if absf(a) > 0.1 else -0.3
		for i in 9:
			col.append(at.call(a * (1.0 if absf(a) < 1.0 or i > 1 else 0.85), lerpf(-0.85, top, i / 8.0)))
		b.tube(col, 0.0042, PART_BARS)
	b.ellipsoid(Vector3(0, -0.118, -0.062), Basis(), Vector3(0.05, 0.018, 0.035), PART_PAD, Color.WHITE, 5, 10)


## 手套。模型是 tools/bake_glove.gd 做的，兩隻手共用（右手鏡像），皮革顏色由材質決定。
static func glove(mitt: bool) -> Mesh:
	return MITT if mitt else GLOVE


static func leather(color: Color) -> ShaderMaterial:
	if not _leathers.has(color):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/glove.gdshader")
		m.set_shader_parameter("leather", color)
		m.set_shader_parameter("lace", color.lightened(0.55).lerp(Color(0.90, 0.76, 0.52), 0.5))
		_leathers[color] = m
	return _leathers[color]
