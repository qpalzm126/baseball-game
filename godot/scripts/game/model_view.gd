extends "res://scripts/game/look_preview.gd"
## 檢視球員模型的 3D 畫面：可以轉圈、抬高鏡頭、拉近，人物會做打擊、投球這些動作。頁面在 model_screen.gd。
## 轉圈是轉人物、不是轉鏡頭，所以不管看哪一面都照得到光。

const BatMesh := preload("res://scripts/game/bat_mesh.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")
const BatterMotion := preload("res://scripts/game/batter_motion.gd")
const BallPhysics := preload("res://scripts/physics/ball_physics.gd")

const NAMES := {"stand": "站立", "swing": "揮棒", "pitch": "投球", "field": "守備", "run": "跑步", "cheer": "慶祝"}
const FOV := 24.5
const NEAR := 0.9                      # 鏡頭離人物最近、最遠幾公尺
const FAR := 9.0
const FULL := 4.8                      # 剛好看到全身
const CLOSE := 1.9                     # 剛好看到臉
const LOW := -0.35                     # 鏡頭往下、往上最多轉多少（弧度）
const HIGH := 1.25
const FLOOR := 0.12                    # 鏡頭不會鑽到地面下
const SPEED := 0.55                    # 揮棒太快看不清楚，放慢播

var action := "stand"
var pitch := 0.06                      # 鏡頭往上抬的角度
var dist := FULL
var height := 1.0                      # 鏡頭看著多高的地方
var spin := 0.0                        # 放手之後還在轉的速度（弧度／秒）
var auto_turn := false

var _card := {}
var _kind := ""
var _auto := "body"                    # 自動取景："body" 全身、"head" 臉，空字串是玩家自己調過
var _now := Vector3(FULL, 1.0, 0.06)   # 目前的距離、高度、角度，慢慢追上面的目標
var _middle := Vector2.ZERO            # 人物的重心離原點多遠（人物的本地座標）
var _t := 0.0                          # 這個動作做了幾秒
var _bat := BatModel.new()
var _bat_node: Node3D
var _ball: MeshInstance3D
var _shadow: MeshInstance3D
var _hold: Array[Vector3] = []
var _swing_from: Array[Vector3] = []
var _after := 0.0
var _recover := 1.0
var _last := {}                        # 現在的姿勢
var _before := {}                      # 收棒的姿勢，回到預備時從這裡滑過去


func _ready() -> void:
	super()
	_spot(3.4, Color(0.55, 0.72, 1.0, 0.55), 0)
	_shadow = _spot(1.5, Color(0.0, 0.0, 0.02, 0.62), 1)
	_bat_node = BatMesh.build()
	add_child(_bat_node)
	_ball = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = BallPhysics.RADIUS
	mesh.height = mesh.radius * 2.0
	_ball.mesh = mesh
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/baseball.gdshader")
	_ball.material_override = skin
	add_child(_ball)
	_cam.near = 0.05


## 地上一塊往外淡掉的圓。
func _spot(across: float, color: Color, order: int) -> MeshInstance3D:
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.render_priority = order
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * across
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = 0.002 * order
	add_child(mi)
	return mi


## 這張卡可以看哪些動作。
static func actions(card: Dictionary) -> Array[String]:
	var out: Array[String] = ["stand"]
	if CardRules.is_batter(card):
		out.append("swing")
	if CardRules.is_pitcher(card):
		out.append("pitch")
	if CardRules.is_batter(card):
		out.append_array(["field", "run"])
	out.append("cheer")
	return out


## 換人：角度和遠近留著，方便比較兩個人。新的人沒有這個動作就站著。
func show_card(card: Dictionary) -> void:
	_card = card
	_kind = ""
	play(action if action in actions(card) else "stand")


func play(what: String) -> void:
	action = what
	_t = 0.0
	_hold = []
	_swing_from = []
	_recover = 1.0
	_bat.reset()
	var kind := "pitcher"
	if what == "swing":
		kind = "batter"
	elif what == "field" and _catcher():
		kind = "catcher"
	if kind != _kind:
		_kind = kind
		_dress()
	_who.set_mood({"stand": Character.Mood.SMILE, "run": Character.Mood.SMILE, "cheer": Character.Mood.HAPPY}.get(what, Character.Mood.FOCUS))
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pose()


## 重新打開：從正面看全身。
func restart() -> void:
	action = "stand"
	auto_turn = false
	spin = 0.0
	_turn = FRONT
	look_at_part("body")
	_now = Vector3(dist, height, pitch)


func rest() -> void:
	super()
	_kind = ""


func _dress() -> void:
	if _who:
		_who.free()
	var league: Color = CardRules.Data.LEAGUES[_card["league"]]["color"]
	var dark := league.darkened(0.35)
	_who = Character.new()
	_who.card = _card
	_who.fine = true
	add_child(_who)
	_who.setup(_kind, {"word": 0, "pinstripe": CardRules.rarity_of(_card) == "SSR", "jersey": Color(0.95, 0.96, 0.97), "pants": Color(0.93, 0.94, 0.95),
		"socks": dark, "trim": dark, "shoe": Color(0.08, 0.08, 0.1), "hat": dark, "gloves": league}, str(_card["no"]))


func _catcher() -> bool:
	return CardRules.is_batter(_card) and _card["pos"][0] == "C"


# ---------------------------------------------------------------- 鏡頭

## "body" 看全身，"head" 看臉。
func look_at_part(part: String) -> void:
	_auto = part
	pitch = 0.06
	_frame_auto()


## 跟著人物取景：做動作時頭的高度會變。
func _frame_auto() -> void:
	if _auto == "body":
		var aspect := float(size.x) / maxf(size.y, 1.0)
		dist = FULL * clampf(0.95 / aspect, 1.0, 1.35) * (1.18 if action in ["cheer", "pitch", "swing"] else 1.0)
		height = 1.15 if action == "cheer" else 1.0
	elif _auto == "head":
		dist = CLOSE
		height = _who.head_at().y + 0.02 if _who else 1.6


## 拖曳：by 是往右、往下拖了幾度（弧度）。
func orbit(by: Vector2) -> void:
	turn(by.x)
	pitch = clampf(pitch + by.y, LOW, HIGH)


## 放大 k 倍（小於 1 是縮小）。at 是手指或滑鼠在畫面上的高度，1 是最上面、-1 是最下面：那個地方會留在原位。
func zoom(k: float, at := 0.0) -> void:
	_auto = ""
	var old := _half(dist)
	dist = clampf(dist / k, NEAR, FAR)
	height += at * (old - _half(dist))
	_keep_height()


## 上下移動，by 是畫面高度的一半的幾倍。
func pan(by: float) -> void:
	_auto = ""
	height += by * _half(dist)
	_keep_height()


## 畫面中間到上緣是幾公尺。
static func _half(d: float) -> float:
	return d * tan(deg_to_rad(FOV * 0.5))


## 拉得越近，能看的高度範圍越大；看全身時固定在中間。
func _keep_height() -> void:
	var tall := _who.scale.y if _who else 1.0
	var half := _half(dist) * 0.85
	height = clampf(height, minf(1.0, half), maxf(1.0, 1.95 * tall - half))


func _process(delta: float) -> void:
	if _who == null:
		return
	delta = minf(delta, 0.1)
	_clock += delta
	_t += delta
	turn((spin + (0.6 if auto_turn else 0.0)) * delta)
	spin *= exp(-delta * 4.0)
	_step_swing(delta)
	_pose()
	_frame_auto()
	var k := 1.0 - exp(-delta * 14.0)
	_now = _now.lerp(Vector3(dist, height, pitch), k)
	_middle = _middle.lerp(_center(), 1.0 - exp(-delta * 8.0))
	_aim()


## 鏡頭要對著的地方：看全身時是骨盆，拉近之後是頭。
func _center() -> Vector2:
	var hips: Vector3 = _last.get("pelvis", Vector3.ZERO)
	var head := _who.to_local(_who.head_at())
	var at := hips.lerp(head, smoothstep(FULL, CLOSE, dist)) * _who.scale.y
	return Vector2(at.x, at.z)


func _aim() -> void:
	var at := Vector3(_middle.x, 0.0, _middle.y).rotated(Vector3.UP, _turn)
	at.y = _now.y
	var from := at + Vector3(0.0, sin(_now.z), -cos(_now.z)) * _now.x
	from.y = maxf(from.y, FLOOR)
	_cam.fov = FOV
	_cam.look_at_from_position(from, at)


# ---------------------------------------------------------------- 動作

func _pose() -> void:
	_who.rotation.y = _turn
	var pose := _pose_now()
	_last = pose
	_who.apply_pose(pose)
	_bat_node.visible = action == "swing"
	if action == "swing":
		_bat_node.transform = _who.transform * BatMesh.aim(_hold[0], _hold[1])
	_place_ball()
	var hips: Vector3 = _who.transform * (pose["pelvis"] as Vector3)
	_shadow.position = Vector3(hips.x, _shadow.position.y, hips.z)


func _pose_now() -> Dictionary:
	match action:
		"swing":
			return _swing_pose()
		"pitch":
			var s := float(_card["hand"])
			var hand := Vector3(0.55 * s, 1.80, -1.85) / _who.scale.y       # 跟比賽裡的出手點一樣
			var t := _pitch_time()
			return Poses.pitcher_set(_clock, s, hand, 0.0) if t < 0.0 else Poses.pitcher(minf(t, 2.0), s, hand, float(_who.style()["windup"]))
		"field":
			if _catcher():
				return Poses.squat(Vector3(0.12 * sin(_t * 1.3), 0.72 + 0.16 * sin(_t * 0.9), -0.52))
			var u := fmod(_t, 4.2)
			return Poses.ready(1.0, _t * 3.0) if u < 2.4 else Poses.throw_ball((u - 2.4) / 0.9)
		"run":
			return Poses.run(_t * 1.35, 0.9, false)
		"cheer":
			return Poses.cheer(1 + int(_card["no"]) % 2, _t)
	var stand := Poses.waiting(2, _clock * 1.6)
	return stand if CardRules.is_batter(_card) or int(_card["hand"]) > 0 else _mirror(stand)


## 投球動作的時間：負的是站著準備，1.0 出手，2.0 之後停在收尾。
func _pitch_time() -> float:
	return fmod(_t, 4.0) - 1.0


## 左投的手套戴右手。
static func _mirror(pose: Dictionary) -> Dictionary:
	var out := {}
	for k: String in pose:
		var to := k.trim_suffix("_l") + "_r" if k.ends_with("_l") else (k.trim_suffix("_r") + "_l" if k.ends_with("_r") else k)
		var v: Variant = pose[k]
		if v is Vector3:
			v.x = -v.x
		elif k.ends_with("_yaw") or k == "chest_roll":
			v = -v
		out[to] = v
	if pose.has("glove_hand"):
		out["glove_hand"] = "r" if pose["glove_hand"] == "l" else "l"
	return out


## 球在投手或傳球的野手手上，出手後往前飛一小段。
func _place_ball() -> void:
	var s: String = _last.get("ball_hand", "")
	var flown := _pitch_time() - Poses.RELEASE_TIME if action == "pitch" else (fmod(_t, 4.2) - 2.4 - 0.54 if action == "field" and not _catcher() else -1.0)
	if s != "":
		_ball.position = _who.ball_pos[s]
		_ball.visible = true
	else:
		_ball.visible = flown >= 0.0 and flown < 0.2
		_ball.position += Vector3(0, 0, -1).rotated(Vector3.UP, _turn) * 18.0 * get_process_delta_time()


func _side() -> float:
	return -1.0 if int(_card["side"]) == -1 else 1.0


## 揮棒一輪：等球、蓄力、揮、停在收棒、回到預備。跟比賽用同一套 BatterMotion。
func _step_swing(delta: float) -> void:
	if action != "swing":
		return
	var u := fmod(_t, 4.0)
	if u >= 1.3 and u < 3.0:
		if not _bat.active and not _bat.finished:
			_swing_from = _hold
			_after = 0.0
			_bat.start(Vector3(0.0, 0.85, 0.0), int(_side()))
		_bat.advance(delta * SPEED)
		if _bat.finished:
			_after += delta * SPEED
	elif _bat.active or _bat.finished:
		_bat.reset()
		_recover = 0.0
		_before = _last
	_recover = minf(1.0, _recover + delta / BatterMotion.RECOVER_TIME)


func _swing_pose() -> Dictionary:
	var side := _side()
	_who.set_flap_side(side > 0.0)
	var u := fmod(_t, 4.0)
	var load := smoothstep(0.6, 1.2, u) if u < 3.0 else 0.0
	var ph: Array[float] = [0.0, 0.0]
	if _bat.active or _bat.finished:
		var box := Transform3D(Basis(Vector3.UP, -side * PI * 0.5).scaled(Vector3.ONE * _who.scale.y), Vector3(BatModel.body_x_for(int(side), Vector2.ZERO), 0.0, 0.05))
		ph = BatterMotion.phase(_bat, _after)
		_hold = BatterMotion.swing(_bat, _after, _swing_from, box.affine_inverse())
		return BatterMotion.pose(side, load, ph, _hold, _clock, _who.style())
	var goal := BatterMotion.ready(side, load, _clock * 2.6)
	if _hold.is_empty():
		_hold = goal
	else:
		var k := 1.0 - exp(-9.0 * get_process_delta_time())
		_hold = [_hold[0].lerp(goal[0], k), BatterMotion.turn(_hold[1], goal[1], k)]
	var pose := BatterMotion.pose(side, load, ph, _hold, _clock, _who.style())
	if _recover < 1.0:
		pose = Poses.blend(_before, pose, smoothstep(0.0, 1.0, _recover))
		BatterMotion.grip(pose, side, _hold)
	return pose
