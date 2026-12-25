extends RefCounted
## 讀玩家匯入的 3D 人物（VRM 或 GLB），整理成 skinned_character.gd 能驅動的骨架。
##
## 骨頭的對應：VRM 檔案裡有標準的人形骨架表；一般的 GLB 就用骨頭名字猜（Mixamo、VRoid、Unreal、Blender 常見的命名）。
## 對應好之後算出「標準空間」：公尺、面向 +Z、腳底在 y = 0、腿長跟遊戲的球員一樣，這樣同一套姿勢兩種模型都能用。

const MAX_BYTES := 40 * 1024 * 1024
const MAX_VERTICES := 250000
const MAX_TEXTURE := 1024          # 貼圖縮到這個大小以內，手機的記憶體才夠
const HIP_HEIGHT := 0.93           # 遊戲球員髖關節的高度（公尺）

## VRM 的骨頭名字 → 遊戲骨架的名字（{s} 換成 l／r）。
const BONES := {
	"hips": "pelvis", "spine": "spine_01", "chest": "spine_02", "upperChest": "spine_03", "neck": "neck_01", "head": "Head",
	"Shoulder": "clavicle_{s}", "UpperArm": "upperarm_{s}", "LowerArm": "lowerarm_{s}", "Hand": "hand_{s}",
	"UpperLeg": "thigh_{s}", "LowerLeg": "calf_{s}", "Foot": "foot_{s}", "Toes": "ball_{s}",
	"IndexProximal": "index_01_{s}", "IndexIntermediate": "index_02_{s}", "IndexDistal": "index_03_{s}",
	"MiddleProximal": "middle_01_{s}", "MiddleIntermediate": "middle_02_{s}", "MiddleDistal": "middle_03_{s}",
	"RingProximal": "ring_01_{s}", "RingIntermediate": "ring_02_{s}", "RingDistal": "ring_03_{s}",
	"ThumbMetacarpal": "thumb_01_{s}", "ThumbProximal": "thumb_02_{s}", "ThumbIntermediate": "thumb_03_{s}", "ThumbDistal": "thumb_04_{s}",
	"LittleProximal": "pinky_01_{s}", "LittleIntermediate": "pinky_02_{s}", "LittleDistal": "pinky_03_{s}",
}
## 沒有這些骨頭就擺不出動作。
const NEEDED := ["pelvis", "spine_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
## 一般 GLB 的骨頭名字（去掉前綴、左右和符號、轉小寫之後）→ 遊戲骨架的名字。
const GUESSES := {
	"hips": "pelvis", "hip": "pelvis", "pelvis": "pelvis",
	"spine": "spine_01", "spine01": "spine_01", "spine1": "spine_02", "spine02": "spine_02", "chest": "spine_02", "spine2": "spine_03", "spine03": "spine_03", "upperchest": "spine_03",
	"neck": "neck_01", "neck01": "neck_01", "head": "Head",
	"shoulder": "clavicle", "clavicle": "clavicle", "arm": "upperarm", "upperarm": "upperarm", "forearm": "lowerarm", "lowerarm": "lowerarm", "hand": "hand", "wrist": "hand",
	"upleg": "thigh", "upperleg": "thigh", "thigh": "thigh", "leg": "calf", "lowerleg": "calf", "calf": "calf", "shin": "calf", "knee": "calf",
	"foot": "foot", "ankle": "foot", "toebase": "ball", "toe": "ball", "toes": "ball", "ball": "ball",
}

const Motion := preload("res://scripts/game/secondary_motion.gd")

static var _cache := {}


## 檔案 → 模型，同一個檔案只讀一次。格式見 parse()。
static func load_file(path: String) -> Dictionary:
	if not _cache.has(path):
		_cache[path] = parse(FileAccess.get_file_as_bytes(path))
	return _cache[path]


## 已經讀好的模型直接記住，不用再讀一次檔案。
static func keep(path: String, model: Dictionary) -> void:
	_cache[path] = model


static func forget(path: String) -> void:
	_cache.erase(path)


## 回傳 {"error": 給玩家看的原因}，或 {"scene": PackedScene, "bones": 遊戲骨名 → 骨頭名字, "norm": 骨架空間 → 標準空間, "place": 模型根節點 → 標準空間, "motion": 會擺動的骨頭（見 secondary_motion.gd）}。
static func parse(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() > MAX_BYTES:
		return {"error": "檔案太大了，請用 %d MB 以內的模型" % (MAX_BYTES / 1048576)}
	var json := _json_of(bytes)
	if json.is_empty():
		return {"error": "這不是 VRM 或 GLB 檔，或是檔案壞掉了"}
	for e: Variant in _list(json.get("extensionsRequired")):
		if str(e) in ["KHR_draco_mesh_compression", "EXT_meshopt_compression", "KHR_texture_basisu"]:
			return {"error": "這個模型有壓縮過，請匯出沒有壓縮的版本"}
	if _vertices(json) > MAX_VERTICES:
		return {"error": "模型太精細了，手機會跑不動。請先減面再匯入"}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_buffer(bytes, "", state) != OK:
		return {"error": "讀不出這個模型"}
	var root := doc.generate_scene(state)
	if root == null:
		return {"error": "讀不出這個模型"}
	var out := _prepare(root, state, json)
	root.free()
	return out


static func _list(v: Variant) -> Array:
	return v if v is Array else []


## GLB 開頭的 JSON 區塊。
static func _json_of(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 20 or bytes.decode_u32(0) != 0x46546C67 or bytes.decode_u32(4) != 2 or bytes.decode_u32(16) != 0x4E4F534A:
		return {}
	var n := bytes.decode_u32(12)
	if n > bytes.size() - 20:
		return {}
	var parser := JSON.new()
	if parser.parse(bytes.slice(20, 20 + n).get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {}
	return parser.data


static func _vertices(json: Dictionary) -> int:
	var accessors := _list(json.get("accessors"))
	var seen := {}
	for m: Variant in _list(json.get("meshes")):
		for p: Variant in _list(m.get("primitives") if m is Dictionary else null):
			var at: Variant = p.get("attributes", {}).get("POSITION", -1) if p is Dictionary and p.get("attributes") is Dictionary else -1
			if at is float and int(at) >= 0 and int(at) < accessors.size():
				seen[int(at)] = int(accessors[int(at)].get("count", 0))
	return seen.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


static func _prepare(root: Node, state: GLTFState, json: Dictionary) -> Dictionary:
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	var sk: Skeleton3D = null
	var bones := {}
	for s: Skeleton3D in skeletons:
		var got := _vrm_bones(s, state, json)
		if not _complete(got):
			got = _guess_bones(s)
		if _complete(got) and got.size() > bones.size():
			sk = s
			bones = got
	if sk == null:
		return {"error": "這個模型沒有人形骨架，沒辦法做動作。請用 VRM，或有綁骨架的 GLB"}
	var chain := Transform3D()
	var n: Node = sk
	while n != null:
		if n is Node3D:
			chain = (n as Node3D).transform * chain
		n = n.get_parent()
	var norm := _normalize(sk, chain, bones, root)
	if norm == Transform3D():
		return {"error": "這個模型的骨架比例怪怪的，沒辦法使用"}
	_tidy(root)
	var pack := PackedScene.new()
	_own(root, root)
	if pack.pack(root) != OK:
		return {"error": "讀不出這個模型"}
	return {"scene": pack, "bones": bones, "norm": norm, "place": norm * chain.affine_inverse(), "motion": Motion.read(sk, state, json)}


static func _complete(bones: Dictionary) -> bool:
	return NEEDED.all(func(b: String) -> bool: return bones.has(b))


## VRM 0.x 的骨架表是陣列，1.0 是字典。
static func _vrm_bones(sk: Skeleton3D, state: GLTFState, json: Dictionary) -> Dictionary:
	var ext: Variant = json.get("extensions")
	if not ext is Dictionary:
		return {}
	var table := {}
	for key: String in ["VRMC_vrm", "VRM"]:
		var vrm: Variant = ext.get(key)
		var human: Variant = vrm.get("humanoid") if vrm is Dictionary else null
		var list: Variant = human.get("humanBones") if human is Dictionary else null
		if list is Dictionary:
			for b: String in list:
				if list[b] is Dictionary:
					table[b] = list[b].get("node", -1)
		elif list is Array:
			for b: Variant in list:
				if b is Dictionary:
					table[str(b.get("bone", ""))] = b.get("node", -1)
	var nodes := state.get_nodes()
	var out := {}
	for b: String in table:
		var alias := _alias(b)
		var i := int(table[b]) if table[b] is float else -1
		if alias == "" or i < 0 or i >= nodes.size():
			continue
		var name := (nodes[i] as GLTFNode).resource_name
		if sk.find_bone(name) >= 0:
			out[alias] = name
	return out


static func _alias(vrm: String) -> String:
	for side: String in ["left", "right"]:
		if vrm.begins_with(side):
			return str(BONES.get(vrm.trim_prefix(side), "")).replace("{s}", side[0])
	return str(BONES.get(vrm, ""))


## 用名字猜骨頭。同一個位置有好幾根符合時用最先出現的（通常是上層的）。
static func _guess_bones(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for i in sk.get_bone_count():
		var raw := sk.get_bone_name(i)
		var name := raw.to_lower()
		for prefix: String in ["mixamorig", "j_bip_", "bip01", "bip001", "def-", "def_"]:
			name = name.trim_prefix(prefix)
		var side := ""
		for mark: Array in [["left", "l"], ["right", "r"]]:
			if name.contains(mark[0]):
				side = mark[1]
				name = name.replace(mark[0], "")
		if side == "":
			var parts := name.replace(".", "_").replace("-", "_").replace(" ", "_").replace(":", "_").split("_", false)
			for s: String in ["l", "r"]:
				if s in parts:
					side = s
					parts.remove_at(parts.find(s))
					break
			if parts.size() > 1 and parts[0] == "c":
				parts.remove_at(0)
			name = "".join(parts)
		for ch: String in ["_", ".", "-", " ", ":"]:
			name = name.replace(ch, "")
		var hit: String = GUESSES.get(name, "")
		if hit == "":
			continue
		var paired := not hit in ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
		if paired == (side == ""):
			continue
		var alias := hit + ("_" + side if paired else "")
		if not out.has(alias):
			out[alias] = raw
	return out


## 從骨架空間到標準空間。方向從骨頭的位置判斷，不管模型面向哪邊、哪個軸朝上。
static func _normalize(sk: Skeleton3D, chain: Transform3D, bones: Dictionary, root: Node) -> Transform3D:
	var at := func(b: String) -> Vector3: return chain * sk.get_bone_global_rest(sk.find_bone(bones[b])).origin
	var up := _snap(at.call("Head") - at.call("pelvis"))
	var left: Vector3 = at.call("thigh_l") - at.call("thigh_r")
	left = _snap(left - up * left.dot(up))
	if up == Vector3.ZERO or left == Vector3.ZERO or absf(up.dot(left)) > 0.01:
		return Transform3D()
	var turn := Basis(left, up, left.cross(up)).transposed()
	var hip: Vector3 = turn * ((at.call("thigh_l") + at.call("thigh_r")) * 0.5)
	var ankle: float = minf((turn * at.call("foot_l")).y, (turn * at.call("foot_r")).y)
	var leg := hip.y - ankle
	if leg < 0.0001 or not is_finite(leg):
		return Transform3D()
	# 腳底：用網格的最低點，不合理（例如裙擺、底座）就用腳踝估
	var ground := ankle - leg * 0.09
	var low := INF
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var n: Node = m
		while n != null:
			if n is Node3D:
				t = (n as Node3D).transform * t
			n = n.get_parent()
		if m.mesh:
			low = minf(low, ((Transform3D(turn, Vector3.ZERO) * t) * m.mesh.get_aabb()).position.y)
	if low < ankle and low > ankle - leg * 0.3:
		ground = low
	var s := HIP_HEIGHT / (hip.y - ground)
	return Transform3D(turn.scaled(Vector3.ONE * s), -Vector3(hip.x, ground, hip.z) * s) * chain


## 很接近某個軸就對齊那個軸。
static func _snap(v: Vector3) -> Vector3:
	if v.length() < 0.00001:
		return Vector3.ZERO
	var d := v.normalized()
	var axis := Vector3.ZERO
	axis[d.abs().max_axis_index()] = signf(d[d.abs().max_axis_index()])
	return axis if d.dot(axis) > 0.9 else d


## 拿掉用不到的節點，材質改成在球場燈光下好看、手機跑得動的設定。
static func _tidy(root: Node) -> void:
	for type: String in ["AnimationPlayer", "Camera3D", "Light3D"]:
		for n in root.find_children("*", type, true, false):
			n.get_parent().remove_child(n)
			n.free()
	var done := {}
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 1.0
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or done.has(mat):
				continue
			done[mat] = true
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.metallic = 0.0
			mat.metallic_texture = null
			mat.roughness = 0.6            # 卡通打光時是明暗交界的柔和程度
			mat.roughness_texture = null
			mat.normal_enabled = false
			mat.normal_texture = null
			mat.ao_enabled = false
			mat.ao_texture = null
			if mat.albedo_texture:
				mat.albedo_texture = _shrink(mat.albedo_texture, done)
				if not mat.emission_enabled or mat.emission == Color.BLACK:     # 動漫人物的臉不要被影子壓得太暗。VRoid 會附一張全黑的發光貼圖，也算沒有
					mat.emission_enabled = true
					mat.emission = Color.BLACK
					mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
					mat.emission_texture = mat.albedo_texture
					mat.emission_energy_multiplier = 0.42
			if mat.emission_texture and mat.emission_texture != mat.albedo_texture:
				mat.emission_texture = _shrink(mat.emission_texture, done)


static func _shrink(tex: Texture2D, done: Dictionary) -> Texture2D:
	if done.has(tex):
		return done[tex]
	done[tex] = tex
	var big := maxi(tex.get_width(), tex.get_height())
	if big > MAX_TEXTURE:
		var img := tex.get_image()
		if img and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.resize(maxi(1, tex.get_width() * MAX_TEXTURE / big), maxi(1, tex.get_height() * MAX_TEXTURE / big), Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			done[tex] = ImageTexture.create_from_image(img)
			done[done[tex]] = done[tex]
	return done[tex]


static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
