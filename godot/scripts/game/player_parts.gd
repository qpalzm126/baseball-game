extends RefCounted
## 掛在球員骨頭上的零件網格：頭（臉、頭髮、球帽或頭盔、捕手面罩）與手套。
## 每一種只產生一次，全隊共用，一顆頭只有一次繪製。座標：-Z 是臉的方向，單位是縮放前的公尺。

const SKULL := Vector3(0.095, 0.11, 0.1)

const PART_FACE := 0
const PART_SKIN := 1
const PART_HAIR := 2
const PART_HAT := 3
const PART_BRIM := 4
const PART_BUTTON := 5
const PART_BARS := 6
const PART_PAD := 7

enum Hat { CAP, HELMET, CATCHER }
enum Hair { NONE, SHORT, MEDIUM, LONG, CURLY, BOB, SPIKY, STRAIGHT, TWIN, PONY }    # BOB 以後是匯入人物用的動漫髮型

static var _heads := {}
static var _gloves := {}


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


## flap：頭盔護耳在哪一側，-1 = 角色左邊、1 = 右邊。
static func head(hat: int, hair: int, flap := -1, anime := false) -> ArrayMesh:
	var key := [hat, hair, flap if hat == Hat.HELMET else 0, anime]
	if _heads.has(key):
		return _heads[key]
	var b := Builder.new()
	_skull(b, anime)
	if hair >= Hair.BOB:
		_hair(b, Hair.MEDIUM)
		_locks(b, hair)
	else:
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
static func _skull(b: Builder, anime := false) -> void:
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
	b.ellipsoid(Vector3(0, -0.014, -0.101), Basis(), Vector3(0.013, 0.013, 0.012) * (0.45 if anime else 1.0), PART_SKIN, Color.WHITE, 5, 8)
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


## 動漫髮型露在帽子外面的部分：瀏海、鬢角，加上後面的長髮。每一束是一條越來越細的扁管。
static func _locks(b: Builder, style: int) -> void:
	var at := func(a: float, e: float, out: float) -> Vector3:
		return Builder.direction(a, e) * (SKULL + Vector3.ONE * out)
	for i in 7:                                   # 瀏海：中間短，往兩側斜
		var a := lerpf(-0.78, 0.78, i / 6.0)
		var tip := 0.10 - 0.16 * absf(a) + (0.05 if i % 2 == 0 else 0.0)
		_lock(b, [at.call(a * 0.92, 0.34, 0.001), at.call(a, 0.2, 0.005), at.call(a * 1.05 + 0.05, tip, 0.012)], 0.019, 0.005)
	var side_len: float = {Hair.BOB: 0.115, Hair.SPIKY: 0.06, Hair.STRAIGHT: 0.17, Hair.TWIN: 0.12, Hair.PONY: 0.10}[style]
	for sx: float in [-1.0, 1.0]:                 # 鬢角
		for k in 2:
			var root: Vector3 = at.call(sx * (1.02 + k * 0.26), 0.25, 0.008)
			_lock(b, [root, root + Vector3(sx * 0.008, -side_len * 0.5, -0.006), root + Vector3(-sx * 0.004, -side_len * (1.0 - k * 0.15), -0.012)], 0.016, 0.008)
	match style:
		Hair.BOB:
			for i in 11:
				var a := lerpf(1.5, TAU - 1.5, i / 10.0)
				_lock(b, [at.call(a, 0.0, 0.010), at.call(a, -0.55, 0.022), at.call(a, -0.98, 0.006)], 0.028, 0.012)
		Hair.SPIKY:
			for row in 2:
				for i in 9:
					var a := lerpf(1.35, TAU - 1.35, (i + row * 0.5) / 9.0)
					var root: Vector3 = at.call(a, -0.28 - row * 0.32, 0.004)
					var out := Builder.direction(a, -0.35 - row * 0.4)
					_lock(b, [root, root + out * 0.035, root + out * 0.075 + Vector3(0, 0.012 - row * 0.03, 0)], 0.026, 0.017)
		Hair.STRAIGHT:
			for i in 11:
				var a := lerpf(1.6, TAU - 1.6, i / 10.0)
				var root: Vector3 = at.call(a, -0.1, 0.010)
				var x := sin(a) * 0.105
				_lock(b, [root, Vector3(x, -0.12, maxf(root.z, 0.05) + 0.03), Vector3(x * 1.05, -0.22, 0.125), Vector3(x * 0.9, -0.33 - 0.02 * (i % 2), 0.13)], 0.027, 0.011)
		Hair.TWIN:
			for sx: float in [-1.0, 1.0]:
				var root := Vector3(sx * 0.092, -0.02, 0.055)
				b.ellipsoid(root + Vector3(sx * 0.012, 0, 0.006), Basis(), Vector3(0.017, 0.017, 0.017), PART_BRIM, Color.WHITE, 5, 8)
				for k in 3:
					var off := Vector3(sx * 0.012 * (k - 1), 0, 0.014 * (k - 1))
					_lock(b, [root + off * 0.3, root + Vector3(sx * 0.062, -0.03, 0.02) + off, root + Vector3(sx * 0.085, -0.15, 0.035) + off * 1.4, root + Vector3(sx * 0.07, -0.28 + 0.02 * k, 0.03) + off], 0.027, 0.020)
		Hair.PONY:
			var root := Vector3(0, 0.0, 0.106)
			b.ellipsoid(root, Basis(), Vector3(0.02, 0.02, 0.016), PART_BRIM, Color.WHITE, 5, 8)
			for k in 3:
				var off := Vector3(0.016 * (k - 1), 0, 0)
				_lock(b, [root + off * 0.4, root + Vector3(0, 0.0, 0.05) + off, root + Vector3(0, -0.12, 0.075) + off * 1.5, root + Vector3(0, -0.27 + 0.02 * k, 0.055) + off], 0.028, 0.022)


## 一束頭髮：沿著 points 走，根部粗、髮尾收尖。width 是貼著頭皮的寬度，thick 是往外的厚度。
static func _lock(b: Builder, points: Array, width: float, thick: float) -> void:
	var rows := 8
	var cols := 6
	var curve := Curve3D.new()
	for i in points.size():
		var t: Vector3 = ((points[mini(i + 1, points.size() - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)) / 6.0
		curve.add_point(points[i], -t, t)
	for r in rows + 1:
		var v := float(r) / rows
		var p := curve.samplef(v * (points.size() - 1))
		var next := curve.samplef(minf(v + 0.04, 1.0) * (points.size() - 1))
		var prev := curve.samplef(maxf(v - 0.04, 0.0) * (points.size() - 1))
		var along := (next - prev).normalized()
		var outward := Vector3(p.x, p.y * 0.3, p.z).normalized()
		var x := along.cross(outward).normalized()
		var y := x.cross(along)
		var w := sqrt(maxf(0.0, 1.0 - pow(v, 2.2))) * (0.75 + 0.25 * sin(minf(v * 2.5, 1.0) * PI * 0.5))
		for c in cols + 1:
			var a := TAU * c / cols
			b.vertex(p + x * cos(a) * width * w + y * sin(a) * thick * w, (x * cos(a) / width + y * sin(a) / thick).normalized(), Vector2(a * 0.12, v), PART_HAIR)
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


# ---------------------------------------------------------------- 手套

## 手套（掛在手骨上）。+Y 是手指方向，+Z 是拇指那側，+X 是手掌朝的方向，原點在手腕。
## mitt 為 true 是捕手的圓形手套。
static func glove(mitt: bool, leather: Color) -> ArrayMesh:
	var key := [mitt, leather]
	if _gloves.has(key):
		return _gloves[key]
	var b := Builder.new()
	var dark := leather.darkened(0.35)
	var lace := leather.lightened(0.45)
	var id := Basis()
	if mitt:
		b.ellipsoid(Vector3(-0.004, 0.115, 0.01), id, Vector3(0.026, 0.128, 0.122), 0, leather, 8, 16)
		b.ellipsoid(Vector3(0.022, 0.115, 0.014), id, Vector3(0.012, 0.085, 0.08), 0, dark, 6, 14)     # 球窩
		for i in 12:                                                                                  # 外圈的厚墊
			var a := lerpf(-0.9, 4.0, i / 11.0)
			b.ellipsoid(Vector3(0.016, 0.115 + sin(a) * 0.104, 0.01 + cos(a) * 0.098), id, Vector3(0.026, 0.032, 0.032), 0, leather, 5, 8)
		b.ellipsoid(Vector3(0.02, 0.2, 0.062), Basis(Vector3.RIGHT, 0.6), Vector3(0.016, 0.03, 0.022), 0, lace, 5, 8)
	else:
		b.ellipsoid(Vector3(-0.004, 0.075, 0.0), id, Vector3(0.026, 0.075, 0.07), 0, leather, 7, 14)
		b.ellipsoid(Vector3(0.02, 0.085, 0.012), id, Vector3(0.012, 0.055, 0.05), 0, dark, 6, 12)
		for i in 4:                                                                                   # 四根手指，往外張開、指尖往掌心彎
			var z := lerpf(-0.062, 0.03, i / 3.0)
			var fan := lerpf(-0.34, 0.10, i / 3.0)
			var length: float = [0.056, 0.066, 0.07, 0.066][i]
			var turn := Basis(Vector3.RIGHT, fan) * Basis(Vector3.BACK, -0.28)
			b.ellipsoid(Vector3(0.004, 0.125, z) + turn * Vector3(0, length * 0.55, 0), turn, Vector3(0.019, length, 0.0175), 0, leather, 6, 9)
		var th := Basis(Vector3.RIGHT, 0.72) * Basis(Vector3.BACK, -0.2)
		b.ellipsoid(Vector3(0.008, 0.055, 0.062) + th * Vector3(0, 0.05, 0), th, Vector3(0.021, 0.07, 0.021), 0, leather, 6, 9)
		var web := Basis(Vector3.RIGHT, 0.42)
		b.ellipsoid(Vector3(0.014, 0.142, 0.075), web, Vector3(0.008, 0.056, 0.034), 0, lace, 6, 10)
		b.ellipsoid(Vector3(0.0, 0.012, 0.002), id, Vector3(0.036, 0.026, 0.052), 0, dark, 5, 12)     # 腕帶
	var mesh := b.st.commit()
	_gloves[key] = mesh
	return mesh
