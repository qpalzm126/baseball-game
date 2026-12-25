extends SceneTree
## 做出野手手套和捕手手套的模型 assets/characters/glove.res、mitt.res。
## 先用距離場把每根皮指、掌心、網檔揉在一起（所以接縫圓滑、凹槽自然），再轉成網格、減面、加上皮繩。
## 座標：原點是手腕，+Y 沿著手指、+X 是手掌朝的方向、+Z 是拇指那側（公尺）。
## 頂點色：r = 皮革深淺，g = 1 的地方是皮繩和滾邊。
##
## 改了形狀之後重跑：godot --headless --path godot -s res://tools/bake_glove.gd

const STEP := 0.004
const FACES := 9500           # 皮革部分最多幾個三角形

var _blobs: Array = []        # [種類, 參數…, 融合距離]
var _cuts: Array = []
var _web: Array = []
var _low := Vector3(-0.075, -0.04, -0.12)
var _high := Vector3(0.15, 0.33, 0.20)


func _initialize() -> void:
	_save(_fielder(), "res://assets/characters/glove.res")
	_save(_catcher(), "res://assets/characters/mitt.res")
	quit()


func _save(mesh: ArrayMesh, path: String) -> void:
	print(path, " ", ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS), " tris ", mesh.surface_get_array_index_len(0) / 3, " bytes ", FileAccess.get_file_as_bytes(path).size())


# ---------------------------------------------------------------- 形狀

## 一根皮指：從 base 往上長，fan 是往拇指側張開的角度，bends 是每一節往掌心彎多少。
func _stall(base: Vector3, fans: Array, bends: Array, lengths: Array) -> PackedVector3Array:
	var out := PackedVector3Array([base])
	for i in lengths.size():
		var d := Vector3(sin(bends[i]), cos(bends[i]) * cos(fans[i]), cos(bends[i]) * sin(fans[i]))
		out.append(out[-1] + d * float(lengths[i]))
	return out


func _add_stall(points: PackedVector3Array, r0: float, r1: float, k: float) -> void:
	var n := points.size() - 1
	for i in n:
		_blobs.append(["capsule", points[i], points[i + 1], lerpf(r0, r1, float(i) / n), lerpf(r0, r1, float(i + 1) / n), k])


static func _along(points: PackedVector3Array, u: float) -> Vector3:
	var f := clampf(u, 0.0, 1.0) * (points.size() - 1)
	var i := mini(int(f), points.size() - 2)
	return points[i].lerp(points[i + 1], f - i)


func _cuff() -> void:
	_blobs.append(["ellipsoid", Vector3(0.018, 0.020, -0.036), Vector3(0.024, 0.036, 0.042), 0.016])
	_blobs.append(["ellipsoid", Vector3(0.018, 0.030, 0.044), Vector3(0.024, 0.046, 0.036), 0.016])
	for i in 14:           # 手腕開口的一圈厚邊
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		_blobs.append(["capsule", Vector3(sin(a) * 0.036, -0.012, cos(a) * 0.056), Vector3(sin(b) * 0.036, -0.012, cos(b) * 0.056), 0.0095, 0.0095, 0.007])
	for i in 4:            # 手背的扣帶
		var a := lerpf(-0.052, 0.052, i / 4.0)
		var b := lerpf(-0.052, 0.052, (i + 1) / 4.0)
		_blobs.append(["capsule", Vector3(-0.030 + a * a * 5.0, 0.013, a), Vector3(-0.030 + b * b * 5.0, 0.013, b), 0.0125, 0.0125, 0.004])
	_cuts.append(["ellipsoid", Vector3(-0.052, 0.044, 0.0), Vector3(0.030, 0.020, 0.042), 0.004])     # 手背的開口


func _fielder() -> ArrayMesh:
	_blobs = []
	_cuts = []
	_web = []
	_blobs.append(["box", Vector3(0.002, 0.066, 0.0), Vector3(0.006, 0.050, 0.050), 0.024, 0.012])
	_cuff()
	var stalls: Array[PackedVector3Array] = []
	for i in 4:            # 小指、無名指、中指、食指
		var fan: float = [-0.13, -0.05, 0.02, 0.08][i]
		var length: float = [0.128, 0.148, 0.156, 0.150][i]
		var p := _stall(Vector3(0.0, 0.098, [-0.064, -0.022, 0.020, 0.062][i]), [fan, fan * 0.7, fan * 0.3, 0.0], [0.05, 0.20, 0.42, 0.66], [length * 0.3, length * 0.28, length * 0.24, length * 0.18])
		stalls.append(p)
		_add_stall(p, 0.0268, 0.0228, 0.0045)
	var thumb := _stall(Vector3(0.004, 0.030, 0.062), [1.02, 0.66, 0.26, 0.0], [0.12, 0.30, 0.48, 0.62], [0.062, 0.056, 0.048, 0.034])
	_add_stall(thumb, 0.0300, 0.0240, 0.012)
	_cuts.append(["ellipsoid", Vector3(0.068, 0.112, 0.034), Vector3(0.046, 0.082, 0.064), 0.010])     # 球窩
	# 球檔：兩條直的、四條橫的皮條編在食指和拇指中間
	var finger := stalls[3]
	var rows: Array[PackedVector3Array] = []
	for i in 5:
		var a := _along(finger, lerpf(0.16, 0.90, i / 4.0))
		var b := _along(thumb, lerpf(0.42, 1.0, i / 4.0))
		var row := PackedVector3Array()
		for j in 5:
			var u := j / 4.0
			row.append(a.lerp(b, u) + Vector3(-0.012 * sin(u * PI), 0.010 * sin(u * PI) * (i / 4.0), 0.0))
		rows.append(row)
	for i in 5:
		for j in 4:
			_web.append(["capsule", rows[i][j], rows[i][j + 1], 0.0095 if i == 4 else 0.0072, 0.0095 if i == 4 else 0.0072, 0.004])
	for j in [1, 2, 3]:
		for i in 4:
			_web.append(["capsule", rows[i][j], rows[i + 1][j], 0.0072, 0.0072, 0.004])
	var st := _solid()
	# 滾邊：每根皮指背面中間一條；皮繩：把指尖串在一起，掌根也有一排
	for p in stalls + [thumb]:
		var line := PackedVector3Array()
		for i in 9:
			line.append(_surface(_along(p, lerpf(0.10, 0.93, i / 8.0)), Vector3(-1.0, 0.25, 0.0), 0.0004))
		_tube(st, line, 0.0024, Color(0.9, 0.75, 0))
	var tips := PackedVector3Array()
	for p in stalls:
		for side in [-0.6, 0.6]:
			tips.append(_surface(_along(p, 0.80), Vector3(-1.0, 0.0, side), 0.0012))
	_tube(st, tips, 0.0028, Color(1, 1, 0))
	tips = PackedVector3Array()
	for p in stalls:
		for side in [-0.6, 0.6]:
			tips.append(_surface(_along(p, 0.74), Vector3(1.0, 0.0, side), 0.0012))
	_tube(st, tips, 0.0028, Color(1, 1, 0))
	_heel_lace(st, 0.050)
	for i in [1, 2, 3]:    # 球檔綁在拇指上的繩結
		var at := _surface(rows[i][4], Vector3(-0.6, 0.0, 1.0), 0.001)
		_tube(st, PackedVector3Array([at + Vector3(0, -0.006, 0), at + Vector3(-0.001, 0, 0.002), at + Vector3(0, 0.006, 0)]), 0.0028, Color(1, 1, 0))
	return _finish(st)


func _catcher() -> ArrayMesh:
	_blobs = []
	_cuts = []
	_web = []
	_blobs.append(["box", Vector3(0.004, 0.066, 0.0), Vector3(0.008, 0.050, 0.050), 0.026, 0.02])
	_cuff()
	_blobs.append(["ellipsoid", Vector3(0.006, 0.150, -0.026), Vector3(0.040, 0.140, 0.092), 0.022])
	var thumb := _stall(Vector3(0.006, 0.040, 0.062), [0.85, 0.50, 0.12, -0.1], [0.08, 0.14, 0.22, 0.3], [0.058, 0.058, 0.055, 0.035])
	_add_stall(thumb, 0.036, 0.030, 0.02)
	var top := _stall(Vector3(0.010, 0.120, 0.052), [0.08, 0.02, -0.12, -0.3], [0.04, 0.10, 0.20, 0.30], [0.045, 0.045, 0.045, 0.035])
	_add_stall(top, 0.030, 0.026, 0.02)
	# 外圈的厚墊
	for i in 16:
		var a := lerpf(-0.25, 3.5, i / 16.0)
		var b := lerpf(-0.25, 3.5, (i + 1) / 16.0)
		var rim := func(t: float) -> Vector3: return Vector3(0.024, 0.140 + cos(t) * 0.118, -0.026 - sin(t) * 0.076)
		_blobs.append(["capsule", rim.call(a), rim.call(b), 0.021, 0.021, 0.012])
	_cuts.append(["ellipsoid", Vector3(0.076, 0.138, 0.012), Vector3(0.056, 0.082, 0.078), 0.012])
	var rows: Array[PackedVector3Array] = []
	for i in 4:
		var a := _along(top, lerpf(0.2, 0.92, i / 3.0))
		var b := _along(thumb, lerpf(0.55, 1.0, i / 3.0))
		rows.append(PackedVector3Array([a, a.lerp(b, 0.33) + Vector3(-0.008, 0, 0), a.lerp(b, 0.67) + Vector3(-0.008, 0, 0), b]))
	for i in 4:
		for j in 3:
			_web.append(["capsule", rows[i][j], rows[i][j + 1], 0.010, 0.010, 0.004])
			if i < 3 and j > 0:
				_web.append(["capsule", rows[i][j], rows[i + 1][j], 0.009, 0.009, 0.004])
	var st := _solid()
	var rim_lace := PackedVector3Array()
	for i in 25:           # 外圈一整排皮繩
		var a := lerpf(-0.2, 3.3, i / 24.0)
		var c := Vector3(0.024, 0.140 + cos(a) * 0.118, -0.026 - sin(a) * 0.076)
		var out := Vector3(0.0, cos(a), -sin(a))
		rim_lace.append(_surface(c, out + Vector3(0.9 if i % 2 == 0 else -0.5, 0, 0), 0.0012))
	_tube(st, rim_lace, 0.0030, Color(1, 1, 0))
	_heel_lace(st, 0.054)
	return _finish(st)


func _heel_lace(st: Dictionary, half: float) -> void:
	var line := PackedVector3Array()
	for i in 11:
		var z := lerpf(-half, half, i / 10.0)
		line.append(_surface(Vector3(0.0, 0.012 if i % 2 == 0 else 0.002, z), Vector3(1.0, -0.1, z * 8.0), 0.0012))
	_tube(st, line, 0.0026, Color(1, 1, 0))


# ---------------------------------------------------------------- 距離場

static func _shape(b: Array, p: Vector3) -> float:
	match b[0]:
		"capsule":
			var ab: Vector3 = b[2] - b[1]
			var h := clampf((p - b[1]).dot(ab) / ab.length_squared(), 0.0, 1.0)
			return (p - b[1] - ab * h).length() - lerpf(b[3], b[4], h)
		"box":
			var q: Vector3 = (p - (b[1] as Vector3)).abs() - (b[2] as Vector3)
			return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - float(b[3])
	var r: Vector3 = b[2]
	var v: Vector3 = (p - (b[1] as Vector3)) / r
	var k := v.length()
	return -minf(r.x, minf(r.y, r.z)) if k < 0.001 else k * (k - 1.0) / (v / r).length()


static func _join(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


func _field(p: Vector3) -> float:
	var d := 1.0
	for b: Array in _blobs:
		d = _join(d, _shape(b, p), b[-1])
	for c: Array in _cuts:
		d = -_join(-d, _shape(c, p), c[-1])
	for w: Array in _web:
		d = _join(d, _shape(w, p), w[-1])
	return d


func _normal(p: Vector3) -> Vector3:
	var e := 0.0012
	return Vector3(_field(p + Vector3(e, 0, 0)) - _field(p - Vector3(e, 0, 0)), _field(p + Vector3(0, e, 0)) - _field(p - Vector3(0, e, 0)), _field(p + Vector3(0, 0, e)) - _field(p - Vector3(0, 0, e))).normalized()


## 從裡面的一點往 dir 走到表面。
func _surface(from: Vector3, dir: Vector3, lift: float) -> Vector3:
	var d := dir.normalized()
	var t := 0.0
	while t < 0.08 and _field(from + d * t) < 0.0:
		t += 0.001
	return from + d * (t + lift)


# ---------------------------------------------------------------- 網格

func _solid() -> Dictionary:
	var n := Vector3i(((_high - _low) / STEP).ceil()) + Vector3i.ONE
	var grid := PackedFloat32Array()
	grid.resize(n.x * n.y * n.z)
	for z in n.z:
		for y in n.y:
			for x in n.x:
				grid[x + n.x * (y + n.y * z)] = _field(_low + Vector3(x, y, z) * STEP)
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var cell := {}
	var at := func(x: int, y: int, z: int) -> float: return grid[x + n.x * (y + n.y * z)]
	for z in n.z - 1:
		for y in n.y - 1:
			for x in n.x - 1:
				var sum := Vector3.ZERO
				var hits := 0
				for axis in 3:
					for c in 4:
						var a := Vector3i.ZERO
						a[(axis + 1) % 3] = c & 1
						a[(axis + 2) % 3] = c >> 1
						var b := a
						b[axis] = 1
						var fa: float = at.call(x + a.x, y + a.y, z + a.z)
						var fb: float = at.call(x + b.x, y + b.y, z + b.z)
						if (fa < 0.0) != (fb < 0.0):
							sum += Vector3(a).lerp(Vector3(b), fa / (fa - fb))
							hits += 1
				if hits == 0:
					continue
				var p := _low + (Vector3(x, y, z) + sum / hits) * STEP
				var nn := _normal(p)
				p -= nn * _field(p)
				cell[Vector3i(x, y, z)] = out["v"].size()
				out["v"].append(p)
				out["n"].append(nn)
				# 凹進去的地方比較深，球窩磨得比較亮，網檔的皮顏色淺一點
				var open := clampf(_field(p + nn * 0.014) / 0.014, 0.0, 1.0)
				var web := 1.0
				for w: Array in _web:
					web = minf(web, _shape(w, p))
				var tone := lerpf(0.38, 1.0, open) * (1.10 if web < 0.002 else 1.0)
				if p.y < 0.0:
					tone *= 0.72
				var inside := p.x < -0.010 and p.y > 0.026 and p.y < 0.062 and absf(p.z) < 0.040 and _shape(_cuts[0], p) < 0.003
				if inside:                         # 手背開口裡面
					tone *= 0.45
				out["c"].append(Color(tone / 1.2, 0.42 * smoothstep(0.003, 0.0, web), 0))
	for key: Vector3i in cell:
		for axis in 3:
			var u := Vector3i.ZERO
			var w := Vector3i.ZERO
			u[(axis + 1) % 3] = 1
			w[(axis + 2) % 3] = 1
			if not (cell.has(key - u) and cell.has(key - w) and cell.has(key - u - w)):
				continue
			var e := key
			e[axis] += 1
			var fa: float = at.call(key.x, key.y, key.z)
			var fb: float = at.call(e.x, e.y, e.z)
			if (fa < 0.0) == (fb < 0.0):
				continue
			var q := [cell[key], cell[key - u], cell[key - u - w], cell[key - w]]
			if fa < 0.0:
				q.reverse()
			out["i"].append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	return _reduce(out)


## 減面，只留用得到的頂點。
func _reduce(m: Dictionary) -> Dictionary:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(m))
	im.generate_lods(25.0, 60.0, [])
	var pick: PackedInt32Array = m["i"]
	for l in im.get_surface_lod_count(0):
		pick = im.get_surface_lod_indices(0, l)
		print("  lod ", pick.size() / 3)
		if pick.size() / 3 <= FACES:
			break
	print("  ", m["i"].size() / 3, " -> ", pick.size() / 3)
	var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var remap := {}
	for k in pick:
		if not remap.has(k):
			remap[k] = out["v"].size()
			for f: String in ["v", "n", "c"]:
				out[f].append(m[f][k])
		out["i"].append(remap[k])
	return out


func _tube(m: Dictionary, points: PackedVector3Array, r: float, color: Color) -> void:
	const SIDES := 5
	var base: int = m["v"].size()
	for i in points.size():
		var d := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var x := d.cross(Vector3(0.31, 0.17, 0.93)).normalized()
		var y := d.cross(x)
		for s in SIDES:
			var o := x * cos(TAU * s / SIDES) + y * sin(TAU * s / SIDES)
			m["v"].append(points[i] + o * (r if i > 0 and i < points.size() - 1 else r * 0.4))
			m["n"].append(o)
			m["c"].append(color)
	for i in points.size() - 1:
		for s in SIDES:
			var a := base + i * SIDES + s
			var b := base + i * SIDES + (s + 1) % SIDES
			m["i"].append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])


func _arrays(m: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = m["v"]
	a[Mesh.ARRAY_NORMAL] = m["n"]
	a[Mesh.ARRAY_COLOR] = m["c"]
	a[Mesh.ARRAY_INDEX] = m["i"]
	return a


func _finish(m: Dictionary) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays(m))
	im.generate_lods(40.0, 60.0, [])
	return im.get_mesh()
