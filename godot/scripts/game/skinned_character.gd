extends Node3D
## 有骨架的球員模型（Quaternius Universal Base Characters，CC0）。模型本身只有底模，球衣是載入時
## 依每個頂點的主要骨頭與高度上色，再沿法線往外推出布料厚度；頭盔、球帽、手套、背號掛在骨頭上。
##
## 動作仍由 poses.gd 給的關節目標驅動：用模型自己的骨長做兩段式 IK 求出手肘與膝蓋，
## 再把每根骨頭從靜止姿勢轉到「指向下一個關節、手肘／膝蓋朝正確方向突出」。這樣不需要知道
## 每根骨頭的本地軸向怎麼擺，換成其他同樣命名的人形骨架也能用。
##
## 對外介面跟舊的程序角色相同：本地座標 -Z 是角色面向的方向，+X 是角色的右手邊，+Y 向上。

const MODEL := preload("res://assets/characters/ubc/Superhero_Male_FullBody.gltf")
const SKIN_LIGHT := preload("res://assets/characters/ubc/T_Superhero_Male_Light.png")
const SKIN_DARK := preload("res://assets/characters/ubc/T_Superhero_Male_Dark.png")
const SKIN_NORMAL := preload("res://assets/characters/ubc/T_Superhero_Male_Normal.png")
const SKIN_ROUGH := preload("res://assets/characters/ubc/T_Superhero_Male_Roughness.png")
## 頭部改用簡單可愛的 Q 版頭（五官用著色器畫），網格產生與臉部著色器沿用程序角色的。
const Stylized := preload("res://scripts/game/character.gd")
const HEAD_SCALE := 1.32

## 手腕到掌心的距離：pose 給的手部目標是掌心（握棒、持球的位置）。
const PALM := 0.075
## 手臂伸不到目標時，最多把手臂拉長這個比例，避免手離開球棒。
const MAX_ARM_STRETCH := 1.12
## 聳肩：手伸不到時，鎖骨最多把肩膀往目標方向帶多遠（公尺）。
const MAX_SHRUG := 0.06

const FINGERS := ["index", "middle", "ring", "pinky"]

var kind := "batter"
var colors := {}
var number := "17"
var hand_pos := {"l": Vector3.ZERO, "r": Vector3.ZERO}   # 世界座標，給投手持球用

var _sk: Skeleton3D
var _kb := Basis()          # 骨架空間 → 角色本地空間
var _kbi := Basis()
var _k := Transform3D()
var _parent: PackedInt32Array
var _rest: Array[Transform3D] = []    # 本地靜止姿勢
var _rg: Array[Transform3D] = []      # 骨架空間的靜止姿勢
var _local: Array[Transform3D] = []   # 沒被驅動的骨頭（手指）用的本地姿勢
var _g: Array[Transform3D] = []
var _done: PackedByteArray
var _bone := {}
var _rf := {}               # 被驅動的骨頭在靜止姿勢下的參考座標框
var _len := {}
var _head_center := Vector3.ZERO
var _head_size := Vector3(0.18, 0.23, 0.22)
var _flap: Node3D
var _mitts := {}
var _number_label: Label3D


## kind = "batter" 或 "pitcher"。
func setup(p_kind: String, p_colors: Dictionary, p_number: String) -> void:
	kind = p_kind
	colors = p_colors
	number = p_number
	var model: Node3D = MODEL.instantiate()
	model.rotation.y = PI      # 模型面向 +Z，轉成面向 -Z
	add_child(model)
	_sk = model.find_children("*", "Skeleton3D", true, false)[0]
	var t := Transform3D()
	var n: Node = _sk
	while n != self:
		t = (n as Node3D).transform * t
		n = n.get_parent()
	_k = t
	_kb = t.basis.orthonormalized()
	_kbi = _kb.inverse()

	_read_rest()
	var body := model.find_child("SuperHero_Male", true, false) as MeshInstance3D
	# 原本寫實的眼睛、眉毛網格不用了
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi != body:
			(mi as MeshInstance3D).visible = false
	_dress(body)
	_add_head_gear()
	_add_number()
	if kind == "pitcher":
		for s: String in ["l", "r"]:
			_mitts[s] = _add_mitt(s)
	var grip := 1.0 if kind == "batter" else 0.55
	_curl_fingers(grip)


func set_number(n: String) -> void:
	number = n
	if _number_label:
		_number_label.text = n


## 把角色所有看得到的東西放到指定的渲染圖層（鏡頭用 cull_mask 決定要不要畫）。
func set_layers(layers: int) -> void:
	for v in find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = layers


## 打者的護耳在面向投手那一側。
func set_flap_side(lead_is_left: bool) -> void:
	if _flap:
		_flap.position = Vector3(-0.105 if lead_is_left else 0.105, -0.01, 0.01)


# ---------------------------------------------------------------- 骨架資料

func _read_rest() -> void:
	var n := _sk.get_bone_count()
	_parent.resize(n)
	_done.resize(n)
	_rest.resize(n)
	_rg.resize(n)
	_local.resize(n)
	_g.resize(n)
	for i in n:
		_bone[_sk.get_bone_name(i)] = i
		_parent[i] = _sk.get_bone_parent(i)
		_rest[i] = _sk.get_bone_rest(i)
		_rg[i] = _rest[i] if _parent[i] < 0 else _rg[_parent[i]] * _rest[i]
		_local[i] = _rest[i]
	# 靜止姿勢是 T-pose、面向 +Z：膝蓋往前（+Z）突出、手肘往後（-Z）突出。
	for s: String in ["l", "r"]:
		_init_hinge("upperarm_" + s, "lowerarm_" + s, "hand_" + s, Vector3(0, 0, -1))
		_init_hinge("thigh_" + s, "calf_" + s, "foot_" + s, Vector3(0, 0, 1))
		_rf["foot_" + s] = _frame(_dir("foot_" + s, "ball_" + s), Vector3.UP)
		_rf["ball_" + s] = _frame(_dir("ball_" + s, "ball_leaf_" + s), Vector3.UP)
		_rf["clavicle_" + s] = _frame(_dir("clavicle_" + s, "upperarm_" + s), Vector3.UP)
		_len["clavicle_" + s] = _dist("clavicle_" + s, "upperarm_" + s)


func _init_hinge(a: String, b: String, c: String, bend: Vector3) -> void:
	var da := _dir(a, b)
	var db := _dir(b, c)
	_rf[a] = _frame(da, bend)
	_rf[b] = _frame(db, _hinge_ref(da, bend, db))
	_len[a] = _dist(a, b)
	_len[b] = _dist(b, c)


func _dir(a: String, b: String) -> Vector3:
	return (_rg[_bone[b]].origin - _rg[_bone[a]].origin).normalized()


func _dist(a: String, b: String) -> float:
	return _rg[_bone[a]].origin.distance_to(_rg[_bone[b]].origin)


## y 軸對準 d，z 軸盡量對準 r。
static func _frame(d: Vector3, r: Vector3) -> Basis:
	var y := d.normalized()
	var z := r - y * r.dot(y)
	if z.length() < 0.0001:
		z = Vector3.FORWARD.cross(y) if absf(y.z) < 0.9 else Vector3.UP.cross(y)
	z = z.normalized()
	return Basis(y.cross(z), y, z)


## 鉸鏈關節：下一段沿用上一段的轉軸，讓前臂、小腿不會自己扭轉。
static func _hinge_ref(d_upper: Vector3, r_upper: Vector3, d_lower: Vector3) -> Vector3:
	return _frame(d_upper, r_upper).x.cross(d_lower)


func _aim(name: String, d: Vector3, r: Vector3) -> Basis:
	var i: int = _bone[name]
	return _frame(d, r) * (_rf[name] as Basis).inverse() * _rg[i].basis


## 用指定的方向擺放骨頭；位置預設接在父骨頭上，給了 origin 就用 origin（會拉長骨頭）。
func _place(name: String, basis: Basis, origin = null) -> void:
	var i: int = _bone[name]
	var o: Vector3 = origin if origin != null else _g[_parent[i]] * _rest[i].origin
	_g[i] = Transform3D(basis, o)
	_done[i] = 1


func _follow(name: String) -> void:
	var i: int = _bone[name]
	_g[i] = _g[_parent[i]] * _local[i]
	_done[i] = 1


func _pos(name: String) -> Vector3:
	return _g[_bone[name]].origin


func _to_skel(p: Vector3) -> Vector3:
	return _k.affine_inverse() * p


func _to_char(p: Vector3) -> Vector3:
	return _k * p


func _skel_basis(b: Basis) -> Basis:
	return _kbi * b * _kb


func _curl_fingers(amount: float) -> void:
	for s: String in ["l", "r"]:
		for f: String in FINGERS:
			for j in 3:
				var i: int = _bone["%s_0%d_%s" % [f, j + 1, s]]
				var ang: float = [1.25, 1.45, 0.9][j] * amount
				_local[i] = _rest[i] * Transform3D(Basis(Vector3.RIGHT, ang), Vector3.ZERO)
		for j in 3:
			var i: int = _bone["thumb_0%d_%s" % [j + 1, s]]
			_local[i] = _rest[i] * Transform3D(Basis(Vector3.RIGHT, [0.35, 0.5, 0.45][j] * amount), Vector3.ZERO)


# ---------------------------------------------------------------- 擺姿勢

## pose 的欄位（全部是本地座標）：
## pelvis: Vector3、pelvis_yaw、chest_yaw、chest_tilt、chest_roll、head_yaw、head_pitch: float
## hand_l / hand_r：掌心位置；foot_l / foot_r：腳踝在地面的投影（腳離地時 y > 0）
## 可選：heel_l / heel_r（腳跟抬起高度）、toe_l / toe_r（腳尖方向）、elbow_l / elbow_r（手肘大致朝向的點）、glove_hand
func apply_pose(pose: Dictionary) -> void:
	_done.fill(0)
	var pb := Basis(Vector3.UP, float(pose.get("pelvis_yaw", 0.0)))
	var cb := Basis(Vector3.UP, float(pose.get("chest_yaw", 0.0))) * Basis(Vector3.RIGHT, -float(pose.get("chest_tilt", 0.0))) * Basis(Vector3.FORWARD, float(pose.get("chest_roll", 0.0)))
	var hb := Basis(Vector3.UP, float(pose.get("head_yaw", 0.0))) * Basis(Vector3.RIGHT, float(pose.get("head_pitch", 0.0)))
	var pbs := _skel_basis(pb)
	var cbs := _skel_basis(cb)
	var hbs := _skel_basis(hb)
	var fwd := pb * Vector3(0, 0, -1)

	_follow("root")
	# 舊角色的 pelvis 點在兩個髖關節中點上方 6 公分
	var hip_mid_rest := (_rg[_bone["thigh_l"]].origin + _rg[_bone["thigh_r"]].origin) * 0.5
	var pelvis_i: int = _bone["pelvis"]
	var hip_mid := _to_skel(pose["pelvis"] - Vector3(0, 0.06, 0))
	_place("pelvis", pbs * _rg[pelvis_i].basis, hip_mid + pbs * (_rg[pelvis_i].origin - hip_mid_rest))

	# 脊椎：骨盆到胸口的轉動平均分給三節
	var qp := Quaternion(pbs.orthonormalized())
	var qrel := Quaternion(cbs.orthonormalized()) * qp.inverse()
	var spine := ["spine_01", "spine_02", "spine_03"]
	for k in 3:
		var w := float(k + 1) / 3.0
		_place(spine[k], Basis(Quaternion.IDENTITY.slerp(qrel, w)) * pbs * _rg[_bone[spine[k]]].basis)
	var qc := Quaternion(cbs.orthonormalized())
	var qh := Quaternion(hbs.orthonormalized())
	_place("neck_01", Basis(qc.slerp(qh, 0.5)) * _rg[_bone["neck_01"]].basis)
	_place("Head", hbs * _rg[_bone["Head"]].basis)

	# 腿
	for s: String in ["l", "r"]:
		var sgn := -1.0 if s == "l" else 1.0
		_follow("thigh_" + s)
		var hip := _to_char(_pos("thigh_" + s))
		var foot: Vector3 = pose["foot_" + s]
		var heel: float = pose.get("heel_" + s, 0.0)
		var ankle_h: float = _rg[_bone["foot_" + s]].origin.y
		var ankle := foot + Vector3(0, ankle_h + heel, 0)
		var pole := hip + fwd * 0.6 + pb * Vector3(sgn * 0.12, 0, 0)
		var l1: float = _len["thigh_" + s]
		var l2: float = _len["calf_" + s]
		var knee := _ik(hip, ankle, l1, l2, pole)
		ankle = _reach(hip, ankle, l1 + l2)
		var toe: Vector3 = pose.get("toe_" + s, fwd)
		toe.y = 0.0
		toe = toe.normalized()
		var ball_fwd: float = _rg[_bone["ball_" + s]].origin.z - _rg[_bone["foot_" + s]].origin.z
		var ball := foot + toe * ball_fwd + Vector3(0, _rg[_bone["ball_" + s]].origin.y, 0)
		_limb("thigh_" + s, "calf_" + s, _to_skel(hip), _to_skel(knee), _to_skel(ankle), _to_skel(pole))
		_place("foot_" + s, _aim("foot_" + s, _to_skel(ball) - _pos("foot_" + s), Vector3.UP))
		_place("ball_" + s, _aim("ball_" + s, _kbi * toe, Vector3.UP))

	# 手臂
	for s: String in ["l", "r"]:
		var sgn := -1.0 if s == "l" else 1.0
		var clav := "clavicle_" + s
		_follow(clav)
		var shoulder := _to_char(_g[_bone[clav]] * _rest[_bone["upperarm_" + s]].origin)
		var target: Vector3 = pose["hand_" + s]
		var l1: float = _len["upperarm_" + s]
		var l2: float = _len["lowerarm_" + s]
		var wrist := target - (target - shoulder).normalized() * PALM
		# 伸不到：先聳肩把肩膀往目標帶，再不夠就把手臂稍微拉長
		var excess := shoulder.distance_to(wrist) - (l1 + l2 - 0.005)
		if excess > 0.0:
			var c := _pos(clav)
			var moved := _to_skel(shoulder + (wrist - shoulder).normalized() * minf(excess, MAX_SHRUG))
			_place(clav, _aim(clav, moved - c, Vector3.UP))
			shoulder = _to_char(_g[_bone[clav]] * _rest[_bone["upperarm_" + s]].origin)
		var stretch := clampf(shoulder.distance_to(wrist) / (l1 + l2 - 0.005), 1.0, MAX_ARM_STRETCH)
		l1 *= stretch
		l2 *= stretch
		var pole: Vector3 = pose.get("elbow_" + s, shoulder + cb * Vector3(sgn * 0.3, -0.5, 0.25))
		var elbow := _ik(shoulder, wrist, l1, l2, pole)
		wrist = _reach(shoulder, wrist, l1 + l2)
		_limb("upperarm_" + s, "lowerarm_" + s, _to_skel(shoulder), _to_skel(elbow), _to_skel(wrist), _to_skel(pole), true)
		var hand_i: int = _bone["hand_" + s]
		_place("hand_" + s, _g[_bone["lowerarm_" + s]].basis * _rest[hand_i].basis, _to_skel(wrist))
		var h := _g[_bone["hand_" + s]]
		hand_pos[s] = to_global(_to_char(h.origin + h.basis.y.normalized() * PALM))

	for i in _g.size():
		if not _done[i]:
			var p := _parent[i]
			_g[i] = _local[i] if p < 0 else _g[p] * _local[i]
	for i in _g.size():
		var p := _parent[i]
		var l := _g[i] if p < 0 else _g[p].affine_inverse() * _g[i]
		_sk.set_bone_pose_position(i, l.origin)
		_sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())

	if not _mitts.is_empty():
		var glove: String = pose.get("glove_hand", "")
		for s: String in _mitts:
			_mitts[s].visible = s == glove


## 兩段肢體：a 從 root 指向 mid，b 從 mid 指向 tip；突出方向取 mid 偏離 root–tip 連線的方向。
## stretch 為 true 時直接把 b 放在 mid，手臂被拉長時才接得上；末端骨頭由呼叫端放在 tip。
func _limb(a: String, b: String, root: Vector3, mid: Vector3, tip: Vector3, pole: Vector3, stretch := false) -> void:
	var d1 := mid - root
	var bulge := mid - (root + tip) * 0.5
	var r := bulge if bulge.length() > 0.01 else pole - root
	_place(a, _aim(a, d1, r))
	var d2 := tip - mid
	var ref := _hinge_ref(d1, r, d2)
	_place(b, _aim(b, d2, ref), mid if stretch else null)


## 兩段式 IK：回傳中間關節（手肘或膝蓋）的位置。
static func _ik(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := target - root
	var dist := clampf(d.length(), 0.02, l1 + l2 - 0.002)
	var dir := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var pv := pole - root
	var perp := (pv - dir * pv.dot(dir))
	if perp.length() < 0.0001:
		perp = dir.cross(Vector3.RIGHT)
	return root + dir * a + perp.normalized() * h


static func _reach(root: Vector3, target: Vector3, max_len: float) -> Vector3:
	var d := target - root
	if d.length() > max_len - 0.002:
		return root + d.normalized() * (max_len - 0.002)
	return target


# ---------------------------------------------------------------- 外觀

## 依頂點的主要骨頭與靜止姿勢的位置分區。高度門檻是照這個模型量的（公尺，T-pose）。
func _region(bone: String, v: Vector3) -> String:
	var y := v.y
	if bone == "Head":
		return "skin"
	if bone.begins_with("neck"):
		return "jersey" if y < 1.535 else "skin"
	if bone.begins_with("clavicle") or bone == "spine_02" or bone == "spine_03":
		return "jersey"
	if bone == "spine_01" or bone == "pelvis" or bone.begins_with("thigh"):
		if y >= 1.04:
			return "jersey"
		return "belt" if y >= 0.985 else "pants"
	if bone.begins_with("upperarm"):
		var ax := absf(v.x)
		if ax < 0.34:
			return "jersey"
		return "trim" if ax < 0.36 else "arm"
	if bone.begins_with("lowerarm"):
		return "arm"
	if bone.begins_with("calf"):
		if y > 0.40:
			return "pants"
		return "socks" if y > 0.13 else "shoe"
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return "sole" if y < 0.012 else "shoe"
	return "hand"


func _dress(mi: MeshInstance3D) -> void:
	var dark := Color(0.07, 0.07, 0.09)
	var arm_cloth := kind == "batter"   # 打者穿長袖內搭
	var looks := {   # [顏色, 往外推的厚度（公尺）]；顏色是 null 的是皮膚
		"skin": [null, 0.0],
		"jersey": [colors["jersey"], 0.012],
		"trim": [colors["trim"], 0.013],
		"belt": [dark, 0.016],
		"pants": [colors["pants"], 0.013],
		"socks": [colors["socks"], 0.004],
		"shoe": [colors["shoe"], 0.009],
		"sole": [Color(0.9, 0.9, 0.9), 0.009],
		"arm": [colors["trim"] if arm_cloth else null, 0.003 if arm_cloth else 0.0],
		"hand": [colors.get("gloves"), 0.003 if colors.has("gloves") else 0.0],
	}
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var head_box := AABB()
	var head_init := false
	var head_verts := PackedInt32Array()
	for k in verts.size():
		var best := 0
		for j in per:
			if weights[k * per + j] > weights[k * per + best]:
				best = j
		var bind := bones[k * per + best]
		var bone_name := mi.skin.get_bind_name(bind)
		if bone_name == "":
			bone_name = _sk.get_bone_name(mi.skin.get_bind_bone(bind))
		if bone_name == "Head":
			head_box = AABB(verts[k], Vector3.ZERO) if not head_init else head_box.expand(verts[k])
			head_init = true
			head_verts.append(k)
		var look: Array = looks[_region(bone_name, verts[k])]
		if look[0] == null:
			cols[k] = Color(0, 0, 0, 0)
		else:
			var c: Color = (look[0] as Color).srgb_to_linear()
			cols[k] = Color(c.r, c.g, c.b, 1.0)
			verts[k] += normals[k] * float(look[1])
	_head_center = head_box.get_center()
	_head_size = head_box.size
	# 寫實的頭縮成一點藏起來，換成掛在 Head 骨頭上的 Q 版頭
	for k in head_verts:
		verts[k] = _head_center
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/player_body.gdshader")
	mat.set_shader_parameter("skin_albedo", SKIN_LIGHT if kind == "batter" else SKIN_DARK)
	mat.set_shader_parameter("skin_normal", SKIN_NORMAL)
	mat.set_shader_parameter("skin_roughness", SKIN_ROUGH)
	mi.material_override = mat


## 掛在骨頭上的節點。回傳的節點座標軸跟角色本地一致（-Z 朝前），原點在 at（骨架靜止姿勢的座標）。
func _attach(bone: String, at: Vector3) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	_sk.add_child(ba)
	var holder := Node3D.new()
	holder.transform = _rg[_bone[bone]].affine_inverse() * Transform3D(_kbi, at)
	ba.add_child(holder)
	return holder


func _add_head_gear() -> void:
	var gear := _attach("Head", _head_center + Vector3(0, 0.02, -0.005))
	var inner := Node3D.new()
	inner.scale = Vector3.ONE * HEAD_SCALE
	gear.add_child(inner)
	var skin := Color(0.71, 0.5, 0.36)   # 對齊身體貼圖的膚色
	var body_mat := StandardMaterial3D.new()
	body_mat.vertex_color_use_as_albedo = true
	body_mat.roughness = 0.7
	var head := MeshInstance3D.new()
	head.mesh = Stylized._ellipsoid(Vector3(0.095, 0.11, 0.1), skin)
	head.material_override = Stylized._face_material(skin, colors.get("eyes", Color(0.1, 0.08, 0.08)), colors.get("brows", Color(0.16, 0.11, 0.08)))
	inner.add_child(head)
	var nose := MeshInstance3D.new()
	nose.mesh = Stylized._ellipsoid(Vector3(0.011, 0.013, 0.01), skin.darkened(0.05))
	nose.material_override = body_mat
	nose.position = Vector3(0, -0.018, -0.097)
	inner.add_child(nose)
	for sx in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = Stylized._ellipsoid(Vector3(0.016, 0.03, 0.022), skin.darkened(0.04))
		ear.material_override = body_mat
		ear.position = Vector3(sx * 0.093, -0.005, 0.0)
		inner.add_child(ear)
	var hat_color: Color = colors["hat"]
	var hat_mat := StandardMaterial3D.new()
	hat_mat.albedo_color = hat_color
	if kind == "batter":
		hat_mat.roughness = 0.18
		hat_mat.clearcoat_enabled = true
		hat_mat.clearcoat = 0.8
		inner.add_child(_shape(_hemisphere(0.128), hat_mat, Vector3(0, 0.042, 0.012), Vector3(1.0, 0.9, 1.08)))
		inner.add_child(_shape(_disc(), hat_mat, Vector3(0, 0.05, -0.112), Vector3(0.1, 0.012, 0.07), 0.22))
		_flap = _shape(_disc(), hat_mat, Vector3.ZERO, Vector3(0.022, 0.05, 0.045))
		inner.add_child(_flap)
		set_flap_side(true)
	else:
		hat_mat.roughness = 0.8
		var hair := MeshInstance3D.new()
		hair.mesh = Stylized._ellipsoid(Vector3(0.078, 0.055, 0.06), colors.get("hair", Color(0.12, 0.09, 0.07)))
		hair.material_override = body_mat
		hair.position = Vector3(0, 0.005, 0.05)
		inner.add_child(hair)
		inner.add_child(_shape(_hemisphere(0.118), hat_mat, Vector3(0, 0.035, 0.005), Vector3(1.0, 0.75, 1.08)))
		inner.add_child(_shape(_disc(), hat_mat, Vector3(0, 0.04, -0.12), Vector3(0.09, 0.008, 0.085), 0.18))
	# 頭上的東西不投射陰影，避免帽簷把整張臉遮暗
	for c in inner.get_children():
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_number() -> void:
	var holder := _attach("spine_03", Vector3(0, 1.30, -0.185))
	var jersey: Color = colors["jersey"]
	var num := Label3D.new()
	num.text = number
	num.font_size = 72
	num.pixel_size = 0.0032
	num.outline_size = 10
	num.modulate = colors["trim"]
	num.outline_modulate = Color(1, 1, 1) if jersey.get_luminance() < 0.5 else Color(0.05, 0.08, 0.2)
	num.double_sided = false
	holder.add_child(num)
	_number_label = num


func _add_mitt(side: String) -> Node3D:
	var hand_i: int = _bone["hand_" + side]
	var ba := BoneAttachment3D.new()
	ba.bone_name = "hand_" + side
	_sk.add_child(ba)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.45, 0.26, 0.12)
	leather.roughness = 0.6
	var mitt := Node3D.new()
	ba.add_child(mitt)
	# 手骨的本地 y 軸沿著手指方向、x 軸垂直手掌、+z 是拇指那側
	var palm := _rg[hand_i].basis.inverse() * Vector3.DOWN
	mitt.add_child(_shape(_disc(), leather, Vector3(0, 0.085, 0) + palm * 0.025, Vector3(0.05, 0.13, 0.095)))
	mitt.add_child(_shape(_disc(), leather, Vector3(0, 0.05, 0.05) + palm * 0.03, Vector3(0.04, 0.07, 0.04)))
	mitt.visible = false
	return mitt


static func _shape(mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3, tilt := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = tilt
	mi.scale = scl
	return mi


static func _disc() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


static func _hemisphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius
	s.is_hemisphere = true
	s.radial_segments = 24
	s.rings = 8
	return s
