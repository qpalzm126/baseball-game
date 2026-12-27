extends Node3D
## 有骨架的球員模型（底模是 Quaternius Universal Base Characters，CC0，用 tools/bake_player.gd 烤過）。
## 身體是全部球員共用的一個網格，球衣、背號、膚色、體型都由著色器的參數決定；
## 頭（臉、頭髮、球帽或頭盔）與手套是 player_parts.gd 產生的網格，掛在骨頭上。
##
## 動作仍由 poses.gd 給的關節目標驅動：用模型自己的骨長做兩段式 IK 求出手肘與膝蓋，
## 再把每根骨頭從靜止姿勢轉到「指向下一個關節、手肘／膝蓋朝正確方向突出」。這樣不需要知道
## 每根骨頭的本地軸向怎麼擺，換成其他同樣命名的人形骨架也能用。
##
## 本地座標：-Z 是角色面向的方向，+X 是角色的右手邊，+Y 向上。

const MODEL := preload("res://assets/characters/player.scn")
const MODEL_FINE := preload("res://assets/characters/player_fine.scn")     # 手指比較圓，給近看的人用
const BODY_SHADER := preload("res://shaders/player_body.gdshader")
const ANIME_BODY_SHADER := preload("res://shaders/player_body_anime.gdshader")
const HEAD_SHADER := preload("res://shaders/player_head.gdshader")
const ATLAS := preload("res://assets/characters/uniform_atlas.png")
const FOLDS := preload("res://assets/characters/cloth_folds.png")
const Parts := preload("res://scripts/game/player_parts.gd")
const Motion := preload("res://scripts/game/secondary_motion.gd")
const Eyewear := preload("res://scripts/game/eyewear.gd")
const Look := preload("res://scripts/game/player_look.gd")
const Poses := preload("res://scripts/game/poses.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const HEAD_SCALE := 1.32
## 匯入人物的臉和頭髮（tools/bake_anime.gd 烤的）。
const ANIME := "res://assets/characters/anime/"
const ANIME_SHADER := preload("res://shaders/anime_head.gdshader")
const ANIME_FACES := ["face_a", "face_c"]
const ANIME_HAIRS := {Parts.Hair.BOB: "bob", Parts.Hair.SPIKY: "spiky", Parts.Hair.STRAIGHT: "straight", Parts.Hair.TWIN: "twin", Parts.Hair.PONY: "pony", Parts.Hair.CROP: "crop"}
## 臉部網格的表情順序是 Fun、Angry、Joy、Sorrow、Close；每種心情各用多少。
const MOOD_FACES := {Mood.SMILE: [0.6, 0.0, 0.0, 0.0], Mood.FOCUS: [0.0, 0.45, 0.0, 0.0], Mood.HAPPY: [0.0, 0.0, 1.0, 0.0], Mood.SAD: [0.0, 0.0, 0.0, 1.0]}
const HAIR_LENGTH := 0.30
const ANIME_DROP := -0.014           # 動漫的下巴比較短，頭放低一點才接得上脖子
const BLINK_EVERY := 4.3
## Head 骨頭到頭中心（骨架靜止姿勢，公尺）。
const HEAD_CENTER := Vector3(0.0, 1.727, -0.0085)

enum Mood { SMILE, FOCUS, HAPPY, SAD }

## 手腕到掌心的距離：pose 給的手部目標是掌心（握棒、持球的位置）。
const PALM := 0.075
const BALL := 0.0366           # 握在手裡的球的半徑
## 握棒時，握把離手腕多遠（沿著手指）、離手骨多深（往手心），都是手掌長度的幾倍；手指最多順著握把斜多少。
const GRIP_LENGTH := 0.80
const GRIP_DEPTH := 0.26
const GRIP_SLANT := 0.35
## 手臂伸不到目標時，最多把手臂拉長這個比例，避免手離開球棒。
const MAX_ARM_STRETCH := 1.12
## 匯入的模型手臂長短不一，可以拉長多一點。
const MAX_AVATAR_STRETCH := 1.4
## 聳肩：手伸不到時，鎖骨最多把肩膀往目標方向帶多遠（公尺）。
const MAX_SHRUG := 0.06

## 換動作（pose 的 tag 改變）時，用這麼久從前一個姿勢滑過去；pose 可以用 mix 指定別的秒數。
const MIX_TIME := 0.17
## 看著 watch 的時候，頭最多轉離胸口多少（弧度）。
const NECK_YAW := 1.25

## 肩寬和髖寬：性別 → [肩關節離身體中線多遠, 髖關節離中線多遠]，都是底模的幾倍。衣服的胖瘦在 player_body.gdshaderinc。
const FRAMES := {"M": [1.03, 1.0], "F": [0.88, 1.05]}
## 捏角色的肩膀、臀部滑桿拉到底，寬度再變多少（比例）；手臂、腿拉到底，表面往外推幾公尺。
const FRAME_RANGE := [0.07, 0.06]
const LIMB_RANGE := 0.007
## 頭放大縮小時不動的那一點（頭的座標）：脖子接頭的地方，縮小才不會跟脖子分開。
const HEAD_PIVOT := Vector3(0.0, -0.085, 0.0)

const FINGERS := ["index", "middle", "ring", "pinky"]

var kind := "batter"
var colors := {}
var number := ""
var card := {}               # 指定這是哪張球員卡；空的就照背號查 Look.cast
var hand_pos := {"l": Vector3.ZERO, "r": Vector3.ZERO}   # 世界座標，給投手持球用

## 頭和眼睛跟著這個世界座標的點，null 就照 pose 給的方向。
var watch: Variant = null

var _tag := ""
var _shown := {}
var _from := {}
var _mix := 1.0
var _sk: Skeleton3D
var _kb := Basis()          # 骨架空間 → 角色本地空間
var _kbi := Basis()
var _k := Transform3D()
var _parent: PackedInt32Array
var _outer: PackedInt32Array        # Skeleton3D 裡真正的父骨頭（匯入的模型會補幾根虛擬骨頭，那時跟 _parent 不同）
var _order: PackedInt32Array        # 父骨頭一定排在前面的順序
var _norm := Transform3D()          # 骨架空間 → 標準空間（公尺、面向 +Z、腳底 y = 0）；內建模型本來就是
var _grip := {"l": Vector3.UP, "r": Vector3.UP}   # 手骨的本地座標裡，手指的方向
var _rest: Array[Transform3D] = []    # 本地靜止姿勢
var _rg: Array[Transform3D] = []      # 骨架空間的靜止姿勢
var _local: Array[Transform3D] = []   # 沒被驅動的骨頭（手指）用的本地姿勢
var _g: Array[Transform3D] = []
var _done: PackedByteArray
var _bone := {}
var _rf := {}               # 被驅動的骨頭在靜止姿勢下的參考座標框
var _len := {}
var _head: MeshInstance3D
var _head_mat: ShaderMaterial
var _face: MeshInstance3D            # 動漫臉，匯入的人物才有
var _hair: MeshInstance3D
var _glasses: MeshInstance3D
var _head_holder: Node3D
var _head_rest := Transform3D()      # 頭沒有放大縮小時的位置
var _hair_tip := Vector3.INF         # 髮尾現在的位置和速度（世界座標）
var _hair_speed := Vector3.ZERO
var _hair_root := Vector3.ZERO
var _hair_usec := 0
var _anime_mat: ShaderMaterial
var _blink := 0.0
var blinks := true           # 拍照時關掉，才不會剛好閉眼
var _body_mat: ShaderMaterial
var _look := {}
var _mood := Mood.SMILE
var _flap := -1
var _mitts := {}
var fine := false          # 會近看的人：手用比較細的模型（setup 之前設定）
var _turn := {}            # 手套現在轉向球的程度
var _turn_now := true      # 下一次直接轉到定位
var _hold := {}            # 兩隻手現在的手勢："fist"、"rest"、"ball"、"glove"
var _ball_at := {}         # 手骨的本地座標裡，球握在哪裡
var ball_pos := {"l": Vector3.ZERO, "r": Vector3.ZERO}      # 球在手裡（或手套的球窩裡）的位置，世界座標
var _motion: Motion          # 匯入模型的頭髮和裙子，內建的模型是 null
var sway_dt := -1.0         # 測試用：每次 apply_pose 算過了幾秒，負的是看時鐘
var _model: Node3D
var _rigs := {}             # 換過的模型留著：路徑（"" 是內建的）→ RIG 各變數的值
var _rig := ""
var _shrug := MAX_SHRUG
var _cast := {}             # 現在扮演的球員卡，空的是對手球員
var _layers := 0

## 換模型時要一起換的變數。
const RIG := ["_model", "_sk", "_kb", "_kbi", "_k", "_parent", "_outer", "_order", "_norm", "_grip", "_rest", "_rg", "_local", "_g", "_done", "_bone", "_rf", "_len", "_mitts", "_motion", "_hold", "_ball_at"]


## kind = "batter"（頭盔、打擊手套）、"pitcher"（球帽、手套，野手也用這個）或 "catcher"（護具），"umpire" 是裁判（沒有手套和背號）。
func setup(p_kind: String, p_colors: Dictionary, p_number: String) -> void:
	kind = p_kind
	colors = p_colors
	var model: Node3D = (MODEL_FINE if fine else MODEL).instantiate()
	model.rotation.y = PI      # 模型面向 +Z，轉成面向 -Z
	add_child(model)
	_model = model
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
	_dress(model.find_child("Body", true, false) as MeshInstance3D)
	_add_head()
	if kind == "pitcher" or kind == "catcher":
		for s: String in ["l", "r"]:
			_mitts[s] = _add_mitt(s)
	_shape_hands({})
	set_number(p_number)
	set_mood(Mood.FOCUS)


## 換背號就是換人：長相與體型跟著變。
func set_number(n: String) -> void:
	var cast: Dictionary = card if not card.is_empty() else Look.cast.get([colors.get("word", 0), int(n)], {})
	if number == n and not _look.is_empty() and cast == _cast:
		return
	number = n
	_cast = cast
	cut_pose()
	_look = Look.of(str(colors.get("word", 0)), int(n)) if cast.is_empty() else Look.of_card(cast)
	scale = Vector3.ONE * float(_look["height"])
	_shrug = MAX_SHRUG
	var d := int(n)
	_body_mat.set_shader_parameter("digits", Vector2(d / 10 if d >= 10 else -1, d % 10))
	if kind == "umpire":
		_look["sleeves"] = Vector2.ZERO
		_look["long_pants"] = true
	_body_mat.shader = ANIME_BODY_SHADER if _look.get("anime", false) else BODY_SHADER
	_body_mat.set_shader_parameter("skin", _look["skin"])
	_body_mat.set_shader_parameter("bulk", _look["bulk"])
	_body_mat.set_shader_parameter("gender", {"M": 1.0, "F": -1.0}.get(_look.get("gender", ""), 0.0))
	_body_mat.set_shader_parameter("arm_bulk", float(_look.get("arms", 0.0)) * LIMB_RANGE)
	_body_mat.set_shader_parameter("leg_bulk", float(_look.get("legs", 0.0)) * LIMB_RANGE)
	_body_mat.set_shader_parameter("sleeves", _look["sleeves"])
	_body_mat.set_shader_parameter("long_pants", 1.0 if _look["long_pants"] and kind != "catcher" else 0.0)
	_head_mat.set_shader_parameter("skin", _look["skin"])
	_head_mat.set_shader_parameter("hair", _look["hair_color"])
	_head_mat.set_shader_parameter("beard", float(_look["beard"]))
	_head_mat.set_shader_parameter("eye_black", 1.0 if _look["eye_black"] else 0.0)
	_head_mat.set_shader_parameter("brow_weight", _look["brows"])
	_head_mat.set_shader_parameter("blink_phase", _look["blink"])
	refresh_dirt()
	_refresh_head()
	for s: String in _mitts:
		var mi := _mitts[s].get_child(0) as MeshInstance3D
		mi.mesh = Parts.glove(kind == "catcher")
		mi.material_override = Parts.leather(_look["leather"])
	_wear(str(cast.get("model", "")))
	if _rig == "":
		var frame: Array = FRAMES.get(_look.get("gender", ""), [1.0, 1.0])
		_set_frame([frame[0] * (1.0 + float(_look.get("shoulders", 0.0)) * FRAME_RANGE[0]), frame[1] * (1.0 + float(_look.get("hips", 0.0)) * FRAME_RANGE[1])])
	var big := float(_look.get("head", 1.0))
	_head_holder.transform = _head_rest.scaled_local(Vector3.ONE * big).translated_local(HEAD_PIVOT * (1.0 / big - 1.0))


## 內建模型的肩寬和髖寬：把上臂和大腿的根部往內或往外移，手腳的長度不變。
func _set_frame(widths: Array) -> void:
	for pair: Array in [["upperarm_", widths[0]], ["thigh_", widths[1]]]:
		for s: String in ["l", "r"]:
			var i: int = _bone[pair[0] + s]
			var at := _rg[i].origin
			if pair[0] == "upperarm_":
				_shrug = MAX_SHRUG + maxf(0.0, absf(at.x) * (1.0 - pair[1]))       # 肩膀窄的人多聳一點，手才伸得到一樣遠
			at.x *= pair[1]
			_rest[i].origin = _rg[_parent[i]].affine_inverse() * at
			_local[i].origin = _rest[i].origin


## 換上匯入的 3D 模型，path 是空字串就換回內建的。讀不出來也用內建的。
func _wear(path: String) -> void:
	if path != "" and Avatar.load_file(path).has("error"):
		path = ""
	if path != "":
		scale = Vector3.ONE        # 模型已經照腿長縮放過了
	if path == _rig:
		return
	_stash()
	_model.visible = false
	_rig = path
	if _rigs.has(path):
		for v: String in RIG:
			set(v, _rigs[path][v])
		_model.visible = true
	else:
		_build_avatar(Avatar.load_file(path))
	for s: String in _mitts:
		var mi := _mitts[s].get_child(0) as MeshInstance3D
		mi.mesh = Parts.glove(kind == "catcher")
		mi.material_override = Parts.leather(_look["leather"])


func _stash() -> void:
	var keep := {}
	for v: String in RIG:
		keep[v] = get(v)
	_rigs[_rig] = keep


func _build_avatar(a: Dictionary) -> void:
	# 陣列和字典要換成新的，不能清空：舊的還存在 _rigs 裡
	_rest = []
	_rg = []
	_local = []
	_g = []
	_parent = PackedInt32Array()
	_outer = PackedInt32Array()
	_order = PackedInt32Array()
	_done = PackedByteArray()
	_bone = {}
	_rf = {}
	_len = {}
	_mitts = {}
	_hold = {}
	_ball_at = {}
	_grip = {}
	_model = Node3D.new()
	add_child(_model)
	var inner: Node = (a["scene"] as PackedScene).instantiate()
	_model.add_child(inner)
	_k = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	_kb = _k.basis
	_kbi = _kb.inverse()
	_norm = a["norm"]
	_model.transform = _k * (a["place"] as Transform3D)
	_sk = inner as Skeleton3D
	for s: Skeleton3D in inner.find_children("*", "Skeleton3D", true, false):
		if s.find_bone(a["bones"]["pelvis"]) >= 0 and s.find_bone(a["bones"]["Head"]) >= 0:
			_sk = s
	_read_avatar(a["bones"])
	_motion = Motion.new()
	_motion.setup(a["motion"], _sk, _rest, _parent, _bone.values(), _norm.basis.get_scale().x)
	if _motion.is_empty():
		_motion = null
	if kind == "pitcher" or kind == "catcher":
		for s: String in ["l", "r"]:
			_mitts[s] = _add_mitt(s)
	_shape_hands({})
	if _layers != 0:
		set_layers(_layers)


## 匯入模型的骨架資料。少了的骨頭用鄰近的代替，或補一根虛擬的。
func _read_avatar(names: Dictionary) -> void:
	for i in _sk.get_bone_count():
		_parent.append(_sk.get_bone_parent(i))
		_rest.append(_sk.get_bone_rest(i))
	_outer = _parent.duplicate()
	_sort_bones()
	_rg.resize(_parent.size())
	for i in _order:
		_rg[i] = (_norm if _parent[i] < 0 else _rg[_parent[i]]) * _rest[i]
	for alias: String in names:
		_bone[alias] = _sk.find_bone(names[alias])
	for pair: Array in [["spine_02", "spine_01"], ["spine_03", "spine_02"], ["neck_01", "Head"]]:
		if not _bone.has(pair[0]):
			_bone[pair[0]] = _bone[pair[1]]
	for s: String in ["l", "r"]:
		var arm: int = _bone["upperarm_" + s]
		if not _bone.has("clavicle_" + s):
			var chest := _parent[arm]
			var mid := (_rg[_bone["upperarm_l"]].origin + _rg[_bone["upperarm_r"]].origin) * 0.5
			_add_virtual("clavicle_" + s, chest, Transform3D(_rg[chest].basis, mid.lerp(_rg[arm].origin, 0.25)))
			_parent[arm] = _bone["clavicle_" + s]
			_rest[arm] = _rg[_parent[arm]].affine_inverse() * _rg[arm]
		if not _bone.has("ball_" + s):
			var foot := _rg[_bone["foot_" + s]]
			_add_virtual("ball_" + s, _bone["foot_" + s], Transform3D(foot.basis, Vector3(foot.origin.x, 0.015, foot.origin.z + 0.13)))
	_sort_bones()
	_local = _rest.duplicate()
	_g.resize(_parent.size())
	_done.resize(_parent.size())
	_init_limbs(false)
	for s: String in ["l", "r"]:
		var hand: int = _bone["hand_" + s]
		var tip: String = "middle_01_" + s if _bone.has("middle_01_" + s) else ""
		var d := _dir("hand_" + s, tip) if tip != "" else _dir("lowerarm_" + s, "hand_" + s)
		_grip[s] = (_rg[hand].basis.inverse() * d).normalized()


## 重算 _order：父骨頭排在子骨頭前面。
func _sort_bones() -> void:
	_order = PackedInt32Array()
	var added := {}
	while _order.size() < _parent.size():
		for i in _parent.size():
			if not added.has(i) and (_parent[i] < 0 or added.has(_parent[i])):
				added[i] = true
				_order.append(i)


func _add_virtual(alias: String, parent: int, at: Transform3D) -> void:
	_bone[alias] = _parent.size()
	_parent.append(parent)
	_outer.append(-2)
	_rg.append(at)
	_rest.append(_rg[parent].affine_inverse() * at)


## 匯入模型的手指：每根骨頭的軸向都不一樣，用「往掌心彎」的方向算出轉軸。
func _curl_avatar(s: String, amount: float) -> void:
	for f: String in FINGERS:
		for j in 3:
			var name := "%s_0%d_%s" % [f, j + 1, s]
			if not _bone.has(name):
				continue
			var i: int = _bone[name]
			var axis := (_rg[_bone["hand_" + s]].basis * (_grip[s] as Vector3)).normalized().cross(Vector3.DOWN)
			if axis.length() < 0.1:
				continue
			var ang: float = [1.25, 1.45, 0.9][j] * amount
			_local[i] = _rest[i] * Transform3D(Basis((_rg[i].basis.inverse() * axis).normalized(), ang), Vector3.ZERO)
	# 拇指：從握把前面繞過去，扣在手指上。VRM 0.x 和 1.0 的拇指骨頭名字不同，有幾節就轉幾節
	var thumb: Array[int] = []
	for j in 4:
		if _bone.has("thumb_0%d_%s" % [j + 1, s]):
			thumb.append(_bone["thumb_0%d_%s" % [j + 1, s]])
	var f := (_rg[_bone["hand_" + s]].basis * (_grip[s] as Vector3)).normalized()
	var bend := Quaternion.IDENTITY
	var d := Vector3.ZERO
	for j in thumb.size():
		var i := thumb[j]
		if j + 1 < thumb.size():
			d = (_rg[thumb[j + 1]].origin - _rg[i].origin).normalized()
		if d == Vector3.ZERO:
			break
		var aim: Vector3 = [Vector3(0.6, 0.75, 0.3), Vector3(0.95, 0.3, 0.0), Vector3(0.9, -0.3, -0.2)][mini(j, 2)]
		var to := (f * aim.x + Vector3.DOWN * aim.y + Vector3.BACK * aim.z).normalized()
		var next := Quaternion.IDENTITY.slerp(Quaternion(d, to), amount)
		_local[i] = Transform3D(Basis(bend) * _rg[_parent[i]].basis, Vector3.ZERO).affine_inverse() * Transform3D(Basis(next) * _rg[i].basis, Vector3.ZERO)
		_local[i].origin = _rest[i].origin
		bend = next


## 頭的位置（世界座標），拍照取景用。
func head_at() -> Vector3:
	return global_transform * _to_char(_pos("Head"))


## 拍卡片時的表情。
func card_mood() -> Mood:
	return [Mood.SMILE, Mood.FOCUS, Mood.HAPPY][int(_look.get("mood", 0))]


func set_mood(mood: Mood) -> void:
	if mood == _mood:
		return
	_mood = mood
	_head_mat.set_shader_parameter("mood", float(mood))
	_show_mood()


## 這場比賽弄髒的球衣：[隊伍, 背號] → 0–1。換到別的位置還是髒的，新比賽開始時清空。
static var laundry := {}


## 滑壘、飛撲之後球衣沾上紅土，越撲越髒。
func soil(amount: float) -> void:
	var key := [colors.get("word", 0), number]
	laundry[key] = minf(1.0, float(laundry.get(key, 0.0)) + amount)
	refresh_dirt()


func refresh_dirt() -> void:
	_body_mat.set_shader_parameter("dirt", float(laundry.get([colors.get("word", 0), number], 0.0)))


## 打擊姿勢與投球抬腿的個人風格（poses.gd 的 style 與 kick）。
func style() -> Dictionary:
	return _look


## 把角色所有看得到的東西放到指定的渲染圖層（鏡頭用 cull_mask 決定要不要畫）。
func set_layers(layers: int) -> void:
	_layers = layers
	for v in find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = layers


## 打者的護耳在面向投手那一側。
func set_flap_side(lead_is_left: bool) -> void:
	var side := -1 if lead_is_left else 1
	if side != _flap:
		_flap = side
		_refresh_head()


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
		_order.append(i)
	_outer = _parent.duplicate()
	_init_limbs(true)


func _init_limbs(toe_tip: bool) -> void:
	# 靜止姿勢是 T-pose、面向 +Z：膝蓋往前（+Z）突出、手肘往後（-Z）突出。
	for s: String in ["l", "r"]:
		_init_hinge("upperarm_" + s, "lowerarm_" + s, "hand_" + s, Vector3(0, 0, -1))
		_init_hinge("thigh_" + s, "calf_" + s, "foot_" + s, Vector3(0, 0, 1))
		_rf["foot_" + s] = _frame(_dir("foot_" + s, "ball_" + s), Vector3.UP)
		_rf["ball_" + s] = _frame(_dir("ball_" + s, "ball_leaf_" + s) if toe_tip else Vector3.BACK, Vector3.UP)
		_rf["clavicle_" + s] = _frame(_dir("clavicle_" + s, "upperarm_" + s), Vector3.UP)
		_len["clavicle_" + s] = _dist("clavicle_" + s, "upperarm_" + s)
		# 手：y 軸是手指的方向，z 軸是拇指那一側（握棒時對準棒頭）
		var knuckle: bool = _bone.has("middle_01_" + s)
		_rf["hand_" + s] = _frame(_dir("hand_" + s, "middle_01_" + s) if knuckle else _dir("lowerarm_" + s, "hand_" + s), Vector3.BACK)
		_len["hand_" + s] = _dist("hand_" + s, "middle_01_" + s) if knuckle else 0.1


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
	if origin == null:
		_settle(_parent[i])
	var o: Vector3 = origin if origin != null else _g[_parent[i]] * _rest[i].origin
	_g[i] = Transform3D(basis, o)
	_done[i] = 1


func _follow(name: String) -> void:
	_settle(_bone[name])


## 這根骨頭還沒擺過就照靜止姿勢接在父骨頭上（父骨頭沒擺過也一起補）。
func _settle(i: int) -> void:
	if i < 0 or _done[i]:
		return
	_settle(_parent[i])
	_g[i] = (_norm if _parent[i] < 0 else _g[_parent[i]]) * _local[i]
	_done[i] = 1


## 動漫髮型的髮尾：一個掛在後腦勺下面、有慣性的點，著色器照它的位置把頭髮彎過去。
func _swing_hair(head: Basis) -> void:
	var usec := Time.get_ticks_usec()
	var dt := sway_dt if sway_dt >= 0.0 else (usec - _hair_usec) * 0.000001 * Engine.time_scale
	_hair_usec = usec
	var world := (global_basis if is_inside_tree() else basis).orthonormalized() * head
	var root := head_center()
	# 頭低下或歪的時候，頭髮還是大致往下垂
	var rest := (Vector3.DOWN * 0.6 - world.y * 0.4).normalized() * HAIR_LENGTH
	var moved := root - _hair_root
	_hair_root = root
	if _hair_tip == Vector3.INF or dt > 0.5 or moved.length() > 0.6:
		_hair_tip = root + rest
		_hair_speed = Vector3.ZERO
	else:
		_hair_tip += moved * 0.35
		for k in clampi(ceili(dt * 60.0), 1, 3):
			var h := minf(dt, 0.05) / clampi(ceili(dt * 60.0), 1, 3)
			_hair_speed += ((root + rest - _hair_tip) * 130.0 - _hair_speed * 9.0) * h
			_hair_tip += _hair_speed * h
	var off := world.inverse() * (_hair_tip - root) + Vector3(0, HAIR_LENGTH, 0)
	off = off.limit_length(0.17)
	off.z = maxf(off.z, -0.03)          # 往前會穿過脖子
	_anime_mat.set_shader_parameter("sway", off)


## 匯入模型的頭髮、裙子和輔助骨頭：照順序從根部往末端擺。
func _settle_loose() -> void:
	for alias: String in _bone:
		_settle(_bone[alias])
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Variant = cam.global_position if cam else null
	_motion.begin((global_transform if is_inside_tree() else transform) * _k, _g, eye, sway_dt)
	for i in _order:
		if not _done[i]:
			if _motion.has(i):
				_g[i] = _motion.settle(i, (_norm if _parent[i] < 0 else _g[_parent[i]]) * _local[i], _g)
				_done[i] = 1
			else:
				_settle(i)
	_motion.finish()


func _pos(name: String) -> Vector3:
	return _g[_bone[name]].origin


func _to_skel(p: Vector3) -> Vector3:
	return _k.affine_inverse() * p


func _to_char(p: Vector3) -> Vector3:
	return _k * p


func _skel_basis(b: Basis) -> Basis:
	return _kbi * b * _kb


func _curl_fingers(s: String, amount: float) -> void:
	for f: String in FINGERS:
		for j in 3:
			var i: int = _bone["%s_0%d_%s" % [f, j + 1, s]]
			var ang: float = [1.25, 1.45, 0.9][j] * amount
			_local[i] = _rest[i] * Transform3D(Basis(Vector3.RIGHT, ang), Vector3.ZERO)
	for j in 3:
		var i: int = _bone["thumb_0%d_%s" % [j + 1, s]]
		_local[i] = _rest[i] * Transform3D(Basis(Vector3.RIGHT, [0.35, 0.5, 0.45][j] * amount), Vector3.ZERO)


## 手勢：握棒、放鬆、握球、戴手套。只有換手勢的時候才重算手指。
func _shape_hands(pose: Dictionary) -> void:
	var glove: String = pose.get("glove_hand", "")
	var ball: String = pose.get("ball_hand", "")
	for s: String in ["l", "r"]:
		var want := "fist" if kind == "batter" else "glove" if s == glove and _mitts.has(s) else "ball" if s == ball else "rest"
		if _hold.get(s, "") == want:
			continue
		_hold[s] = want
		if _mitts.has(s):
			_mitts[s].visible = want == "glove"
		if _rig == "":
			_curl_fingers(s, 1.0 if want == "fist" else 0.42)
		else:
			_curl_avatar(s, 1.0 if want == "fist" else 0.42)
		# 戴手套的手：手指縮進掌心，才不會從手套裡伸出來
		for f: String in FINGERS + ["thumb"]:
			var i: int = _bone.get(f + "_01_" + s, -1)
			if i >= 0 and i < _sk.get_bone_count():
				_sk.set_bone_pose_scale(i, Vector3.ONE * (0.02 if want == "glove" else 1.0))
		var hand := _rg[_bone["hand_" + s]]
		var g := (hand.basis * (_grip[s] as Vector3)).normalized()
		var at := hand.origin + g * 0.150 + Vector3.DOWN * 0.050 + Vector3.BACK * 0.030      # 手套的球窩
		if want != "glove":
			at = _wrap_ball(s, g, want == "ball")
		_ball_at[s] = hand.affine_inverse() * at


## 握球：每根手指往掌心彎，一節一節彎到碰到球為止，所以不會穿過球。回傳球心（靜止姿勢的座標）。
func _wrap_ball(s: String, g: Vector3, wrap: bool) -> Vector3:
	var hand := _rg[_bone["hand_" + s]]
	if not (_bone.has("index_01_" + s) and _bone.has("middle_01_" + s)):
		return hand.origin + g * 0.12 + Vector3.DOWN * 0.05
	var knuckle := (_rg[_bone["index_01_" + s]].origin + _rg[_bone["middle_01_" + s]].origin) * 0.5
	var center := knuckle + g * 0.024 + Vector3.DOWN * (BALL + 0.013)
	if not wrap:
		return center
	for f: String in FINGERS:
		var from := hand
		for j in 3:
			var name := "%s_0%d_%s" % [f, j + 1, s]
			if not _bone.has(name):
				break
			var i: int = _bone[name]
			var joint := from * _rest[i]
			var axis := Vector3.RIGHT
			if _rig != "":
				axis = (_rg[i].basis.inverse() * g.cross(Vector3.DOWN)).normalized()
			var next := _next_joint(f, j, s, i, g)
			var bend := 0.75
			for k in 40:
				var a := -0.25 + k * 0.045
				var turned := joint * Transform3D(Basis(axis, a), Vector3.ZERO)
				if minf((turned * next).distance_to(center), (turned * (next * 0.55)).distance_to(center)) <= BALL + 0.0095:
					bend = a
					break
			_local[i] = _rest[i] * Transform3D(Basis(axis, bend), Vector3.ZERO)
			from = from * _local[i]
	# 拇指從球的下面扣住
	var chain: Array[int] = []
	for j in 3:
		if _bone.has("thumb_0%d_%s" % [j + 1, s]):
			chain.append(_bone["thumb_0%d_%s" % [j + 1, s]])
	if chain.size() < 3:
		return center
	var goal := center + (Vector3.DOWN * 0.45 + Vector3.BACK * 0.62 - g * 0.64).normalized() * (BALL + 0.012)
	for i in chain:
		_local[i] = _rest[i]
	var tip := _next_joint("thumb", 2, s, chain[2], g)
	for pass_ in 14:
		for j in [2, 1, 0]:
			var world: Array[Transform3D] = [hand * _local[chain[0]]]
			world.append(world[0] * _local[chain[1]])
			world.append(world[1] * _local[chain[2]])
			var pivot: Transform3D = world[j]
			var a := (pivot.affine_inverse() * (world[2] * tip)).normalized()
			var b := (pivot.affine_inverse() * goal).normalized()
			_local[chain[j]] = _local[chain[j]] * Transform3D(Basis(Quaternion.IDENTITY.slerp(Quaternion(a, b), 0.5)), Vector3.ZERO)
	return center


## 這一節的末端（這根骨頭的本地座標）。最後一節沒有下一根骨頭，用前一節的長度估。
func _next_joint(f: String, j: int, s: String, i: int, g: Vector3) -> Vector3:
	for name: String in ["%s_0%d_%s" % [f, j + 2, s], "%s_0%d_leaf_%s" % [f, j + 2, s]]:
		if _bone.has(name):
			return _rest[_bone[name]].origin
	return _rg[i].basis.inverse() * (g * 0.024)


# ---------------------------------------------------------------- 擺姿勢

## pose 的欄位（全部是本地座標）：
## tag：動作的名字，換動作時會自動銜接；mix：銜接幾秒
## pelvis: Vector3、pelvis_yaw、pelvis_pitch（往前趴是正的）、chest_yaw、chest_tilt、chest_roll、head_yaw、head_pitch: float
## hand_l / hand_r：掌心位置；foot_l / foot_r：腳踝在地面的投影（腳離地時 y > 0）
## 可選：bat_dir（握著球棒，棒頭的方向；有給的時候手掌會轉成包住握把，hand_l / hand_r 是握把上的點）、heel_l / heel_r（腳跟抬起高度）、toe_l / toe_r（腳尖方向）、elbow_l / elbow_r（手肘大致朝向的點）、glove_hand（戴手套的手）、ball_hand（握著球的手）
func apply_pose(wanted: Dictionary) -> void:
	_blink_now()
	var pose := _look_around(_blend_in(wanted))
	_done.fill(0)
	_shape_hands(pose)
	var pb := Basis(Vector3.UP, float(pose.get("pelvis_yaw", 0.0))) * Basis(Vector3.RIGHT, -float(pose.get("pelvis_pitch", 0.0)))
	var cb := Basis(Vector3.UP, float(pose.get("chest_yaw", 0.0))) * Basis(Vector3.RIGHT, -float(pose.get("chest_tilt", 0.0))) * Basis(Vector3.FORWARD, float(pose.get("chest_roll", 0.0)))
	var hb := Basis(Vector3.UP, float(pose.get("head_yaw", 0.0))) * Basis(Vector3.RIGHT, float(pose.get("head_pitch", 0.0)))
	var pbs := _skel_basis(pb)
	var cbs := _skel_basis(cb)
	var hbs := _skel_basis(hb)
	var fwd := pb * Vector3(0, 0, -1)

	if _bone.has("root"):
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
		var pole: Vector3 = pose.get("elbow_" + s, shoulder + cb * Vector3(sgn * 0.3, -0.5, 0.25))
		var hold: Vector3 = pose.get("bat_dir", Vector3.ZERO)
		var fist := _fist(s, shoulder, target, hold, pole)
		var wrist := target - (target - shoulder).normalized() * PALM if hold == Vector3.ZERO else fist.origin
		# 接球：手套的球窩轉向球來的方向（正前方）
		var turn := _open_glove(s, pose)
		var tips := (pose.get("glove_up", Vector3.UP) as Vector3).normalized()
		if turn > 0.0:
			wrist = target - (target - shoulder).normalized().slerp(tips, turn) * PALM
		# 伸不到：先聳肩把肩膀往目標帶，再不夠就把手臂稍微拉長
		var excess := shoulder.distance_to(wrist) - (l1 + l2 - 0.005)
		if excess > 0.0:
			var c := _pos(clav)
			var moved := _to_skel(shoulder + (wrist - shoulder).normalized() * minf(excess, _shrug))
			_place(clav, _aim(clav, moved - c, Vector3.UP))
			shoulder = _to_char(_g[_bone[clav]] * _rest[_bone["upperarm_" + s]].origin)
			if hold != Vector3.ZERO:
				fist = _fist(s, shoulder, target, hold, pole)
				wrist = fist.origin
		var stretch := clampf(shoulder.distance_to(wrist) / (l1 + l2 - 0.005), 1.0, MAX_ARM_STRETCH if _rig == "" else MAX_AVATAR_STRETCH)
		l1 *= stretch
		l2 *= stretch
		var elbow := _ik(shoulder, wrist, l1, l2, pole)
		wrist = _reach(shoulder, wrist, l1 + l2)
		_limb("upperarm_" + s, "lowerarm_" + s, _to_skel(shoulder), _to_skel(elbow), _to_skel(wrist), _to_skel(pole), true)
		var hand_i: int = _bone["hand_" + s]
		var natural := _g[_bone["lowerarm_" + s]].basis * _rest[hand_i].basis
		if hold == Vector3.ZERO and turn > 0.0:
			# 靜止時手指朝外、手心朝下、拇指朝前；右手是鏡像
			var side := signf((_rg[hand_i].basis * (_grip[s] as Vector3)).x)
			var rest := Basis(Vector3(side, 0, 0), Vector3.DOWN, Vector3.BACK)
			var open := Basis(tips, Vector3.FORWARD, tips.cross(Vector3.FORWARD) * -side)
			var facing := _kbi * open * rest.inverse() * _rg[hand_i].basis
			var hand := Basis(natural.get_rotation_quaternion().slerp(facing.get_rotation_quaternion(), turn)).scaled_local(natural.get_scale())
			_grab(s, hand, natural, _to_skel(wrist))
		elif hold == Vector3.ZERO:
			_place("hand_" + s, natural, _to_skel(wrist))
		else:
			_grab(s, _kbi * fist.basis * (_rf["hand_" + s] as Basis).inverse() * _rg[hand_i].basis, natural, _to_skel(wrist))
		var h := _g[_bone["hand_" + s]]
		if hold != Vector3.ZERO:       # 真正握住的點，握把從這裡穿過去
			var grip := _kb * h.basis * _rg[hand_i].basis.inverse() * (_rf["hand_" + s] as Basis)
			hand_pos[s] = to_global(_to_char(h.origin) + (grip.y.normalized() * GRIP_LENGTH - grip.x.normalized() * GRIP_DEPTH * sgn) * float(_len["hand_" + s]))
			continue
		hand_pos[s] = to_global(_to_char(h.origin + (h.basis * (_grip[s] as Vector3)).normalized() * PALM))

	if _motion:
		_settle_loose()
	for i in _order:
		_settle(i)
	for i in _order:
		var p := _outer[i]
		if p == -2:
			continue           # 虛擬骨頭
		var l := (_norm if p < 0 else _g[p]).affine_inverse() * _g[i]
		_sk.set_bone_pose_position(i, l.origin)
		_sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())

	if _hair != null and _hair.visible and _rig == "":
		_swing_hair(hb)

	for s: String in ["l", "r"]:
		ball_pos[s] = to_global(_to_char(_g[_bone["hand_" + s]] * (_ball_at[s] as Vector3)))


## 手套轉向球的程度 0–1，慢慢轉過去，換動作時手腕才不會突然翻面。
func _open_glove(s: String, pose: Dictionary) -> float:
	var want := float(pose.get("glove_turn", 0.0)) if s == pose.get("glove_hand", "") and _mitts.has(s) else 0.0
	_turn[s] = want if _turn_now else move_toward(float(_turn.get(s, 0.0)), want, get_process_delta_time() * 6.0)
	if s == "r":
		_turn_now = false
	return smoothstep(0.0, 1.0, _turn[s])


## 握住球棒的手：basis 是手的方向（y 手指、z 拇指側），origin 是手腕。
## 手指跟握把垂直，再順著前臂的方向稍微斜一點；手腕要在哪裡看手肘，手肘又看手腕，所以多算幾次。
func _fist(s: String, shoulder: Vector3, at: Vector3, axis: Vector3, pole: Vector3) -> Transform3D:
	if axis == Vector3.ZERO:
		return Transform3D()
	var palm := 1.0 if s == "l" else -1.0       # 手心在 x 軸的哪一邊
	var out := Transform3D()
	var d := at - shoulder
	for k in 4:
		d = d.normalized()
		var along := d.dot(axis)
		var y := (d - axis * along).normalized() + axis * clampf(along, -GRIP_SLANT, GRIP_SLANT)
		out.basis = _frame(y, axis)
		out.origin = at - (out.basis.y * GRIP_LENGTH + out.basis.x * palm * GRIP_DEPTH) * _len["hand_" + s]
		d = at - _ik(shoulder, out.origin, _len["upperarm_" + s], _len["lowerarm_" + s], pole)
	return out


## 把手轉到握棒的方向。前臂跟著轉一半，手腕才不會像擰毛巾。
func _grab(s: String, hand: Basis, natural: Basis, wrist: Vector3) -> void:
	var i: int = _bone["lowerarm_" + s]
	var axis := (wrist - _g[i].origin).normalized()
	var a := natural.x - axis * natural.x.dot(axis)
	var b := hand.x - axis * hand.x.dot(axis)
	if a.length() > 0.01 and b.length() > 0.01:
		_g[i].basis = Basis(axis, a.signed_angle_to(b, axis) * 0.5) * _g[i].basis
	_place("hand_" + s, hand, wrist)


## 手跟前臂的夾角（度），測試用。
func wrist_bend(s: String) -> float:
	var hand := _g[_bone["hand_" + s]].basis * _rg[_bone["hand_" + s]].basis.inverse() * (_rf["hand_" + s] as Basis)
	return rad_to_deg(hand.y.angle_to(_pos("hand_" + s) - _pos("lowerarm_" + s)))


func head_center() -> Vector3:
	var i: int = _bone["Head"]
	return to_global(_to_char(_g[i] * (_rg[i].affine_inverse() * HEAD_CENTER)))


func _blend_in(pose: Dictionary) -> Dictionary:
	var tag: String = pose.get("tag", "")
	if tag != _tag:
		_tag = tag
		_from = _shown
		_mix = 0.0 if not _shown.is_empty() else 1.0
	if _mix < 1.0:
		_mix = minf(1.0, _mix + get_process_delta_time() / float(pose.get("mix", MIX_TIME)))
		pose = Poses.blend(_from, pose, smoothstep(0.0, 1.0, _mix))
	_shown = pose
	return pose


## 換人或瞬間移動之後呼叫：下一個姿勢直接擺好，不從舊姿勢滑過去。
func cut_pose() -> void:
	_shown = {}
	_mix = 1.0
	_turn_now = true
	_hair_tip = Vector3.INF
	if _motion:
		_motion.restart()


func _look_around(pose: Dictionary) -> Dictionary:
	if watch == null:
		return pose
	var eye: Vector3 = (pose["pelvis"] as Vector3) + Vector3(0, 0.75, 0)
	var d: Vector3 = to_local(watch) - eye
	if Vector2(d.x, d.z).length() < 0.4:
		return pose
	var out := pose.duplicate()
	var chest: float = pose.get("chest_yaw", 0.0)
	out["head_yaw"] = chest + clampf(angle_difference(chest, atan2(-d.x, -d.z)), -NECK_YAW, NECK_YAW)
	out["head_pitch"] = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.6, 0.7)
	return out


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

func _dress(body: MeshInstance3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = BODY_SHADER
	m.set_shader_parameter("atlas", ATLAS)
	m.set_shader_parameter("folds", FOLDS)
	var jersey: Color = colors["jersey"]
	for key: String in ["jersey", "pants", "trim", "socks", "shoe"]:
		m.set_shader_parameter(key, colors[key])
	m.set_shader_parameter("under", colors.get("under", colors["trim"]))
	m.set_shader_parameter("glove", colors.get("gloves", colors["trim"]))
	m.set_shader_parameter("outline", _outline(jersey))
	m.set_shader_parameter("gear", colors["hat"])
	m.set_shader_parameter("gloved", 1.0 if kind == "batter" else 0.0)
	m.set_shader_parameter("catcher", 1.0 if kind == "catcher" else 0.0)
	m.set_shader_parameter("pinstripe", 1.0 if colors.get("pinstripe", false) else 0.0)
	m.set_shader_parameter("word", float(colors.get("word", 0)))
	body.material_override = m
	_body_mat = m


## 印在 base 上的字要用什麼顏色的外框才清楚。
static func _outline(base: Color) -> Color:
	return Color(0.96, 0.96, 0.94) if base.get_luminance() < 0.75 else Color(0.72, 0.74, 0.78)


## 掛在骨頭上的節點。回傳的節點座標軸跟角色本地一致（-Z 朝前），原點在 at（骨架靜止姿勢的座標）。
func _attach(bone: String, at: Vector3) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	_sk.add_child(ba)
	var holder := Node3D.new()
	holder.transform = _rg[_bone[bone]].affine_inverse() * Transform3D(_kbi, at)
	ba.add_child(holder)
	return holder


func _add_head() -> void:
	var holder := _attach("Head", HEAD_CENTER)
	holder.transform = holder.transform.scaled_local(Vector3.ONE * HEAD_SCALE)
	_head_holder = holder
	_head_rest = holder.transform
	_head_mat = ShaderMaterial.new()
	_head_mat.shader = HEAD_SHADER
	var hat: Color = colors["hat"]
	_head_mat.set_shader_parameter("atlas", ATLAS)
	_head_mat.set_shader_parameter("hat", hat)
	_head_mat.set_shader_parameter("brim", colors.get("brim", hat))
	_head_mat.set_shader_parameter("logo", colors.get("logo", Color(0.96, 0.96, 0.94)))
	_head_mat.set_shader_parameter("logo_edge", hat.darkened(0.45))
	_head_mat.set_shader_parameter("glossy", 1.0 if kind in ["batter", "catcher"] else 0.0)
	_head_mat.set_shader_parameter("word", float(colors.get("word", 0)))
	_head = MeshInstance3D.new()
	_head.material_override = _head_mat
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(_head)


func _refresh_head() -> void:
	var hat: int = {"batter": Parts.Hat.HELMET, "catcher": Parts.Hat.CATCHER}.get(kind, Parts.Hat.CAP)
	var anime: bool = _look.get("anime", false)
	_head.mesh = Parts.head(hat, _look["hair"], _flap, anime)
	_head.position.y = ANIME_DROP if anime else 0.0
	if anime and _face == null:
		_anime_mat = ShaderMaterial.new()
		_anime_mat.shader = ANIME_SHADER
		_anime_mat.set_shader_parameter("strands", load(ANIME + "hair.png"))
		_face = _add_anime_part()
		_hair = _add_anime_part()
		_glasses = _add_anime_part()
		_glasses.material_override = Eyewear.material()
	if _face == null:
		return
	_face.visible = anime
	_hair.visible = anime
	_glasses.visible = anime
	if not anime:
		return
	var face: String = ANIME_FACES[_look["face"]]
	_face.mesh = load(ANIME + face + ".res")
	_hair.mesh = load(ANIME + "hair_%s_%s.res" % [ANIME_HAIRS[_look["hair"]], ["cap", "helmet", "catcher"][hat]])
	_anime_mat.set_shader_parameter("face", load(ANIME + face + ".png"))
	for key: String in ["skin", "hair_color", "eye_color"]:
		_anime_mat.set_shader_parameter(key.trim_suffix("_color") if key == "hair_color" else key, _look[key])
	for key: String in ["eye_size", "eye_tilt", "eye_gap", "eye_height", "brow_tilt", "brow_height", "mouth_size", "mouth_height", "jaw", "cheek", "blush", "mark"]:
		_anime_mat.set_shader_parameter(key, _look.get(key, 0))
	_anime_mat.set_shader_parameter("brow_drop", [0.021, 0.009][_look["face"]])
	_anime_mat.set_shader_parameter("tip", _look.get("tip", Color.TRANSPARENT))
	_glasses.mesh = Eyewear.mesh(_look.get("glasses", Eyewear.Kind.NONE))
	_show_mood()


func _add_anime_part() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = _anime_mat
	mi.layers = _head.layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # 帽子和身體的影子就夠了
	mi.position.y = ANIME_DROP
	_head.get_parent().add_child(mi)
	return mi


func _show_mood() -> void:
	if _face == null or _face.mesh == null:
		return
	for i in 4:
		_face.set_blend_shape_value(i, MOOD_FACES[_mood][i])
	_face.set_blend_shape_value(4, _blink)


## 偶爾眨眼。笑到瞇眼的時候不用。
func _blink_now() -> void:
	if not blinks or _face == null or not _face.is_visible_in_tree():
		return
	var t := fposmod(Time.get_ticks_msec() * 0.001 + float(_look["blink"]) * BLINK_EVERY, BLINK_EVERY)
	var b := 0.0 if _mood == Mood.HAPPY else snappedf(1.0 - clampf(absf(t - 0.09) / 0.09, 0.0, 1.0), 0.25)
	if b != _blink:
		_blink = b
		_face.set_blend_shape_value(4, b)


func _add_mitt(side: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = _sk.get_bone_name(_bone["hand_" + side])
	_sk.add_child(ba)
	var mitt := Node3D.new()
	ba.add_child(mitt)
	# 手骨的本地 y 軸沿著手指、+z 是拇指那側；手套網格的 +X 是手掌朝的方向
	var rest: Basis = _rg[_bone["hand_" + side]].basis
	var palm: Vector3 = (rest.inverse() * Vector3.DOWN).normalized()
	var y: Vector3 = _grip[side]
	var x := (palm - y * palm.dot(y)).normalized()
	var thumb: Vector3 = rest.inverse() * Vector3.BACK        # 拇指那側；右手的手套是左手的鏡像
	var z := x.cross(y)
	mitt.transform.basis = Basis(x, y, z * signf(z.dot(thumb))).scaled(Vector3.ONE / rest.get_scale().x)
	var mi := MeshInstance3D.new()
	mitt.add_child(mi)
	mitt.visible = false
	return mitt
