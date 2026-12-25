extends RefCounted
## 測試用：把內建的 CC0 人形（assets/characters/ubc）包成 VRM 0.x、VRM 1.0 或一般 GLB，骨頭可以改名、可以整個轉向和縮放。

const SOURCE := "res://assets/characters/ubc/Superhero_Male_FullBody.gltf"
const VRM := {"hips": "pelvis", "spine": "spine_01", "chest": "spine_02", "upperChest": "spine_03", "neck": "neck_01", "head": "Head",
	"leftUpperArm": "upperarm_l", "leftLowerArm": "lowerarm_l", "leftHand": "hand_l", "rightUpperArm": "upperarm_r", "rightLowerArm": "lowerarm_r", "rightHand": "hand_r",
	"leftUpperLeg": "thigh_l", "leftLowerLeg": "calf_l", "leftFoot": "foot_l", "rightUpperLeg": "thigh_r", "rightLowerLeg": "calf_r", "rightFoot": "foot_r",
	"leftMiddleProximal": "middle_01_l", "rightMiddleProximal": "middle_01_r", "leftShoulder": "clavicle_l", "rightShoulder": "clavicle_r"}


## kind："vrm0"、"vrm1" 或 "glb"。rename：把骨頭改成認不得的名字，只能靠骨架表。turn／size：整個模型的轉向和大小。skip：骨架表裡不寫的骨頭。
static func make(kind: String, rename := true, turn := 0.0, size := 1.0, skip: Array = []) -> PackedByteArray:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	var bin := FileAccess.get_file_as_bytes(SOURCE.get_base_dir() + "/" + str(json["buffers"][0]["uri"]).uri_decode())
	json["buffers"] = [{"byteLength": bin.size()}]
	json.erase("images")
	json.erase("textures")
	json["materials"] = json["materials"].map(func(_m: Variant) -> Dictionary: return {"pbrMetallicRoughness": {"baseColorFactor": [0.9, 0.5, 0.3, 1.0]}})
	var index := {}
	for i in json["nodes"].size():
		index[json["nodes"][i].get("name", "")] = i
	var bones := {}
	for b: String in VRM:
		if not b in skip:
			bones[b] = index[VRM[b]]
	if kind == "vrm1":
		var table := {}
		for b: String in bones:
			table[b] = {"node": bones[b]}
		json["extensions"] = {"VRMC_vrm": {"specVersion": "1.0", "humanoid": {"humanBones": table}}}
	elif kind == "vrm0":
		json["extensions"] = {"VRM": {"humanoid": {"humanBones": bones.keys().map(func(b: String) -> Dictionary: return {"bone": b, "node": bones[b]})}}}
	if rename:
		for i in json["nodes"].size():
			json["nodes"][i]["name"] = "J%d" % i
	json["nodes"].append({"name": "Wrap", "children": json["scenes"][0]["nodes"], "rotation": [0.0, sin(turn * 0.5), 0.0, cos(turn * 0.5)], "scale": [size, size, size]})
	json["scenes"][0]["nodes"] = [json["nodes"].size() - 1]
	return pack(json, bin)


static func pack(json: Dictionary, bin: PackedByteArray) -> PackedByteArray:
	var text := JSON.stringify(_ints(json)).to_utf8_buffer()
	while text.size() % 4:
		text.append(32)
	while bin.size() % 4:
		bin.append(0)
	var out := PackedByteArray()
	out.resize(20)
	for pair: Array in [[0, 0x46546C67], [4, 2], [8, 28 + text.size() + bin.size()], [12, text.size()], [16, 0x4E4F534A]]:
		out.encode_u32(pair[0], pair[1])
	out.append_array(text)
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, bin.size())
	head.encode_u32(4, 0x004E4942)
	out.append_array(head)
	out.append_array(bin)
	return out


## JSON 讀進來的整數變成小數，寫回去要還原。
static func _ints(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _ints(v[k])
		return out
	if v is Array:
		return v.map(_ints)
	if v is float and v == floorf(v) and absf(v) < 1e9:
		return int(v)
	return v
