extends SubViewport
## 捏角色時旁邊那個會動的人物。放在畫面底下一直留著，頁面重畫時不用重新載入模型。

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")
## 鏡頭：[看哪裡的高度, 距離, 視角]。
const SHOTS := {"head": [1.60, 2.2, 15.0], "body": [0.96, 4.6, 24.5]}
const FRONT := 0.35                    # 稍微側一點比正對著好看

var _who: Character
var _cam: Camera3D
var _turn := FRONT
var _shot := "head"
var _at := Vector3(1.60, 2.2, 15.0)
var _league := ""
var _clock := 0.0


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	size = Vector2i(720, 560)
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.78, 0.95)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l: Array in [[Vector3(-35, 150, 0), 1.0, Color(1.0, 0.96, 0.88)], [Vector3(-10, -40, 0), 0.5, Color(0.7, 0.82, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		add_child(sun)
	_cam = Camera3D.new()
	add_child(_cam)
	_aim()


## 換成這張卡的樣子。
func show_card(card: Dictionary) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _who and _league != card["league"]:
		_who.free()
		_who = null
	if _who == null:
		_league = card["league"]
		var color: Color = CardRules.Data.LEAGUES[_league]["color"]
		var dark := color.darkened(0.35)
		_who = Character.new()
		_who.card = card
		add_child(_who)
		_who.fine = true
		_who.setup("pitcher", {"word": 0, "pinstripe": false, "jersey": Color(0.95, 0.96, 0.97), "pants": Color(0.93, 0.94, 0.95),
			"socks": dark, "trim": dark, "shoe": Color(0.08, 0.08, 0.1), "hat": dark, "gloves": color}, str(card["no"]))
		_who.set_mood(Character.Mood.SMILE)
	else:
		_who.card = card
		_who.set_number(str(card["no"]))
	_pose()


func rest() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _who:
		_who.queue_free()
		_who = null
	_turn = FRONT


## "head" 是臉部特寫，"body" 是全身。
func frame(shot: String) -> void:
	_shot = shot


func turn(by: float) -> void:
	_turn = wrapf(_turn + by, -PI, PI)


func _process(delta: float) -> void:
	if _who == null:
		return
	_clock += delta
	var s: Array = SHOTS[_shot]
	_at = _at.lerp(Vector3(s[0], s[1], s[2]), 1.0 - exp(-delta * 10.0))
	_pose()


func _pose() -> void:
	_who.apply_pose(Poses.waiting(2, _clock * 1.6))
	_who.rotation.y = _turn
	_aim()


func _aim() -> void:
	var tall := _who.scale.y if _who else 1.0
	_cam.fov = _at.z
	_cam.look_at_from_position(Vector3(0, _at.x * tall + 0.05, -_at.y), Vector3(0, _at.x * tall, 0))
