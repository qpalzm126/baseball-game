extends Node3D
## 主場景。打擊模式：投手投球 → 玩家瞄準與揮棒；投球模式：玩家選球種、瞄準、抓出手時機 → AI 打者判斷與揮棒。
## 兩種模式共用同一套物理：球的飛行、球棒擊球、鏡頭追球與結果判定。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")
const Contact := preload("res://scripts/physics/contact.gd")
const FieldBuilder := preload("res://scripts/game/field_builder.gd")
const Sfx := preload("res://scripts/game/sfx.gd")
const Hud := preload("res://scripts/game/hud.gd")
const Trail := preload("res://scripts/game/ball_trail.gd")
const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const Menu := preload("res://scripts/game/menu.gd")

enum State { WAIT, WINDUP, PITCH, IN_PLAY, RESULT }
enum Mode { MENU, PLAY, PAUSED }
enum Role { BAT, PITCH }

const SIM_DT := 1.0 / 960.0
const MAX_SIM_STEPS := 64
const RUBBER_Z := -18.44
const PLATE_HALF := 0.216
const ZONE_BOTTOM := 0.48
const ZONE_TOP := 1.07
const CATCHER_Z := 0.95
const WAIT_TIME := 1.2
const RELEASE_TIME := 1.0
const BAT_CAM_POS := Vector3(0.32, 1.78, 4.1)
const BAT_CAM_LOOK := Vector3(0.12, 0.92, RUBBER_Z)
const BAT_CAM_FOV := 40.0
# 直式（手機）畫面比較窄：鏡頭退後、移到打者與本壘板之間並往下壓，
# 讓打者整個入鏡、好球帶落在畫面中間，天空也少一些
const BAT_CAM_POS_PORTRAIT := Vector3(-0.1, 1.85, 5.5)
const BAT_CAM_LOOK_PORTRAIT := Vector3(-0.1, -2.0, RUBBER_Z)
const BAT_CAM_FOV_PORTRAIT := 46.0
const LANDSCAPE_UI_SIZE := Vector2i(1600, 900)
const PORTRAIT_UI_SIZE := Vector2i(540, 960)
const MPH := 2.23694
const FT := 3.28084

const PITCH_CAM_POS := Vector3(0.75, 2.95, RUBBER_Z - 6.5)
const PITCH_CAM_LOOK := Vector3(0.0, 0.95, 0.0)
const PITCH_CAM_FOV := 16.0
const PITCH_CAM_FOV_PORTRAIT := 19.0
const METER_TIME := 0.9        # 出手時機條從 0 跑到 1 的時間
const METER_SWEET := 0.8       # 最佳出手點
const PITCH_KEYS := ["FF", "SI", "SL", "CU", "CH"]

## 打者在打擊區內可以移動的範圍（公尺，相對預設站位）。
## x：負 = 靠近本壘板，正 = 站遠；y：負 = 往投手方向（站前面），正 = 往捕手方向（站後面）。
const STANCE_MIN := Vector2(-0.20, -0.50)
const STANCE_MAX := Vector2(0.30, 0.40)
const STANCE_SPEED := 0.6      # 按住方向鍵時每秒移動的距離

## 打擊模式用 speed / forgive / swing（玩家的投手與球棒）；
## 投球模式用 ai_*（AI 打者的擊球判定、時機誤差、追打壞球、被變化球騙的程度）。
const DIFFICULTIES := [
	{"name": "輕鬆", "speed": 0.80, "forgive": 2.4, "swing": 0.72, "ai_forgive": 0.9, "ai_timing": 0.034, "ai_aim": 0.065, "ai_chase": 1.5, "ai_fool": 0.55},
	{"name": "標準", "speed": 0.92, "forgive": 1.7, "swing": 0.86, "ai_forgive": 1.15, "ai_timing": 0.026, "ai_aim": 0.05, "ai_chase": 1.0, "ai_fool": 0.38},
	{"name": "職業", "speed": 1.00, "forgive": 1.15, "swing": 1.0, "ai_forgive": 1.4, "ai_timing": 0.018, "ai_aim": 0.036, "ai_chase": 0.6, "ai_fool": 0.24},
]

var state: int = State.WAIT
var mode: int = Mode.MENU
var role: int = Role.BAT
var menu: Menu
var state_time := 0.0
var result_hold := 1.5
var sim_accum := 0.0
var difficulty := 1
var batter_side := 1
var stance := Vector2.ZERO   # 玩家打者的站位（見 STANCE_MIN / STANCE_MAX）
var pitcher_hand := 1
var show_hint := false
var show_zone := true
var autoplay := false
var debug_cam: Array = []   # 截圖除錯用的固定鏡頭
var shot_path := ""
var shot_times: Array[float] = [3.0]
var _shot_index := 0
var _shot_clock := 0.0
var _pause_demo := false

var ball := BallPhysics.Ball.new()
var ball_active := false
var bat := BatModel.new()
var aim := Vector3(0.0, 0.78, 0.0)
var mouse_pos := Vector2(-1, -1)

# 每一球
var pitch_key := "FF"
var pitch_def: Dictionary = {}
var pitch_mph := 0.0
var pitch_target := Vector2.ZERO
var predicted_cross := Vector3.ZERO
var crossed_plate := false
var crossing := Vector3.ZERO
var swung := false
var swing_time := -1.0
var made_contact := false
var passed_hands := false
var miss_note := ""

# 投球模式
var sel_pitch := 0                  # PITCH_KEYS 的索引
var pitch_aim := Vector2(0.0, 0.78) # 玩家瞄準的進壘點（本壘板平面）
var meter_value := 0.0
var meter_locked := -1.0
var meter_quality := 0.0
var last_pitch_mph := 0.0
var ai_plan := {}
var _auto_press := 0.8

# 擊出去的球
var hit := {}
var landed := false
var landing := Vector3.ZERO
var fair_state := 0
var home_run := false
var hit_wall := false
var land_time := -1.0
var foul_time := -1.0
var hr_time := -1.0
var slowmo := false
var slowmo_used := false
var hitstop := false

# 球數與統計
var balls := 0
var strikes := 0
var stats := {}

# 節點
var cam: Camera3D
var hud: Hud
var sfx: Sfx
var trail: Trail
var ball_mesh: MeshInstance3D
var ball_shadow: MeshInstance3D
var cross_marker: MeshInstance3D
var cross_marker_time := 99.0
var zone_frame: Node3D
var bat_node: Node3D
var batter_char: Character
var pitcher_char: Character
var vis_hands := Vector3.ZERO
var vis_dir := Vector3.UP
var pitcher_anim_t := -1.0
var shake := 0.0
var cam_look := BAT_CAM_LOOK
var portrait := false
var touch_ui := false
var _layout_ready := false
var cam_follow := false
var clock := 0.0


func _ready() -> void:
	randomize()
	for arg in OS.get_cmdline_user_args():
		if arg == "--autoplay":
			autoplay = true
		elif arg.begins_with("--shot="):
			shot_path = arg.trim_prefix("--shot=")
		elif arg.begins_with("--debug-cam="):
			var v := arg.trim_prefix("--debug-cam=").split(",")
			debug_cam = [Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5])), float(v[6]) if v.size() > 6 else 40.0]
		elif arg.begins_with("--stance="):   # 截圖用：指定打者站位
			var sv := arg.trim_prefix("--stance=").split(",")
			stance = Vector2(float(sv[0]), float(sv[1])).clamp(STANCE_MIN, STANCE_MAX)
		elif arg == "--role=pitch":
			role = Role.PITCH
		elif arg.begins_with("--shot-times="):
			shot_times.clear()
			for v in arg.trim_prefix("--shot-times=").split(","):
				shot_times.append(float(v))
	_reset_stats()
	FieldBuilder.build(self)
	_build_camera()
	_build_ball()
	_build_zone()
	_build_batter()
	_build_pitcher()
	sfx = Sfx.new()
	add_child(sfx)
	hud = Hud.new()
	add_child(hud)
	trail = Trail.new()
	add_child(trail)
	menu = Menu.new()
	add_child(menu)
	menu.start_requested.connect(_start_game)
	menu.resume_requested.connect(_resume)
	menu.restart_requested.connect(_restart)
	menu.main_menu_requested.connect(_open_main_menu)
	menu.setting_changed.connect(_on_setting_changed)
	hud.pause_pressed.connect(func() -> void:
		if mode == Mode.PLAY:
			_pause())
	hud.pitch_selected.connect(_select_pitch)
	touch_ui = DisplayServer.is_touchscreen_available() or "--touch" in OS.get_cmdline_user_args()
	get_tree().root.size_changed.connect(_apply_layout)
	_apply_layout()
	_refresh_hud()
	_enter(State.WAIT)
	# 自動測試與除錯鏡頭直接進入打擊，其餘從標題選單開始
	if autoplay or not debug_cam.is_empty():
		_start_game()
	else:
		_open_main_menu()
	if "--pause-demo" in OS.get_cmdline_user_args():   # 截圖用：開局後自動暫停
		_pause_demo = true
		_start_game()


# ---------------------------------------------------------------- 版面

## 視窗比寬還高（手機直拿）時改用直式介面：介面基準縮成 540×960 讓字變大，HUD 與選單重新排版。
func _apply_layout() -> void:
	var sz := get_window().size
	var p := sz.y > sz.x
	var ui := PORTRAIT_UI_SIZE if p else LANDSCAPE_UI_SIZE
	if get_window().content_scale_size != ui:
		get_window().content_scale_size = ui
	if p == portrait and _layout_ready:
		return
	portrait = p
	_layout_ready = true
	hud.apply_layout(portrait, touch_ui)
	menu.apply_layout(portrait, touch_ui)
	_refresh_hud()
	if state == State.WAIT and role == Role.PITCH:
		hud.set_pitch_info(_pitch_prompt(), Color.WHITE)


func _bat_cam_pos() -> Vector3:
	return BAT_CAM_POS_PORTRAIT if portrait else BAT_CAM_POS


func _bat_cam_look() -> Vector3:
	return BAT_CAM_LOOK_PORTRAIT if portrait else BAT_CAM_LOOK


func _bat_cam_fov() -> float:
	return BAT_CAM_FOV_PORTRAIT if portrait else BAT_CAM_FOV


func _pitch_cam_fov() -> float:
	return PITCH_CAM_FOV_PORTRAIT if portrait else PITCH_CAM_FOV


func _pitch_prompt() -> String:
	return "選球種、點畫面瞄準進壘點並開始投球" if touch_ui else "選球種、滑鼠瞄準進壘點，點一下開始投球"


# ---------------------------------------------------------------- 選單

func _start_game() -> void:
	mode = Mode.PLAY
	menu.hide_menu()
	hud.visible = true
	_reset_stats()
	_enter(State.WAIT)
	_refresh_hud()
	_snap_camera()


## 進入比賽時鏡頭直接就位（不從選單的環繞鏡頭慢慢飛過來）。
func _snap_camera() -> void:
	if role == Role.PITCH:
		cam.position = PITCH_CAM_POS * Vector3(float(pitcher_hand), 1.0, 1.0)
		cam_look = PITCH_CAM_LOOK
		cam.fov = _pitch_cam_fov()
	else:
		var mirror := Vector3(float(batter_side), 1.0, 1.0)
		cam.position = _bat_cam_pos() * mirror
		cam_look = _bat_cam_look() * mirror
		cam.fov = _bat_cam_fov()
	cam.look_at(cam_look)


func _restart() -> void:
	_reset_stats()
	Engine.time_scale = 1.0
	slowmo = false
	_enter(State.WAIT)
	_refresh_hud()
	_resume()


func _resume() -> void:
	mode = Mode.PLAY
	menu.hide_menu()
	hud.visible = true


func _pause() -> void:
	mode = Mode.PAUSED
	menu.show_pause()


func _open_main_menu() -> void:
	mode = Mode.MENU
	Engine.time_scale = 1.0
	slowmo = false
	_enter(State.WAIT)
	hud.visible = false
	menu.show_title()


func _on_setting_changed(key: String, value: Variant) -> void:
	# 從暫停選單換左右打／左右投時，這一球作廢重投
	if key in ["batter_side", "pitcher_hand"] and not (state == State.WAIT or state == State.RESULT):
		_enter(State.WAIT)
	match key:
		"difficulty":
			difficulty = int(value)
		"batter_side":
			batter_side = int(value)
		"pitcher_hand":
			pitcher_hand = int(value)
			_animate_pitcher(0.0)
		"hint":
			show_hint = bool(value)
		"role":
			role = int(value)
			_enter(State.WAIT)
	_refresh_hud()


# ---------------------------------------------------------------- 建立場景

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = BAT_CAM_FOV
	cam.near = 0.05
	cam.far = 900.0
	add_child(cam)
	cam.position = BAT_CAM_POS
	cam.look_at(BAT_CAM_LOOK)


func _unshaded(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _lit(color: Color, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _build_ball() -> void:
	ball_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BallPhysics.RADIUS * 1.5   # 視覺上稍微放大，比較好追
	sm.height = sm.radius * 2.0
	ball_mesh.mesh = sm
	var m := _lit(Color(0.98, 0.98, 0.96), 0.45)
	m.emission_enabled = true
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = 0.35
	ball_mesh.material_override = m
	add_child(ball_mesh)
	ball_mesh.visible = false

	ball_shadow = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.07
	c.height = 0.002
	ball_shadow.mesh = c
	ball_shadow.material_override = _unshaded(Color(0, 0, 0, 0.45))
	ball_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball_shadow)
	ball_shadow.visible = false

	cross_marker = MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = BallPhysics.RADIUS
	cs.height = cs.radius * 2.0
	cross_marker.mesh = cs
	cross_marker.material_override = _unshaded(Color(1, 1, 1, 0.9))
	cross_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cross_marker)
	cross_marker.visible = false


func _build_zone() -> void:
	zone_frame = Node3D.new()
	add_child(zone_frame)
	var m := _unshaded(Color(1, 1, 1, 0.38))
	var w := PLATE_HALF * 2.0
	var h := ZONE_TOP - ZONE_BOTTOM
	var t := 0.008
	var parts := [
		[Vector3(w + t, t, t), Vector3(0, ZONE_TOP, 0)],
		[Vector3(w + t, t, t), Vector3(0, ZONE_BOTTOM, 0)],
		[Vector3(t, h, t), Vector3(-PLATE_HALF, (ZONE_TOP + ZONE_BOTTOM) * 0.5, 0)],
		[Vector3(t, h, t), Vector3(PLATE_HALF, (ZONE_TOP + ZONE_BOTTOM) * 0.5, 0)],
	]
	for p in parts:
		var b := BoxMesh.new()
		b.size = p[0]
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.material_override = m
		mi.position = p[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone_frame.add_child(mi)


func _capsule(radius: float, height: float, mat: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = height
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	return mi


func _sphere(radius: float, mat: Material) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = mat
	return mi


func _build_batter() -> void:
	batter_char = Character.new()
	add_child(batter_char)
	batter_char.setup("batter", {
		"jersey": Color(0.96, 0.96, 0.95), "pants": Color(0.93, 0.93, 0.92), "socks": Color(0.07, 0.13, 0.32),
		"trim": Color(0.07, 0.13, 0.32), "skin": Color(0.78, 0.58, 0.44), "shoe": Color(0.08, 0.08, 0.1),
		"hat": Color(0.07, 0.13, 0.32), "gloves": Color(0.85, 0.85, 0.88),
	}, "27")

	bat_node = Node3D.new()
	add_child(bat_node)
	var bm := CylinderMesh.new()
	bm.top_radius = BatModel.BARREL_RADIUS
	bm.bottom_radius = BatModel.HANDLE_RADIUS
	bm.height = BatModel.LENGTH + 0.08
	bm.radial_segments = 20
	var bat_mesh := MeshInstance3D.new()
	bat_mesh.mesh = bm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.80, 0.60, 0.34)
	wood.roughness = 0.3
	wood.clearcoat_enabled = true
	bat_mesh.material_override = wood
	bat_mesh.position = Vector3(0, BatModel.LENGTH * 0.5 - 0.04, 0)
	bat_node.add_child(bat_mesh)
	var cap := SphereMesh.new()
	cap.radius = BatModel.BARREL_RADIUS
	cap.height = BatModel.BARREL_RADIUS * 2.0
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = cap
	cap_mi.material_override = wood
	cap_mi.position = Vector3(0, BatModel.LENGTH, 0)
	cap_mi.scale = Vector3(1, 0.5, 1)
	bat_node.add_child(cap_mi)
	var knob := _sphere(0.024, _lit(Color(0.15, 0.1, 0.06), 0.5))
	knob.position = Vector3(0, -0.07, 0)
	knob.scale = Vector3(1, 0.5, 1)
	bat_node.add_child(knob)
	var tape := CylinderMesh.new()
	tape.top_radius = BatModel.HANDLE_RADIUS + 0.002
	tape.bottom_radius = BatModel.HANDLE_RADIUS + 0.003
	tape.height = 0.2
	var tape_mi := MeshInstance3D.new()
	tape_mi.mesh = tape
	tape_mi.material_override = _lit(Color(0.1, 0.1, 0.12), 0.8)
	tape_mi.position = Vector3(0, 0.04, 0)
	bat_node.add_child(tape_mi)


func _build_pitcher() -> void:
	pitcher_char = Character.new()
	add_child(pitcher_char)
	pitcher_char.position = Vector3(0, 0.25, RUBBER_Z)
	pitcher_char.rotation.y = PI      # 面向本壘（+Z）
	pitcher_char.setup("pitcher", {
		"jersey": Color(0.62, 0.64, 0.67), "pants": Color(0.62, 0.64, 0.67), "socks": Color(0.72, 0.1, 0.13),
		"trim": Color(0.72, 0.1, 0.13), "skin": Color(0.74, 0.55, 0.42), "shoe": Color(0.08, 0.08, 0.1),
		"hat": Color(0.72, 0.1, 0.13),
	}, "18")
	_animate_pitcher(0.0)


func _release_point() -> Vector3:
	return Vector3(-0.55 * pitcher_hand, 1.80, RUBBER_Z + 1.85)



# ---------------------------------------------------------------- 主迴圈

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	_shot_clock += real_dt
	_maybe_screenshot()
	if _pause_demo and mode == Mode.PLAY and _shot_clock > 0.8:
		_pause_demo = false
		_pause()
	if mode == Mode.PAUSED:
		return
	clock += delta
	if mode == Mode.MENU:
		_update_visuals(delta, real_dt)
		_update_camera(delta, real_dt)
		return
	state_time += delta
	_move_batter(real_dt)
	match state:
		State.WAIT:
			if role == Role.BAT and state_time > WAIT_TIME:
				_enter(State.WINDUP)
		State.WINDUP:
			if role == Role.PITCH:
				_update_meter()
			if state_time >= RELEASE_TIME:
				if role == Role.PITCH:
					_finalize_player_pitch()
				_release_pitch()
		State.IN_PLAY:
			_check_play_end()
		State.RESULT:
			if state_time > result_hold:
				_enter(State.WAIT)
	if pitcher_anim_t >= 0.0:
		pitcher_anim_t += delta
		_animate_pitcher(pitcher_anim_t)
	if role == Role.PITCH:
		_ai_batter()
		if autoplay:
			_autoplay_pitcher()
	elif autoplay:
		_autoplay()
	_simulate(delta)
	_update_visuals(delta, real_dt)
	_update_camera(delta, real_dt)


func _maybe_screenshot() -> void:
	if shot_path != "" and _shot_index < shot_times.size() and _shot_clock >= shot_times[_shot_index]:
		var path := shot_path.replace("#", str(_shot_index))
		get_viewport().get_texture().get_image().save_png(path)
		print("screenshot saved: ", path)
		_shot_index += 1


func _simulate(delta: float) -> void:
	sim_accum += delta
	var steps := 0
	while sim_accum >= SIM_DT and steps < MAX_SIM_STEPS:
		sim_accum -= SIM_DT
		steps += 1
		_sim_step(SIM_DT)
	if steps >= MAX_SIM_STEPS:
		sim_accum = 0.0


func _sim_step(h: float) -> void:
	bat.advance(h)
	if not ball_active:
		return
	var prev := ball.pos
	if state == State.PITCH:
		BallPhysics.integrate(ball, h)
		BallPhysics.ground(ball)
		if not made_contact and bat.can_hit():
			var forgive := float(DIFFICULTIES[difficulty]["ai_forgive" if role == Role.PITCH else "forgive"])
			var c := Contact.check(bat, ball.pos, forgive)
			if not c.is_empty():
				_on_contact(c)
				return
		var hands_z := BatModel.contact_z_for(_stance())
		if not passed_hands and prev.z < hands_z and ball.pos.z >= hands_z:
			passed_hands = true
			_note_miss_timing()
		if not crossed_plate and prev.z < 0.0 and ball.pos.z >= 0.0:
			crossed_plate = true
			var f := -prev.z / (ball.pos.z - prev.z)
			crossing = prev.lerp(ball.pos, f)
			_show_cross_marker()
		if ball.pos.z >= CATCHER_Z:
			_on_catcher()
	else:
		_step_in_play(h)


# ---------------------------------------------------------------- 投球

func _choose_pitch() -> void:
	pitch_key = PitchLibrary.random_key()
	pitch_def = PitchLibrary.PITCHES[pitch_key]
	var zone_prob := 0.6
	if balls == 3:
		zone_prob = 0.85
	elif strikes == 2 and balls < 2:
		zone_prob = 0.42
	if randf() < zone_prob:
		pitch_target = Vector2(randf_range(-0.19, 0.19), randf_range(ZONE_BOTTOM + 0.05, ZONE_TOP - 0.05))
	else:
		match randi() % 4:
			0: pitch_target = Vector2(randf_range(0.27, 0.42), randf_range(0.45, 1.0))
			1: pitch_target = Vector2(randf_range(-0.42, -0.27), randf_range(0.45, 1.0))
			2: pitch_target = Vector2(randf_range(-0.25, 0.25), randf_range(0.20, 0.42))
			_: pitch_target = Vector2(randf_range(-0.25, 0.25), randf_range(1.12, 1.28))
	if pitch_key in ["CU", "CH"]:
		pitch_target.y -= 0.08
	pitch_target += Vector2(randfn(0.0, 0.035), randfn(0.0, 0.035))
	pitch_mph = float(pitch_def["mph"]) * float(DIFFICULTIES[difficulty]["speed"]) * randf_range(0.985, 1.01)


func _release_pitch() -> void:
	var release := _release_point()
	var spin := PitchLibrary.spin_vector(pitch_def, pitcher_hand)
	var speed := pitch_mph / MPH
	var target := Vector3(pitch_target.x, pitch_target.y, 0.0)
	ball.pos = release
	ball.vel = BallPhysics.solve_launch(release, target, speed, spin)
	ball.spin = spin
	ball.on_ground = false
	ball_active = true
	predicted_cross = BallPhysics.simulate_to_plane(release, ball.vel, spin, _aim_plane_z())["pos"]
	var info := "%s　%d mph" % [pitch_def["name"], roundi(pitch_mph)]
	if role == Role.PITCH:
		info += "　" + _meter_verdict()
		_plan_ai_swing(release)
	hud.set_pitch_info(info, pitch_def["color"])
	stats["pitches"] += 1
	trail.clear()
	trail.width = 0.025
	trail.color = Color(1.0, 1.0, 1.0, 0.75)
	_enter(State.PITCH)


func _in_zone(p: Vector3) -> bool:
	var r := BallPhysics.RADIUS
	return absf(p.x) <= PLATE_HALF + r and p.y >= ZONE_BOTTOM - r and p.y <= ZONE_TOP + r


func _show_cross_marker() -> void:
	cross_marker.position = crossing
	var m: StandardMaterial3D = cross_marker.material_override
	m.albedo_color = Color(1.0, 0.85, 0.25, 0.95) if _in_zone(crossing) else Color(0.45, 0.75, 1.0, 0.95)
	cross_marker_time = 0.0
	cross_marker.visible = true


## 球通過擊球平面時記錄揮棒時機，揮空時告訴玩家差在哪裡。
func _note_miss_timing() -> void:
	if made_contact:
		return
	if not swung:
		miss_note = ""
		return
	var bat_ms := 0.0
	if bat.finished:
		miss_note = "太早出棒"
		return
	if bat.t < BatModel.BLEND_TIME:
		miss_note = "太晚出棒"
		return
	bat_ms = bat.theta() / bat.angular_speed * 1000.0
	var dy := (aim.y - ball.pos.y) * 100.0
	var parts: Array[String] = []
	if absf(bat_ms) > 25.0:
		parts.append("%s %d ms" % ["太晚" if bat_ms > 0 else "太早", absi(roundi(bat_ms))])
	if absf(dy) > 3.0:
		parts.append("揮棒位置偏%s %d cm" % ["高" if dy > 0 else "低", absi(roundi(dy))])
	miss_note = "、".join(parts)


func _on_catcher() -> void:
	ball_active = false
	sfx.play_mitt()
	var title := ""
	var color := Color.WHITE
	var sub := ""
	if swung:
		strikes += 1
		title = "揮棒落空"
		color = Color("f87171")
		sub = miss_note if role == Role.BAT else ""
	elif crossed_plate and _in_zone(crossing):
		strikes += 1
		title = "好球"
		color = Color("f87171")
	else:
		balls += 1
		title = "壞球"
		color = Color("93c5fd")
	result_hold = 1.3
	if title != "壞球":
		stats["strike_pitches"] += 1
	if strikes >= 3:
		title = "三振！"
		stats["k"] += 1
		_end_plate_appearance(true)
		result_hold = 2.0
		if role == Role.PITCH:
			sfx.cheer(0.6, 1.2)
			color = Color("fbbf24")
		else:
			sfx.groan()
	elif balls >= 4:
		title = "保送"
		color = Color("93c5fd")
		stats["bb"] += 1
		_end_plate_appearance(false)
		result_hold = 2.0
	hud.show_banner(title, color, sub, false)
	_log("%s %s %.0f mph → %s %s" % [pitch_key, "swing" if swung else "take", pitch_mph, title, sub])
	_refresh_hud()
	_enter(State.RESULT)


# ---------------------------------------------------------------- 打擊

func _try_swing() -> void:
	if swung or not (state == State.WINDUP or state == State.PITCH):
		return
	swung = true
	swing_time = clock
	bat.swing_scale = 1.0 if role == Role.PITCH else float(DIFFICULTIES[difficulty]["swing"])
	bat.start(aim, batter_side, _stance())
	sfx.play_whoosh()


func _on_contact(c: Dictionary) -> void:
	made_contact = true
	stats["strike_pitches"] += 1
	var res := Contact.resolve(bat, ball.vel, c)
	ball.vel = res["vel"]
	ball.spin = res["spin"]
	ball.on_ground = false
	hit = res
	var v: Vector3 = res["vel"]
	var ev := v.length()
	hit["ev"] = ev
	hit["la"] = rad_to_deg(asin(clampf(v.y / maxf(ev, 0.01), -1.0, 1.0)))
	hit["spray"] = rad_to_deg(atan2(v.x, -v.z))
	hit["timing_ms"] = float(res["theta"]) / bat.angular_speed * 1000.0
	var q: float = res["quality"]
	sfx.play_crack(q)
	if q > 0.3:
		_hitstop(0.035 + 0.075 * q)
	shake = 0.25 + 0.75 * q
	if q > 0.8 and ev > 42.0:
		hud.flash(0.25)
	landed = false
	fair_state = 0
	home_run = false
	hit_wall = false
	land_time = -1.0
	foul_time = -1.0
	hr_time = -1.0
	slowmo_used = false
	trail.clear()
	trail.width = 0.07
	trail.color = Color(1.0, 0.93, 0.55, 0.9)
	if absf(float(hit["spray"])) > 95.0:
		_set_foul()
	_enter(State.IN_PLAY)
	_update_hit_panel()
	_log("contact %s ev %.1f mph la %.1f spray %.1f q %.2f timing %+.0f ms" % [pitch_key, ev * MPH, hit["la"], hit["spray"], q, hit["timing_ms"]])


func _hitstop(duration: float) -> void:
	hitstop = true
	Engine.time_scale = 0.03
	get_tree().create_timer(duration, true, false, true).timeout.connect(func() -> void:
		hitstop = false
		Engine.time_scale = 0.35 if slowmo else 1.0)


func _set_time_scale(v: float) -> void:
	if not hitstop:
		Engine.time_scale = v


func _set_foul() -> void:
	if fair_state == 0:
		fair_state = -1
		foul_time = state_time


func _step_in_play(h: float) -> void:
	BallPhysics.integrate(ball, h)
	var horiz := Vector2(ball.pos.x, ball.pos.z)
	var dist := horiz.length()
	var spray := rad_to_deg(atan2(ball.pos.x, -ball.pos.z))
	var fair_angle := absf(spray) <= 45.0
	# 全壘打牆
	if not home_run and dist > 10.0:
		var wr := FieldBuilder.outer_wall_radius(spray)
		var wall_h := FieldBuilder.FENCE_HEIGHT if fair_angle else 1.2
		if dist >= wr:
			if ball.pos.y > wall_h and fair_angle and not landed and fair_state != -1:
				home_run = true
				fair_state = 1
				hr_time = state_time
				_on_home_run()
			elif ball.pos.y <= wall_h:
				var n := Vector3(ball.pos.x, 0.0, ball.pos.z).normalized()
				var vn := ball.vel.dot(n)
				if vn > 0.0:
					ball.vel -= n * vn * 1.45
					ball.vel *= 0.6
					ball.pos -= n * (dist - wr + 0.05)
					ball.on_ground = false
					hit_wall = true
					sfx.play_thud()
					if fair_state == 0:
						fair_state = 1 if fair_angle else -1
	# 慢動作：可能飛出全壘打牆的球
	if not slowmo_used and not landed and not home_run and fair_angle and fair_state != -1:
		var wr2 := FieldBuilder.wall_radius(spray)
		var outward := Vector2(ball.vel.x, ball.vel.z).dot(horiz.normalized())
		if dist > wr2 - 14.0 and outward > 0.0 and ball.pos.y > FieldBuilder.FENCE_HEIGHT + 0.5:
			slowmo = true
			slowmo_used = true
			_set_time_scale(0.35)
	var bounced := BallPhysics.ground(ball)
	if bounced:
		if not landed:
			landed = true
			landing = ball.pos
			land_time = state_time
			if slowmo:
				_end_slowmo()
			if fair_state == 0 and dist > FieldBuilder.BASE_DIST:
				if fair_angle:
					fair_state = 1
				else:
					_set_foul()
		if dist > 15.0:
			sfx.play_thud()
	if fair_state == 0:
		if ball.pos.z > 0.6 and ball.vel.z > 0.0:
			_set_foul()
		elif landed and (dist > FieldBuilder.BASE_DIST or ball.vel.length() < 0.3):
			if fair_angle:
				fair_state = 1
			else:
				_set_foul()


func _end_slowmo() -> void:
	slowmo = false
	_set_time_scale(1.0)


func _on_home_run() -> void:
	if role == Role.BAT:
		sfx.cheer(1.0, 2.5)
	else:
		sfx.groan()
	hud.flash(0.35)
	get_tree().create_timer(0.5, true, false, true).timeout.connect(_end_slowmo)


func _check_play_end() -> void:
	var stopped := ball.on_ground and ball.vel.length() < 0.05
	if home_run and state_time - hr_time > 2.6:
		_finish_play()
	elif fair_state == -1 and state_time - foul_time > 1.1:
		_finish_play()
	elif fair_state == 1 and not home_run and landed and (state_time - land_time > 1.6 or stopped):
		_finish_play()
	elif state_time > 9.0:
		if fair_state == 0:
			fair_state = 1 if absf(float(hit["spray"])) <= 45.0 else -1
		_finish_play()


## 尚未加入守備，所以用擊球初速、仰角與落點估算結果。
func _estimate_outcome() -> Array:
	var ev: float = hit["ev"]
	var la: float = hit["la"]
	var carry := Vector2(landing.x, landing.z).length() if landed else Vector2(ball.pos.x, ball.pos.z).length()
	if la < -12.0:
		return ["安打", true] if ev >= 44.5 else ["滾地球出局", false]   # 往下砸的彈跳球，大多被處理掉
	if la < 10.0:
		return ["安打", true] if ev >= 40.0 else ["滾地球出局", false]
	if la < 25.0:
		if ev >= 38.0:
			return ["二壘安打", true] if carry >= 85.0 or hit_wall else ["安打", true]
		if ev >= 30.0 and carry > 28.0 and carry < 70.0:
			return ["安打", true]
		return ["平飛球出局", false]
	if la < 50.0:
		if hit_wall:
			return ["二壘安打", true]
		if carry > 45.0 and carry < 68.0 and la < 35.0:
			return ["德州安打", true]
		return ["飛球出局", false]
	return ["內野高飛出局", false]


func _finish_play() -> void:
	_end_slowmo()
	var title := ""
	var color := Color.WHITE
	var big := false
	if home_run:
		title = "全壘打！"
		color = Color("fbbf24")
		big = true
		stats["hr"] += 1
		stats["hits"] += 1
		_end_plate_appearance(true)
	elif fair_state == -1:
		title = "界外球"
		color = Color("fde68a")
		if strikes < 2:
			strikes += 1
	else:
		var o := _estimate_outcome()
		title = o[0]
		if o[1]:
			color = Color("86efac")
			stats["hits"] += 1
			if role == Role.BAT:
				sfx.cheer(0.55, 1.0)
		else:
			color = Color("e5e7eb")
		_end_plate_appearance(true)
	if fair_state != -1:
		stats["ev_sum"] += float(hit["ev"]) * MPH
		stats["ev_n"] += 1
	var sub := "（尚未加入守備，依擊球數據估算）" if not home_run and fair_state == 1 else ""
	hud.show_banner(title, color, sub, big)
	_update_hit_panel()
	_log("result: %s" % title)
	_refresh_hud()
	result_hold = 3.0 if home_run else 2.2
	_enter(State.RESULT)


func _end_plate_appearance(at_bat: bool) -> void:
	stats["pa"] += 1
	if at_bat:
		stats["ab"] += 1
	balls = 0
	strikes = 0


func _update_hit_panel() -> void:
	if hit.is_empty():
		return
	var ev: float = hit["ev"]
	var la: float = hit["la"]
	var spray: float = hit["spray"]
	var dist := Vector2(landing.x, landing.z).length() if landed else Vector2(ball.pos.x, ball.pos.z).length()
	var field := "中外野"
	var field_spray := spray
	if field_spray < -15.0:
		field = "左外野"
	elif field_spray > 15.0:
		field = "右外野"
	var timing_ms: float = hit["timing_ms"]
	var timing := "準時"
	if timing_ms > 18.0:
		timing = "偏晚 %d ms" % roundi(timing_ms)
	elif timing_ms < -18.0:
		timing = "偏早 %d ms" % roundi(-timing_ms)
	var s: float = hit["s"]
	var spot := "甜蜜點"
	if s < 0.55:
		spot = "棒身內側（被塞到）"
	elif s > 0.74:
		spot = "棒頭"
	var rho: float = hit["rho"]
	var vert := "球心略下（理想）"
	if rho < 0.0:
		vert = "球的上半部"
	elif rho > 0.5:
		vert = "球的下緣"
	hud.show_hit_info("擊球初速　%.1f mph\n仰角　　　%d°\n方向　　　%s\n距離　　　%d ft\n時機　　　%s\n擊球點　　%s\n擊中位置　%s" % [ev * MPH, roundi(la), field, roundi(dist * FT), timing, spot, vert])


# ---------------------------------------------------------------- 狀態

func _enter(s: int) -> void:
	state = s
	state_time = 0.0
	match s:
		State.WAIT:
			_end_slowmo()
			ball_active = false
			made_contact = false
			swung = false
			passed_hands = false
			crossed_plate = false
			miss_note = ""
			hit = {}
			bat.reset()
			cam_follow = false
			trail.clear()
			hud.hide_hit_info()
			hud.set_pitch_info("", Color.WHITE)
			pitcher_anim_t = -1.0
			_animate_pitcher(0.0)
			meter_value = 0.0
			meter_locked = -1.0
			ai_plan = {}
			if role == Role.PITCH:
				hud.set_pitch_info(_pitch_prompt(), Color.WHITE)
		State.WINDUP:
			if role == Role.PITCH:
				pitch_key = PITCH_KEYS[sel_pitch]
				pitch_def = PitchLibrary.PITCHES[pitch_key]
				hud.set_pitch_info("時機條跑到綠色區時再點一下出手！", Color.WHITE)
			else:
				_choose_pitch()
			pitcher_anim_t = 0.0
		State.IN_PLAY:
			cam_follow = true


func _reset_stats() -> void:
	stats = {"pa": 0, "ab": 0, "hits": 0, "hr": 0, "k": 0, "bb": 0, "ev_sum": 0.0, "ev_n": 0, "pitches": 0, "strike_pitches": 0}
	last_pitch_mph = 0.0
	balls = 0
	strikes = 0


func _refresh_hud() -> void:
	if hud == null:
		return
	hud.set_count(balls, strikes)
	hud.set_stats(stats, role == Role.PITCH)
	hud.set_role(role == Role.PITCH)
	if menu:
		menu.sync({"role": role, "difficulty": difficulty, "batter_side": batter_side, "pitcher_hand": pitcher_hand, "hint": show_hint})
	if role == Role.PITCH:
		hud.set_settings("投球模式　難度：%s\n你是%s　對 %s打者" % [DIFFICULTIES[difficulty]["name"], "右投" if pitcher_hand > 0 else "左投", "右打" if batter_side > 0 else "左打"])
		var items: Array = []
		for k in PITCH_KEYS:
			items.append(PitchLibrary.PITCHES[k])
		hud.set_pitch_menu(items, sel_pitch)
	else:
		hud.set_settings("難度：%s　%s　對 %s\n站位：%s\n進壘點提示：%s" % [DIFFICULTIES[difficulty]["name"], "右打" if batter_side > 0 else "左打", "右投" if pitcher_hand > 0 else "左投", _stance_text(), "開" if show_hint else "關"])


# ---------------------------------------------------------------- 輸入

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mode == Mode.PLAY:
			_pause()
		elif mode == Mode.PAUSED:
			_resume()
		return
	if mode != Mode.PLAY:
		return
	if role == Role.PITCH:
		_pitch_input(event)
		return
	if event is InputEventMouseMotion:
		mouse_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_pos = event.position
		_update_aim()
		_try_swing()
	elif event is InputEventKey and event.pressed and not event.echo:
		var between := state == State.WAIT or state == State.RESULT
		match event.keycode:
			KEY_SPACE:
				_try_swing()
			KEY_1, KEY_2, KEY_3:
				difficulty = event.keycode - KEY_1
			KEY_B:
				if between:
					batter_side = -batter_side
			KEY_P:
				if between:
					pitcher_hand = -pitcher_hand
					_animate_pitcher(0.0)
			KEY_H:
				show_hint = not show_hint
			KEY_Z:
				show_zone = not show_zone
			KEY_R:
				_reset_stats()
			KEY_X:
				if between:
					stance = Vector2.ZERO
		_refresh_hud()


# ---------------------------------------------------------------- 站位

## 目前生效的打者站位。投球模式的 AI 打者固定站在預設位置。
func _stance() -> Vector2:
	return stance if role == Role.BAT else Vector2.ZERO


## 瞄準框所在的平面（z）：跟著擊球點前後移動，站在預設位置時是本壘板平面。
func _aim_plane_z() -> float:
	return _stance().y


## 兩球之間按住 WASD / 方向鍵在打擊區內移動。投手開始投球動作後就不能再動。
func _move_batter(dt: float) -> void:
	if role != Role.BAT or not (state == State.WAIT or state == State.RESULT) or cam_follow:
		return
	var screen := Vector2.ZERO   # x = 畫面右，y = 往投手方向
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		screen.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		screen.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		screen.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		screen.y -= 1.0
	if screen == Vector2.ZERO:
		return
	# 鏡頭在打者後方看向投手，畫面右 = 世界 +x。右打者往 +x 是靠近本壘板（站位 x 變小）。
	var step := screen.normalized() * STANCE_SPEED * dt
	var next := stance + Vector2(-float(batter_side) * step.x, -step.y)
	next = next.clamp(STANCE_MIN, STANCE_MAX)
	if next != stance:
		stance = next
		_refresh_hud()


func _stance_text() -> String:
	var parts: Array[String] = []
	var cx := roundi(stance.x * 100.0)
	var cy := roundi(stance.y * 100.0)
	if cx != 0:
		parts.append("%s本壘板 %d cm" % ["靠近" if cx < 0 else "遠離", absi(cx)])
	if cy != 0:
		parts.append("往%s %d cm" % ["前" if cy < 0 else "後", absi(cy)])
	return "預設" if parts.is_empty() else "、".join(parts)


func _update_aim() -> void:
	if role == Role.PITCH:
		return
	if cam_follow or mouse_pos.x < 0.0:
		return
	if bat.active or bat.finished:
		return    # 揮棒後瞄準點鎖定
	var o := cam.project_ray_origin(mouse_pos)
	var d := cam.project_ray_normal(mouse_pos)
	if absf(d.z) < 0.0001:
		return
	var pz := _aim_plane_z()
	var t := (pz - o.z) / d.z
	var p := o + d * t
	aim = Vector3(clampf(p.x, -0.65, 0.65), clampf(p.y, 0.25, 1.45), pz)


func _autoplay() -> void:
	if state != State.PITCH or swung or not ball_active:
		return
	if ball.vel.z <= 0.0:
		return
	var time_to := (BatModel.contact_z_for(_stance()) - ball.pos.z) / ball.vel.z
	var sc := float(DIFFICULTIES[difficulty]["swing"])
	var need := BatModel.BLEND_TIME + (BatModel.TIME_TO_CONTACT - BatModel.BLEND_TIME) / sc
	if time_to <= need + randf_range(-0.03, 0.03):
		aim = Vector3(predicted_cross.x + randfn(0.0, 0.05), predicted_cross.y + randfn(0.0, 0.03), _aim_plane_z())
		if absf(predicted_cross.x) < 0.45 and predicted_cross.y > 0.35 and predicted_cross.y < 1.25:
			_try_swing()


func _log(msg: String) -> void:
	if autoplay:
		print(msg)


# ---------------------------------------------------------------- 投球模式

func _pitch_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		_update_pitch_aim()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				mouse_pos = event.position
				_update_pitch_aim()
				_pitch_button()
			MOUSE_BUTTON_WHEEL_UP:
				_select_pitch(sel_pitch - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_select_pitch(sel_pitch + 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var between := state == State.WAIT or state == State.RESULT
		match event.keycode:
			KEY_SPACE:
				_pitch_button()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				_select_pitch(event.keycode - KEY_1)
			KEY_Q:
				_select_pitch(sel_pitch - 1)
			KEY_E:
				_select_pitch(sel_pitch + 1)
			KEY_B:
				if between:
					batter_side = -batter_side
			KEY_P:
				if between:
					pitcher_hand = -pitcher_hand
					_animate_pitcher(0.0)
			KEY_Z:
				show_zone = not show_zone
			KEY_R:
				_reset_stats()
		_refresh_hud()


func _select_pitch(i: int) -> void:
	if state == State.WINDUP or state == State.PITCH:
		return    # 已經開始投了，不能換球種
	sel_pitch = wrapi(i, 0, PITCH_KEYS.size())
	_refresh_hud()


## 一個按鍵兩段操作：第一下開始投球動作，第二下在時機條上決定出手點。
func _pitch_button() -> void:
	if state == State.WAIT and state_time > 0.25:
		_enter(State.WINDUP)
	elif state == State.WINDUP and meter_locked < 0.0:
		meter_locked = meter_value
		sfx.play_whoosh()


func _update_pitch_aim() -> void:
	if state != State.WAIT or mouse_pos.x < 0.0:
		return    # 開始投球動作之後瞄準點就固定了
	var o := cam.project_ray_origin(mouse_pos)
	var d := cam.project_ray_normal(mouse_pos)
	if absf(d.z) < 0.0001:
		return
	var p := o + d * (-o.z / d.z)
	pitch_aim = Vector2(clampf(p.x, -0.6, 0.6), clampf(p.y, 0.15, 1.45))


func _update_meter() -> void:
	meter_value = state_time / METER_TIME
	if meter_locked < 0.0 and meter_value >= 1.0:
		meter_locked = 1.0    # 沒按就自動出手：時機最差


func _meter_quality(v: float) -> float:
	return clampf(1.0 - absf(v - METER_SWEET) / 0.24, 0.0, 1.0)


func _meter_verdict() -> String:
	if meter_quality >= 0.88:
		return "完美！"
	if meter_quality >= 0.6:
		return "不錯"
	if meter_quality >= 0.3:
		return "有點失投"
	return "失投！"


## 依出手時機決定球速與控球誤差，然後交給一般的投球流程。
func _finalize_player_pitch() -> void:
	if meter_locked < 0.0:
		meter_locked = meter_value
	meter_quality = _meter_quality(meter_locked)
	var q := meter_quality
	pitch_mph = float(pitch_def["mph"]) * (0.92 + 0.08 * q) * randf_range(0.995, 1.005)
	var sd := 0.018 + 0.11 * pow(1.0 - q, 1.5)
	if pitch_key != "FF":
		sd += 0.008    # 變化球比較難控
	pitch_target = pitch_aim + Vector2(randfn(0.0, sd), randfn(0.0, sd))


## AI 打者在出手瞬間「看」這一球：決定要不要揮、揮的時機和位置。
## 它以為每一球都是速球的軌跡和上一球的速度，所以變化球的位移和速差會騙到它。
func _plan_ai_swing(release: Vector3) -> void:
	var d: Dictionary = DIFFICULTIES[difficulty]
	var cross := predicted_cross
	var ff_spin := PitchLibrary.spin_vector(PitchLibrary.PITCHES["FF"], pitcher_hand)
	var looks_like: Vector3 = BallPhysics.simulate_to_plane(release, ball.vel, ff_spin, 0.0)["pos"]
	var r := BallPhysics.RADIUS
	var out_x := maxf(0.0, absf(cross.x) - PLATE_HALF - r)
	var out_y := maxf(0.0, maxf(ZONE_BOTTOM - r - cross.y, cross.y - ZONE_TOP - r))
	var out := Vector2(out_x, out_y).length()
	var p := 0.0
	if out == 0.0:
		var heart := absf(cross.x) < 0.13 and absf(cross.y - 0.78) < 0.17
		p = 0.82 if heart else 0.64
		if strikes == 2:
			p = 0.92
		elif balls == 3:
			p -= 0.2
		elif balls == 0 and strikes == 0:
			p -= 0.12
	else:
		p = 0.26 * exp(-out / 0.09) * float(d["ai_chase"])
		if pitch_key != "FF" and _in_zone(looks_like):
			p += 0.2 * float(d["ai_chase"])    # 看起來像好球，最後才跑出去
		if strikes == 2:
			p *= 1.5
		if balls == 3:
			p *= 0.5
	var swing := randf() < clampf(p, 0.0, 0.97)
	# 時機：用上一球的速度去「等」這一球，速差越大越容易太早或太晚
	var expect_mph := 92.0 if last_pitch_mph <= 0.0 else lerpf(92.0, last_pitch_mph, 0.6)
	var flight: float = BallPhysics.simulate_to_plane(release, ball.vel, ball.spin, BatModel.HANDS_Z)["t"]
	var fooled_s := (flight - flight * pitch_mph / expect_mph) * 0.55
	var early := fooled_s + randfn(0.0, float(d["ai_timing"]))
	# 位置：把變化球看成速球的軌跡，差多少就被騙多少
	var fool := randf_range(0.2, 1.0) * float(d["ai_fool"])
	var guess := cross.lerp(looks_like, fool)
	var noise := float(d["ai_aim"])
	ai_plan = {
		"swing": swing,
		"early": early,
		"aim": Vector3(guess.x + randfn(0.0, noise), guess.y + randfn(0.0, noise * 0.7), 0.0),
	}
	last_pitch_mph = pitch_mph
	_log("ai %s cross (%.2f, %.2f) out %.2f p %.2f swing %s early %+.0f ms q %.2f" % [pitch_key, cross.x, cross.y, out, p, swing, early * 1000.0, meter_quality])


func _ai_batter() -> void:
	if ai_plan.is_empty() or not ai_plan["swing"] or state != State.PITCH or swung or not ball_active:
		return
	if ball.vel.z <= 0.0:
		return
	var time_to := (BatModel.HANDS_Z - ball.pos.z) / ball.vel.z
	var need := BatModel.TIME_TO_CONTACT
	if time_to <= need + float(ai_plan["early"]):
		aim = ai_plan["aim"]
		_try_swing()


## 自動測試：隨機選球種、瞄準、抓時機。
func _autoplay_pitcher() -> void:
	if state == State.WAIT and state_time > 0.6:
		sel_pitch = randi() % PITCH_KEYS.size()
		if randf() < 0.65:
			pitch_aim = Vector2(randf_range(-0.2, 0.2), randf_range(0.5, 1.05))
		else:
			pitch_aim = Vector2(randf_range(-0.38, 0.38), randf_range(0.3, 1.25))
		_auto_press = METER_SWEET + randfn(0.0, 0.08)
		_refresh_hud()
		_enter(State.WINDUP)
	elif state == State.WINDUP and meter_locked < 0.0 and meter_value >= _auto_press:
		meter_locked = meter_value


func _update_pitch_overlay(r) -> void:
	r.hint_visible = false
	r.zone_visible = show_zone and not cam_follow
	var z0 := cam.unproject_position(Vector3(-PLATE_HALF, ZONE_TOP, 0.0))
	var z1 := cam.unproject_position(Vector3(PLATE_HALF, ZONE_BOTTOM, 0.0))
	r.zone_rect = Rect2(z0, z1 - z0).abs()
	r.reticle_visible = state == State.WAIT or state == State.WINDUP
	r.locked = state == State.WINDUP
	# 瞄準圈的大小約等於完美出手時的控球誤差範圍
	var c := Vector3(pitch_aim.x, pitch_aim.y, 0.0)
	var a := cam.unproject_position(c + Vector3(-0.07, 0.07, 0))
	var b := cam.unproject_position(c + Vector3(0.07, -0.07, 0))
	r.rect = Rect2(a, b - a).abs()
	r.queue_redraw()
	hud.set_meter(state == State.WINDUP, meter_value, meter_locked, METER_SWEET)
	hud.set_pitch_menu_visible(state == State.WAIT or state == State.WINDUP)


# ---------------------------------------------------------------- 畫面更新

func _update_visuals(delta: float, real_dt: float) -> void:
	_update_aim()
	# 球
	var show_ball := ball_active or state == State.IN_PLAY or (state == State.RESULT and made_contact)
	ball_mesh.visible = show_ball
	ball_shadow.visible = show_ball
	if state == State.WINDUP:
		# 出手前球握在投手手上
		ball_mesh.visible = true
		ball_mesh.position = _pitcher_ball_hand()
		ball_mesh.scale = Vector3.ONE
	if show_ball:
		ball_mesh.position = ball.pos
		# 球離鏡頭很遠時放大，維持最小的可見尺寸
		ball_mesh.scale = Vector3.ONE * maxf(1.0, cam.global_position.distance_to(ball.pos) * 0.045)
		ball_shadow.position = Vector3(ball.pos.x, 0.03, ball.pos.z)
		var hgt := ball.pos.y
		ball_shadow.scale = Vector3.ONE * (1.0 + hgt * 0.03)
		var sm: StandardMaterial3D = ball_shadow.material_override
		sm.albedo_color.a = clampf(0.5 - hgt * 0.012, 0.08, 0.5)
		trail.add_point(ball.pos)
	trail.rebuild(cam)
	# 本壘板上的通過點標記
	if cross_marker.visible:
		cross_marker_time += real_dt
		var m: StandardMaterial3D = cross_marker.material_override
		m.albedo_color.a = clampf(1.6 - cross_marker_time, 0.0, 0.95)
		if cross_marker_time > 1.6:
			cross_marker.visible = false
	zone_frame.visible = show_zone and not cam_follow and role == Role.BAT
	# 打者與球棒
	_update_batter()
	# 瞄準框
	var r := hud.reticle
	r.zone_visible = false
	if role == Role.PITCH:
		_update_pitch_overlay(r)
		if state == State.IN_PLAY:
			_update_hit_panel()
		return
	r.reticle_visible = not cam_follow
	r.locked = bat.active or bat.finished
	var half_h := (BallPhysics.RADIUS + BatModel.BARREL_RADIUS) * float(DIFFICULTIES[difficulty]["forgive"])
	var a := cam.unproject_position(aim + Vector3(-0.11, half_h, 0))
	var b := cam.unproject_position(aim + Vector3(0.11, -half_h, 0))
	r.rect = Rect2(a, b - a).abs()
	r.hint_visible = show_hint and state == State.PITCH and not cam_follow
	r.hint_pos = cam.unproject_position(predicted_cross)
	r.queue_redraw()
	if state == State.IN_PLAY:
		_update_hit_panel()


func _update_batter() -> void:
	var side := float(batter_side)
	var st := _stance()
	var body_x := BatModel.body_x_for(batter_side, st)
	var dz := st.y
	batter_char.position = Vector3(body_x, 0.0, 0.05 + dz)
	batter_char.rotation.y = -side * PI * 0.5
	batter_char.set_flap_side(batter_side > 0)

	# 預備動作跟著投手的抬腿
	var load := 0.0
	if pitcher_anim_t >= 0.0:
		load = smoothstep(0.3, 0.8, pitcher_anim_t) * (1.0 - smoothstep(1.4, 1.9, pitcher_anim_t))
	var swinging := bat.active or bat.finished
	var progress := 0.0
	if swinging:
		progress = clampf((BatModel.THETA_START - bat.theta()) / (BatModel.THETA_START - BatModel.THETA_END), 0.0, 1.0)

	# 球棒的目標位置：預備姿勢、揮棒（直接用物理模型）、收棒（繞到肩後）
	var rest_hands := Vector3(body_x + side * 0.2, 1.3, 0.22 + dz) + Vector3(0, 0.03, 0.06) * load
	var rest_dir := Vector3(-side * 0.32, 0.9, 0.42).normalized()
	rest_dir = rest_dir.rotated(Vector3.RIGHT, sin(clock * 2.6) * 0.05 * (1.0 - load)).normalized()
	var hands := rest_hands
	var dir := rest_dir
	if swinging:
		var th := bat.theta()
		if bat.t < BatModel.BLEND_TIME:
			var f := bat.t / BatModel.BLEND_TIME
			hands = rest_hands.lerp(bat.hands, f)
			dir = rest_dir.slerp(bat.dir_at(BatModel.THETA_START), f)
		else:
			hands = bat.hands
			dir = bat.dir_at(th)
			var w := smoothstep(-0.9, BatModel.THETA_END, th)
			if w > 0.0:
				var wrap_hands := Vector3(body_x + side * 0.05, 1.5, -0.18 + dz)
				var wrap_dir := Vector3(-side * 0.35, -0.5, 0.8).normalized()
				hands = hands.lerp(wrap_hands, w)
				dir = dir.slerp(wrap_dir, w)
		vis_hands = hands
		vis_dir = dir
	else:
		var k := 1.0 - exp(-7.0 * get_process_delta_time())
		vis_hands = vis_hands.lerp(hands, k)
		vis_dir = vis_dir.slerp(dir, k).normalized()
	bat_node.global_transform = _bat_transform(vis_hands, vis_dir)

	var body_swing := clampf(progress / 0.42, 0.0, 1.0)
	body_swing = body_swing * body_swing * (3.0 - 2.0 * body_swing)
	var follow := clampf((progress - 0.42) / 0.5, 0.0, 1.0)
	var grip_b := batter_char.to_local(vis_hands)
	var grip_t := batter_char.to_local(vis_hands + vis_dir * 0.1)
	batter_char.apply_pose(Poses.batter(side, load, body_swing, follow, grip_b, grip_t, clock))


func _bat_transform(hands: Vector3, dir: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), hands)


func _animate_pitcher(t: float) -> void:
	if pitcher_char == null:
		return
	var rel := pitcher_char.to_local(_release_point())
	pitcher_char.apply_pose(Poses.pitcher(t, float(pitcher_hand), rel))


func _pitcher_ball_hand() -> Vector3:
	return pitcher_char.hand_pos["r" if pitcher_hand > 0 else "l"]



func _update_camera(delta: float, real_dt: float) -> void:
	var mirror := Vector3(float(batter_side), 1.0, 1.0)
	var desired_pos := _bat_cam_pos() * mirror
	var desired_look := _bat_cam_look() * mirror
	var desired_fov := _bat_cam_fov()
	var speed := 3.0
	if mode == Mode.MENU:
		# 選單背景：鏡頭慢慢繞著球場轉
		var a := clock * 0.06
		desired_pos = Vector3(sin(a) * 38.0, 11.0 + sin(clock * 0.11) * 2.0, -22.0 + cos(a) * 38.0)
		desired_look = Vector3(0.0, 1.0, -12.0)
		desired_fov = 50.0
		speed = 1.5
	elif role == Role.PITCH and not cam_follow:
		desired_pos = PITCH_CAM_POS * Vector3(float(pitcher_hand), 1.0, 1.0)
		desired_look = PITCH_CAM_LOOK
		desired_fov = _pitch_cam_fov()
	elif cam_follow:
		var horiz := Vector3(ball.pos.x, 0.0, ball.pos.z)
		var dist := horiz.length()
		desired_pos = Vector3(0.0, 3.2, 8.0) + horiz * 0.18 + Vector3(0.0, ball.pos.y * 0.3 + dist * 0.06, 0.0)
		desired_look = ball.pos
		desired_fov = clampf(55.0 - dist * 0.22, 30.0, 55.0)
		speed = 2.0
	var k := 1.0 - exp(-speed * delta)
	cam.position = cam.position.lerp(desired_pos, k)
	cam_look = cam_look.lerp(desired_look, 1.0 - exp(-(10.0 if cam_follow else speed) * delta))
	cam.look_at(cam_look)
	cam.fov = lerpf(cam.fov, desired_fov, k)
	if not debug_cam.is_empty():
		cam.position = debug_cam[0]
		cam.look_at(debug_cam[1])
		cam.fov = debug_cam[2]
	# 擊球震動（用真實時間衰減，hit-stop 期間也會震）
	shake = maxf(0.0, shake - real_dt * 2.5)
	var amp := shake * shake * 0.06
	cam.h_offset = randf_range(-1.0, 1.0) * amp
	cam.v_offset = randf_range(-1.0, 1.0) * amp
