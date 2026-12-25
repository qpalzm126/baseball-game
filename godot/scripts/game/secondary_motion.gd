extends RefCounted
## 匯入模型上不歸姿勢管的骨頭：頭髮、裙子、絲帶會隨動作擺動，袖子和手臂的輔助骨頭跟著主要的骨頭轉。
## 設定都來自 VRM 檔：0.x 的 secondaryAnimation，1.0 的 VRMC_springBone 和 VRMC_node_constraint。
## 擺動在世界座標裡算（每束的末端是一個有慣性的點，被彈回原本的方向），skinned_character.gd 擺好身體之後逐根呼叫 settle()。

const STEP := 1.0 / 60.0
const NEAR := 14.0                 # 離鏡頭這麼近才算擺動，遠的看不出來
const MOST := 3                    # 同一格最多幾個人算擺動，手機才跑得動
const MIN_DRAG := 0.2              # 很多模型設得很彈，揮棒這麼快的動作會亂甩
const CARRY := 0.7                 # 整個人移動時，頭髮有多少直接跟著走（跑壘時才不會拉成水平）
const MAX_JOINTS := 120
const MAX_JUMP := 0.6              # 一格之內移動超過這麼多公尺就當作換位置，重新開始
const LEAF := 0.07                 # 最末端的骨頭沒有子骨頭，當作 7 公分長
const SKIP := ["bust", "breast", "mune", "oppai", "胸"]      # 這些骨頭不擺動

static var _frame := -1             # 這一格已經算了幾個人
static var _busy := 0

var _joints := {}                  # 骨頭編號 → 這一節的設定和狀態
var _links := {}                   # 骨頭編號 → 跟著別的骨頭轉的規則
var _balls := []                   # 碰撞球：[骨頭, 中心, 半徑, 另一端或 null]
var _spots := []                   # 這一格碰撞球的世界位置：[a, b, 半徑]
var _unit := 1.0                   # 模型的一單位是幾公尺
var _world := Transform3D()
var _turn := Basis()
var _steps := 0
var _left := 0.0
var _last_usec := 0
var _last_origin := Vector3.INF
var _fresh := true
var _on := false


# ---------------------------------------------------------------- 讀檔

## VRM 檔 → {"chains": [{"bones", "ends", stiffness, gravity, drag, radius, "balls"}], "balls", "links"}，骨頭用名字。
static func read(sk: Skeleton3D, state: GLTFState, json: Dictionary) -> Dictionary:
	var out := {"joints": [], "balls": [], "links": []}
	var nodes := state.get_nodes()
	var ext := _dict(json.get("extensions"))
	var name_of := func(i: Variant) -> String:
		if not (i is float or i is int) or int(i) < 0 or int(i) >= nodes.size():
			return ""
		var n: String = (nodes[int(i)] as GLTFNode).resource_name
		return n if sk.find_bone(n) >= 0 else ""
	if ext.has("VRMC_springBone"):
		_read_new(_dict(ext["VRMC_springBone"]), name_of, out)
	else:
		_read_old(_dict(_dict(ext.get("VRM")).get("secondaryAnimation")), sk, name_of, out)
	var list := _list(json.get("nodes"))
	for i in list.size():
		var rule := _dict(_dict(_dict(_dict(list[i]).get("extensions")).get("VRMC_node_constraint")).get("constraint"))
		for kind: String in ["aim", "roll", "rotation"]:
			var r := _dict(rule.get(kind))
			var bone: String = name_of.call(i)
			var source: String = name_of.call(r.get("source"))
			if bone != "" and source != "":
				out["links"].append({"bone": bone, "source": source, "kind": kind, "weight": clampf(_num(r.get("weight"), 1.0), 0.0, 1.0),
					"axis": _axis(str(r.get("aimAxis" if kind == "aim" else "rollAxis", "")))})
	return out


static func _read_new(spring: Dictionary, name_of: Callable, out: Dictionary) -> void:
	var ball_at := {}
	var colliders := _list(spring.get("colliders"))
	for i in colliders.size():
		var c := _dict(colliders[i])
		var bone: String = name_of.call(c.get("node"))
		var shape := _dict(c.get("shape"))
		var kind := "capsule" if shape.has("capsule") else "sphere"
		var s := _dict(shape.get(kind))
		if bone != "" and not s.is_empty():
			ball_at[i] = out["balls"].size()
			out["balls"].append([bone, _vec(s.get("offset")), _num(s.get("radius"), 0.0), _vec(s.get("tail")) if kind == "capsule" else null])
	var groups := _list(spring.get("colliderGroups")).map(func(g: Variant) -> Array:
		return _list(_dict(g).get("colliders")).filter(func(i: Variant) -> bool: return i is float and ball_at.has(int(i))).map(func(i: Variant) -> int: return ball_at[int(i)]))
	for s: Variant in _list(spring.get("springs")):
		var joints := _list(_dict(s).get("joints"))
		var balls := _balls_of(_dict(s).get("colliderGroups"), groups)
		for k in joints.size() - 1:
			var j := _dict(joints[k])
			_add_joint(out, name_of.call(j.get("node")), name_of.call(_dict(joints[k + 1]).get("node")), _num(j.get("stiffness"), 1.0),
				_vec(j.get("gravityDir"), Vector3.DOWN) * _num(j.get("gravityPower"), 0.0), _num(j.get("dragForce"), 0.5), _num(j.get("hitRadius"), 0.0), balls)


static func _read_old(second: Dictionary, sk: Skeleton3D, name_of: Callable, out: Dictionary) -> void:
	var groups := []
	for g: Variant in _list(second.get("colliderGroups")):
		var bone: String = name_of.call(_dict(g).get("node"))
		var mine := []
		for c: Variant in _list(_dict(g).get("colliders")):
			if bone != "":
				mine.append(out["balls"].size())
				out["balls"].append([bone, _vec(_dict(c).get("offset")) * Vector3(1, 1, -1), _num(_dict(c).get("radius"), 0.0), null])      # 0.x 的 z 軸相反
		groups.append(mine)
	for g: Variant in _list(second.get("boneGroups")):
		var d := _dict(g)
		var balls := _balls_of(d.get("colliderGroups"), groups)
		var gravity := _vec(d.get("gravityDir"), Vector3.DOWN) * Vector3(1, 1, -1) * _num(d.get("gravityPower"), 0.0)
		var todo := _list(d.get("bones")).map(func(i: Variant) -> String: return name_of.call(i))
		while not todo.is_empty():         # 底下的骨頭全部都算
			var bone: String = todo.pop_back()
			if bone == "":
				continue
			var kids := Array(sk.get_bone_children(sk.find_bone(bone))).map(func(i: int) -> String: return sk.get_bone_name(i))
			_add_joint(out, bone, kids[0] if not kids.is_empty() else "", _num(d.get("stiffiness"), 1.0), gravity, _num(d.get("dragForce"), 0.4), _num(d.get("hitRadius"), 0.0), balls)
			todo.append_array(kids)


static func _add_joint(out: Dictionary, bone: String, tip: String, stiffness: float, gravity: Vector3, drag: float, radius: float, balls: Array) -> void:
	if bone == "" or out["joints"].size() >= MAX_JOINTS or SKIP.any(func(w: String) -> bool: return bone.to_lower().contains(w)):
		return
	out["joints"].append({"bone": bone, "tip": tip, "stiffness": clampf(stiffness, 0.0, 10.0), "gravity": gravity.limit_length(10.0), "drag": clampf(drag, MIN_DRAG, 1.0), "radius": maxf(radius, 0.0), "balls": balls})


static func _balls_of(picks: Variant, groups: Array) -> Array:
	var out := []
	for i: Variant in _list(picks):
		if i is float and int(i) >= 0 and int(i) < groups.size():
			out.append_array(groups[int(i)])
	return out


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _list(v: Variant) -> Array:
	return v if v is Array else []


static func _num(v: Variant, other: float) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else other


## 1.0 的向量是陣列，0.x 是 {x, y, z}。
static func _vec(v: Variant, other := Vector3.ZERO) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(_num(v[0], 0.0), _num(v[1], 0.0), _num(v[2], 0.0))
	if v is Dictionary:
		return Vector3(_num(v.get("x"), 0.0), _num(v.get("y"), 0.0), _num(v.get("z"), 0.0))
	return other


static func _axis(name: String) -> Vector3:
	var v := Vector3.ZERO
	v["XYZ".find(name.right(1)) if name.right(1) in ["X", "Y", "Z"] else 0] = -1.0 if name.begins_with("Negative") else 1.0
	return v


# ---------------------------------------------------------------- 使用

## rest：每根骨頭靜止時相對父骨頭的位置；parent：父骨頭編號；unit：模型的一單位是幾公尺。
func setup(spec: Dictionary, sk: Skeleton3D, rest: Array, parent: PackedInt32Array, driven: Array, unit: float) -> void:
	_unit = unit
	for b: Array in spec["balls"]:
		_balls.append([sk.find_bone(b[0]), b[1], b[2] * unit, b[3]])
	for l: Dictionary in spec["links"]:
		var i := sk.find_bone(l["bone"])
		var s := sk.find_bone(l["source"])
		if not i in driven and i != s:
			var a := (rest[i] as Transform3D).basis.get_rotation_quaternion()
			var b := (rest[s] as Transform3D).basis.get_rotation_quaternion()
			_links[i] = {"kind": l["kind"], "source": s, "above": parent[s], "axis": l["axis"], "weight": l["weight"], "rest": a, "source_rest": b}
	for j: Dictionary in spec["joints"]:
		var i := sk.find_bone(j["bone"])
		if i in driven or _joints.has(i) or _links.has(i):
			continue
		var tip := sk.find_bone(j["tip"]) if j["tip"] != "" else -1
		var tail: Vector3 = (rest[tip] as Transform3D).origin if tip >= 0 and parent[tip] == i else Vector3.ZERO
		if tail.length() * unit < 0.004:
			var own: Transform3D = rest[i]
			tail = own.basis.inverse() * own.origin.normalized() * LEAF / unit
		if tail.length() * unit > 0.004:
			_joints[i] = {"tail": tail, "stiffness": j["stiffness"], "gravity": j["gravity"], "keep": 1.0 - float(j["drag"]), "radius": float(j["radius"]) * unit, "balls": j["balls"], "most": 0.80 if str(j["bone"]).to_lower().contains("skirt") else 0.17, "now": Vector3.ZERO, "was": Vector3.ZERO}


func is_empty() -> bool:
	return _joints.is_empty() and _links.is_empty()


func restart() -> void:
	_fresh = true


## 每一格開始：world 是骨架標準空間 → 世界，g 是已經擺好的骨頭。dt < 0 時看真正過了多久。
func begin(world: Transform3D, g: Array, eye: Variant, dt := -1.0) -> void:
	var usec := Time.get_ticks_usec()
	if dt < 0.0:
		dt = (usec - _last_usec) * 0.000001 * Engine.time_scale
	_last_usec = usec
	_on = not _joints.is_empty() and (eye == null or world.origin.distance_to(eye) < NEAR)
	if _on and eye != null:
		if _frame != Engine.get_process_frames():
			_frame = Engine.get_process_frames()
			_busy = 0
		_busy += 1
		_on = _busy <= MOST
	if not _on:
		_fresh = true
		return
	var moved := world.origin - _last_origin
	_last_origin = world.origin
	if not moved.is_finite() or moved.length() > MAX_JUMP or dt > 0.5:
		_fresh = true
	_world = world
	_turn = world.basis.orthonormalized()
	_left = minf(_left + dt, STEP * 2.0)
	_steps = int(_left / STEP + 0.001)
	_left -= _steps * STEP
	_spots.clear()
	for b: Array in _balls:
		var t: Transform3D = world * (g[b[0]] as Transform3D)
		var a: Vector3 = t * (b[1] as Vector3)
		_spots.append([a, a if b[3] == null else t * (b[3] as Vector3), b[2]])
	if not _fresh:
		var carry := moved * CARRY
		for i: int in _joints:
			_joints[i]["now"] += carry
			_joints[i]["was"] += carry


func finish() -> void:
	if _on:
		_fresh = false


func has(i: int) -> bool:
	return _links.has(i) or (_on and _joints.has(i))


## 這根骨頭現在的樣子。t 是照靜止姿勢接在父骨頭上的樣子。
func settle(i: int, t: Transform3D, g: Array) -> Transform3D:
	if _links.has(i):
		return _follow(_links[i], t, g)
	var j: Dictionary = _joints[i]
	var from := _world * t.origin
	var out: Vector3 = _world.basis * (t.basis * (j["tail"] as Vector3))
	var length := out.length()
	var rest := out / length
	if _fresh:
		j["now"] = from + out
		j["was"] = j["now"]
	var now: Vector3 = j["now"]
	var was: Vector3 = j["was"]
	var push: Vector3 = (rest * float(j["stiffness"]) + (j["gravity"] as Vector3)) * STEP
	for k in _steps:
		var next := now + (now - was) * float(j["keep"]) + push
		next = from + (next - from).normalized() * length
		for b: int in j["balls"]:
			var spot: Array = _spots[b]
			var a: Vector3 = spot[0]
			if spot[0] != spot[1]:
				a = Geometry3D.get_closest_point_to_segment(next, spot[0], spot[1])
			var gap: float = spot[2] + float(j["radius"])
			var d := next - a
			if d.length_squared() < gap * gap and d.length_squared() > 0.000001:
				next = from + (a + d.normalized() * gap - from).normalized() * length
		was = now
		now = next
	var dir := (now - from).normalized()
	var most: float = j["most"]             # 不會整片翻過去
	if dir.dot(rest) < most:
		var side := (dir - rest * dir.dot(rest)).normalized()
		dir = rest * most + side * sqrt(1.0 - most * most) if side != Vector3.ZERO else rest
		now = from + dir * length
	j["now"] = now
	j["was"] = was
	return Transform3D(_turn.inverse() * Basis(Quaternion(rest, dir)) * _turn * t.basis, t.origin)


## 輔助骨頭：aim 是指著另一根骨頭，roll 是跟著它繞軸轉，rotation 是整個跟著轉。
func _follow(l: Dictionary, t: Transform3D, g: Array) -> Transform3D:
	var weight: float = l["weight"]
	var source: Transform3D = g[l["source"]]
	if l["kind"] == "aim":
		var to := source.origin - t.origin
		if to.length_squared() < 0.000001:
			return t
		var from := (t.basis * (l["axis"] as Vector3)).normalized()
		return Transform3D(Basis(Quaternion.IDENTITY.slerp(Quaternion(from, to.normalized()), weight)) * t.basis, t.origin)
	if int(l["above"]) < 0:
		return t
	var rest: Quaternion = l["rest"]
	var source_rest: Quaternion = l["source_rest"]
	var local := ((g[l["above"]] as Transform3D).basis.inverse() * source.basis).get_rotation_quaternion()
	var turned := rest.inverse() * local * source_rest.inverse() * rest
	if l["kind"] == "roll":
		turned = Quaternion(l["axis"], turned * (l["axis"] as Vector3)).inverse() * turned
	return Transform3D(t.basis * Basis(Quaternion.IDENTITY.slerp(turned.normalized(), weight)), t.origin)
