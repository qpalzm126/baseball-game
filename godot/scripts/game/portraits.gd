extends Node
## 球員卡上的 3D 球員照：用一個小的離屏畫面輪流拍，每張卡只拍一次，之後都用存下來的貼圖。
## 從正面拍，看得到臉。臉是遊戲自己的動漫造型（player_look.gd 依卡片決定），不描繪任何真人的長相。

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const BatMesh := preload("res://scripts/game/bat_mesh.gd")
const BatterMotion := preload("res://scripts/game/batter_motion.gd")
const CardRules := preload("res://scripts/cards/card_rules.gd")
const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const SIZE := Vector2i(456, 420)

const DISTANCE := 3.0         # 鏡頭離臉多遠（公尺）
const FRAME := 0.78           # 畫面涵蓋的高度（公尺）

signal ready_for(id: String)

static var _self: Node
static var _photos := {}

var _queue: Array[Dictionary] = []
var _view: SubViewport
var _cam: Camera3D
var _stage: Node3D
var _busy := false
var _stale := {}           # 拍到一半卡片改了：這張不要存


## 這張卡的照片；還沒拍好就回傳 null 並排隊，拍好時發出 ready_for。
static func photo(card: Dictionary) -> Texture2D:
	var id: String = card["id"]
	if card.has("picture"):          # 玩家匯入的圖片直接當卡面
		if not _photos.has(id):
			var art := Image.load_from_file(card["picture"]) if FileAccess.file_exists(card["picture"]) else null
			if art == null or art.is_empty():
				return null
			art.generate_mipmaps()
			_photos[id] = ImageTexture.create_from_image(art)
		return _photos[id]
	if _photos.has(id):
		return _photos[id]
	var s := studio()
	if s and not s._queue.any(func(c: Dictionary) -> bool: return c["id"] == id):
		s._queue.append(card)
	return null


## 換了圖片或造型之後重拍。
static func forget(id: String) -> void:
	_photos.erase(id)
	if is_instance_valid(_self):
		_self._stale[id] = true
		_self._queue = _self._queue.filter(func(c: Dictionary) -> bool: return c["id"] != id)


## 直接指定這張卡的照片（匯入畫面的預覽）。
static func put(id: String, photo_texture: Texture2D) -> void:
	_photos[id] = photo_texture


static func studio() -> Node:
	if not is_instance_valid(_self):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or DisplayServer.get_name() == "headless":
			return null
		_self = (load("res://scripts/game/portraits.gd") as GDScript).new()
		tree.root.add_child.call_deferred(_self)
	return _self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = SubViewport.new()
	_view.size = SIZE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.92, 1.0)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	for l: Array in [[Vector3(-32, 28, 0), 0.72, Color(1.0, 0.95, 0.88)], [Vector3(-10, -150, 0), 0.6, Color(0.7, 0.82, 1.0)]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.light_color = l[2]
		_view.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 24.0
	_view.add_child(_cam)


func _process(_delta: float) -> void:
	if not _busy and not _queue.is_empty():
		_shoot(_queue.pop_front())


func _shoot(card: Dictionary) -> void:
	_busy = true
	_stale.erase(card["id"])
	if _stage:
		_stage.queue_free()
	_stage = Node3D.new()
	_view.add_child(_stage)
	var league: Color = CardRules.Data.LEAGUES[card["league"]]["color"]
	var dark := league.darkened(0.35)
	var batter := CardRules.is_batter(card)
	var c := Character.new()
	_stage.add_child(c)
	c.card = card
	c.fine = true
	c.setup("batter" if batter else "pitcher", {
		"word": 0, "pinstripe": CardRules.rarity_of(card) == "SSR", "jersey": Color(0.95, 0.96, 0.97), "pants": Color(0.93, 0.94, 0.95),
		"socks": dark, "trim": dark, "shoe": Color(0.08, 0.08, 0.1), "hat": dark, "gloves": league,
	}, str(card["no"]))
	# 燈光照著 +Z 那一側，人物轉過來面向鏡頭
	_stage.rotation.y = PI
	c.blinks = false
	c.set_mood(c.card_mood())
	var side := (-1.0 if int(card["side"]) == -1 else 1.0) if batter else float(card["hand"])
	var from := (Vector3(side * 2.5, 0.02, 2.1) if batter else Vector3(side * 0.75, 0.06, 3.2)).normalized() * DISTANCE
	c.watch = Vector3(0, 1.6, 0) + from
	if batter:
		var hold := BatterMotion.ready(side, 0.25, 0.0)
		c.set_flap_side(side > 0)
		c.apply_pose(BatterMotion.pose(side, 0.25, [0.0, 0.0], hold, 0.0, c.style()))
		var bat := BatMesh.build()
		c.add_child(bat)
		bat.transform = BatMesh.aim(hold[0], hold[1])
	else:
		c.apply_pose(Poses.pitcher_card(side, int(card["no"]) % 2))
	c.cut_pose()
	if not batter:
		var ball := MeshInstance3D.new()
		var round_mesh := SphereMesh.new()
		round_mesh.radius = BallPhysics.RADIUS
		round_mesh.height = round_mesh.radius * 2.0
		ball.mesh = round_mesh
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://shaders/baseball.gdshader")
		ball.material_override = skin
		_stage.add_child(ball)
		ball.global_position = c.ball_pos["r" if side > 0 else "l"]
		ball.rotation = Vector3(0.5, 0.9 * side, 0.3)
	# 每張卡的臉都在同一個位置、一樣大
	var look := c.head_at() + Vector3(0, -0.09, 0)
	_cam.look_at_from_position(look + from, look)
	_cam.fov = rad_to_deg(2.0 * atan(FRAME * 0.5 / DISTANCE))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	if img and not img.is_empty() and not _stale.has(card["id"]):
		img.generate_mipmaps()
		_photos[card["id"]] = ImageTexture.create_from_image(img)
		ready_for.emit(card["id"])
	_stage.queue_free()
	_stage = null
	_busy = false
