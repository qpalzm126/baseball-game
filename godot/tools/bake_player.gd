extends SceneTree
## 把 Quaternius 底模烤成遊戲用的球員模型 assets/characters/player.scn。
## 底模是貼身的肌肉人；這裡把球衣、球褲、球鞋的範圍抹平再往外推，變成寬鬆的布料與鞋子，
## 刪掉看不到的頭，並產生 LOD。靜止姿勢的座標存在 CUSTOM0，著色器用它決定每個像素是球衣、皮膚還是襪子。
##
## 改了底模或布料形狀之後重跑：godot --headless --path godot -s res://tools/bake_player.gd

const SOURCE := "res://assets/characters/ubc/Superhero_Male_FullBody.gltf"
const OUT := "res://assets/characters/player.scn"
const OUT_FINE := "res://assets/characters/player_fine.scn"      # 手指磨圓的版本，給近看的人用
const ARM_AXIS := Vector2(1.455, -0.07)    # 手臂軸線的 y、z（T-pose）


func _initialize() -> void:
	_make(OUT, false)
	_make(OUT_FINE, true)
	quit()


func _make(path: String, fine: bool) -> void:
	var model: Node3D = (load(SOURCE) as PackedScene).instantiate()
	var body: MeshInstance3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "SuperHero_Male":
			body = mi
		else:
			mi.get_parent().remove_child(mi)
			mi.free()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	body.mesh = _bake(body, sk, fine)
	body.name = "Body"
	model.name = "Player"
	model.scene_file_path = ""
	for n in model.find_children("*", "", true, false):
		n.owner = model
	var packed := PackedScene.new()
	packed.pack(model)
	print("saved: ", ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS), " bytes ", FileAccess.get_file_as_bytes(path).size())
	model.free()


func _bake(mi: MeshInstance3D, sk: Skeleton3D, fine: bool) -> ArrayMesh:
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := bones.size() / verts.size()

	# 依主要骨頭找出頭部，整顆頭都在 Q 版頭裡面，刪掉
	var is_head := PackedByteArray()
	is_head.resize(verts.size())
	for k in verts.size():
		var best := 0
		for j in per:
			if weights[k * per + j] > weights[k * per + best]:
				best = j
		var bind := bones[k * per + best]
		var bone := String(mi.skin.get_bind_name(bind))
		if bone == "":
			bone = sk.get_bone_name(mi.skin.get_bind_bone(bind))
		is_head[k] = 1 if bone == "Head" else 0

	# 同位置的頂點（UV 接縫）視為同一點，抹平時才不會裂開
	var weld := {}
	var id := PackedInt32Array()
	id.resize(verts.size())
	var pos: PackedVector3Array = []
	for k in verts.size():
		var key := verts[k].snapped(Vector3.ONE * 0.00002)
		if not weld.has(key):
			weld[key] = pos.size()
			pos.append(verts[k])
		id[k] = weld[key]
	var rest := pos.duplicate()
	var near: Array = []
	near.resize(pos.size())
	for i in pos.size():
		near[i] = {}
	var kept := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var a := index[t]
		var b := index[t + 1]
		var c := index[t + 2]
		if is_head[a] and is_head[b] and is_head[c]:
			continue
		kept.append_array([a, b, c])
		for e in [[a, b], [b, c], [c, a]]:
			near[id[e[0]]][id[e[1]]] = true
			near[id[e[1]]][id[e[0]]] = true

	# 抹平肌肉與腳趾
	for step in 30:
		var next := pos.duplicate()
		for i in pos.size():
			var w := _smoothing(rest[i], step)
			if w <= 0.0 or near[i].is_empty():
				continue
			var sum := Vector3.ZERO
			for j in near[i]:
				sum += pos[j]
			next[i] = pos[i].lerp(sum / near[i].size(), w)
		pos = next

	# 往外推出布料厚度，再重算法線
	var n0 := _normals(pos, kept, id)
	for i in pos.size():
		pos[i] += n0[i] * _thickness(rest[i]) + _flare(rest[i])
		if rest[i].y < 0.13 and absf(rest[i].x) < 0.3:
			pos[i].y = maxf(pos[i].y, 0.0)
	var n1 := _normals(pos, kept, id)

	# 底下都以焊接過的點為準
	var tris := PackedInt32Array()
	for k in kept:
		tris.append(id[k])
	var pull: Array[Dictionary] = []
	pull.resize(pos.size())
	for k in verts.size():
		if pull[id[k]].is_empty():
			for j in per:
				if weights[k * per + j] > 0.0:
					pull[id[k]][bones[k * per + j]] = weights[k * per + j]
	if fine:
		tris = _refine_hands(pos, tris, pull, rest)
	n1 = _normals(pos, tris, PackedInt32Array(range(pos.size())))

	# 只留用得到的頂點
	var remap := {}
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var v2 := PackedVector3Array()
	var nn := PackedVector3Array()
	var custom := PackedFloat32Array()
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	var ix := PackedInt32Array()
	for i in tris:
		if not remap.has(i):
			remap[i] = v2.size()
			v2.append(pos[i])
			nn.append(n1[i])
			custom.append_array([pos[i].x, pos[i].y, pos[i].z])
			var best: Array = pull[i].keys()
			best.sort_custom(func(x: int, y: int) -> bool: return pull[i][x] > pull[i][y])
			var total := 0.0
			for j in mini(per, best.size()):
				total += pull[i][best[j]]
			for j in per:
				bo.append(best[j] if j < best.size() else 0)
				we.append(pull[i][best[j]] / total if j < best.size() else 0.0)
		ix.append(remap[i])
	out[Mesh.ARRAY_VERTEX] = v2
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_CUSTOM0] = custom
	out[Mesh.ARRAY_BONES] = bo
	out[Mesh.ARRAY_WEIGHTS] = we
	out[Mesh.ARRAY_INDEX] = ix
	var flags: int = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if per == 8:
		flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, null, "", flags)
	im.generate_lods(25.0, 60.0, [])
	print("verts ", v2.size(), " tris ", ix.size() / 3, " lods ", im.get_surface_lod_count(0))
	for l in im.get_surface_lod_count(0):
		print("  lod ", l, " tris ", im.get_surface_lod_indices(0, l).size() / 3, " size ", im.get_surface_lod_size(0, l))
	return im.get_mesh()


## 手掌和手指切細一次再磨圓（Loop 細分），近看手指才不會是方的。旁邊的三角形跟著切，不會裂開。
func _refine_hands(pos: PackedVector3Array, tris: PackedInt32Array, pull: Array[Dictionary], rest: PackedVector3Array) -> PackedInt32Array:
	var is_hand := func(i: int) -> bool: return absf(rest[i].x) > 0.67 and rest[i].y > 1.2
	var across := {}         # 邊 -> 兩側對面的點
	var ring := {}           # 點 -> 鄰居
	var fixed := {}          # 旁邊有不切的三角形：位置不動
	for t in range(0, tris.size(), 3):
		var tri := [tris[t], tris[t + 1], tris[t + 2]]
		var inside: bool = tri.all(is_hand)
		for e in 3:
			var a: int = tri[e]
			var b: int = tri[(e + 1) % 3]
			if not inside:
				fixed[a] = true
				continue
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not across.has(key):
				across[key] = []
			across[key].append(tri[(e + 2) % 3])
			for pair: Array in [[a, b], [b, a]]:
				if not ring.has(pair[0]):
					ring[pair[0]] = {}
				ring[pair[0]][pair[1]] = true
	var old := pos.duplicate()
	var middle := {}
	for key: Vector2i in across:
		var o: Array = across[key]
		var p := (old[key.x] + old[key.y]) * 0.5
		if o.size() == 2:
			p = (old[key.x] + old[key.y]) * 0.375 + (old[o[0]] + old[o[1]]) * 0.125
		middle[key] = pos.size()
		pos.append(p)
		rest.append((rest[key.x] + rest[key.y]) * 0.5)
		var mix := {}
		for i in [key.x, key.y]:
			for bone: int in pull[i]:
				mix[bone] = mix.get(bone, 0.0) + pull[i][bone] * 0.5
		pull.append(mix)
	for i: int in ring:
		if fixed.has(i):
			continue
		var n: int = ring[i].size()
		var beta := 3.0 / 16.0 if n == 3 else 3.0 / (8.0 * n)
		var sum := Vector3.ZERO
		for j: int in ring[i]:
			sum += old[j]
		# 細分會讓細的東西縮水，手指只收一半
		pos[i] = old[i].lerp(old[i] * (1.0 - n * beta) + sum * beta, 0.7)
	var out := PackedInt32Array()
	for t in range(0, tris.size(), 3):
		var c := [tris[t], tris[t + 1], tris[t + 2]]
		var m := []
		for e in 3:
			m.append(middle.get(Vector2i(mini(c[e], c[(e + 1) % 3]), maxi(c[e], c[(e + 1) % 3])), -1))
		var loop := []
		for e in 3:
			loop.append(c[e])
			if m[e] >= 0:
				loop.append(m[e])
		if loop.size() == 6:
			out.append_array([c[0], m[0], m[2], m[0], c[1], m[1], m[2], m[1], c[2], m[0], m[1], m[2]])
		elif loop.size() == 3:
			out.append_array(c)
		else:                # 邊界：從切出來的點扇形連出去
			var s: int = loop.find(m.filter(func(x: int) -> bool: return x >= 0)[0])
			for e in range(1, loop.size() - 1):
				out.append_array([loop[s], loop[(s + e) % loop.size()], loop[(s + e + 1) % loop.size()]])
	return out


func _normals(pos: PackedVector3Array, index: PackedInt32Array, id: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(pos.size())
	for t in range(0, index.size(), 3):
		var a := id[index[t]]
		var b := id[index[t + 1]]
		var c := id[index[t + 2]]
		var n := (pos[c] - pos[a]).cross(pos[b] - pos[a])
		out[a] += n
		out[b] += n
		out[c] += n
	for i in out.size():
		out[i] = out[i].normalized()
	return out


## 這一輪抹平的強度。
func _smoothing(p: Vector3, step: int) -> float:
	var ax := absf(p.x)
	if ax < 0.3 and p.y < 0.13:                     # 鞋子：腳趾要整個抹掉
		return 0.5 if step < 14 else 0.0
	if ax < 0.3 and p.y < 0.44:                     # 襪子
		return 0.4 if step < 4 else 0.0
	if ax < 0.3 and p.y < 0.985:                    # 球褲
		return 0.5 if step < 16 else 0.0
	if p.y < 1.53 and ax < 0.365:                   # 球衣
		return 0.5 * smoothstep(1.53, 1.48, p.y) if step < 26 else 0.0
	return 0.0


func _thickness(p: Vector3) -> float:
	var ax := absf(p.x)
	if ax < 0.3 and p.y < 0.13:
		return 0.016
	if ax < 0.3 and p.y < 0.40:
		return 0.005
	if ax < 0.3 and p.y < 0.985:                    # 膝蓋附近最寬鬆
		return 0.016 + 0.004 * smoothstep(0.75, 0.5, p.y) + 0.004 * smoothstep(0.8, 0.95, p.y)
	if ax < 0.365 and p.y < 1.545:
		if ax < 0.2 and p.y < 1.02:                 # 腰帶
			return 0.014
		# 下擺紮進褲頭，往上一點蓬出來
		var blouse := 0.012 * smoothstep(1.02, 1.05, p.y) * smoothstep(1.17, 1.07, p.y)
		return 0.022 * smoothstep(1.55, 1.50, p.y) + blouse
	if ax > 0.37 and p.y > 1.2:                     # 手臂收細一點，配合 Q 版的頭
		return -0.006 * smoothstep(0.37, 0.42, ax) * smoothstep(0.68, 0.6, ax)
	return 0.0


## 袖口往外張開。
func _flare(p: Vector3) -> Vector3:
	var ax := absf(p.x)
	if ax < 0.22 or ax > 0.365 or p.y < 1.3:
		return Vector3.ZERO
	var r := Vector2(p.y, p.z) - ARM_AXIS
	var d := r.normalized() * 0.014 * smoothstep(0.24, 0.35, ax)
	return Vector3(signf(p.x) * 0.012 * smoothstep(0.3, 0.35, ax), d.x, d.y)
