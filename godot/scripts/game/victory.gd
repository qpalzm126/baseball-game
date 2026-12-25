extends Node3D
## 贏球慶祝：全隊衝到投手丘前面圍成一圈又跳又叫，天上灑彩帶。
## 比賽結束畫面的背景就是這一幕，開始下一場或回到標題時收掉。

const Squad := preload("res://scripts/game/squad.gd")
const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")

const CENTER := Vector3(0.0, 0.0, -10.5)
const DUGOUT := Vector3(19.0, 0.0, -1.0)
const SPEED := 6.8
const SHOW_TIME := 3.6     # 成績單蓋上來之前先看幾秒慶祝
const COLORS := [Color("fbbf24"), Color("f8fafc"), Color("60a5fa"), Color("f87171"), Color("86efac")]

var active := false

var _squad: Squad
var _men: Array[Character] = []
var _spots: Array[Vector3] = []
var _arrived: Array[float] = []
var _clock := 0.0
var _confetti: CPUParticles3D


## team 是贏的那隊；was_fielding 代表最後一球時他們在場上守備，否則從休息區衝出來。
func start(squad: Squad, team: int, was_fielding: bool) -> void:
	active = true
	_squad = squad
	_clock = 0.0
	var from := squad.positions()
	from[PlaySim.P] = Vector3(0.0, 0.0, Squad.RUBBER_Z + 1.2)
	from[PlaySim.C] = Squad.CATCHER_POS
	squad.set_teams(team, 1 - team)
	squad.batter().visible = false
	_men.assign(squad.teams[team]["fielders"])
	_men.append(squad.teams[team]["batter"])
	_men[-1].visible = true
	_spots.clear()
	_arrived.clear()
	for i in _men.size():
		var c := _men[i]
		var inner := i == PlaySim.P or i == PlaySim.C or i == PlaySim.B1
		var a := TAU * (float(i) / 3.0 if inner else float(i) / 7.0) + 0.35 * (i % 2)
		_spots.append(CENTER + Vector3(sin(a), 0.0, cos(a)) * (0.75 if inner else 1.95 + 0.2 * (i % 3)))
		_arrived.append(-1.0)
		var p := from[i] if was_fielding and i < 9 else DUGOUT + Vector3((i % 4) * 1.1, 0.0, -float(i) * 1.0)
		c.watch = null
		squad._last[c] = p
		squad._put(c, p, CENTER)
	_rain()


func stop() -> void:
	if not active:
		return
	active = false
	_confetti.emitting = false
	_confetti.visible = false


func update(delta: float) -> void:
	_clock += delta
	for i in _men.size():
		var c := _men[i]
		var last: Vector3 = _squad._last[c]
		var p := last.move_toward(_spots[i], SPEED * (0.92 + 0.05 * (i % 4)) * delta) if _clock > 0.12 * (i % 5) else last
		var speed := _squad._advance_phase(c, p, delta)
		c.set_mood(Character.Mood.HAPPY)
		if p.distance_to(_spots[i]) > 0.02:
			_squad._put(c, p, _spots[i])
			c.apply_pose(Poses.run(float(_squad._phase[c]), clampf(speed / 8.0, 0.3, 1.0), false))
			continue
		if _arrived[i] < 0.0:
			_arrived[i] = _clock
		var t := _clock - _arrived[i]
		# 大多在跳，偶爾換成指天或握拳；每個人拍子錯開
		var style: int = [1, 1, 2, 1, 0][(i + int((t + i * 0.7) / 2.6)) % 5]
		_squad._put(c, p, CENTER)
		c.apply_pose(Poses.cheer(style, fmod(t + i * 0.7, 2.6) if style == 0 else t + i * 0.37))
	_squad.umpires.update(delta, _clock, CENTER, 0.0)


## 鏡頭：[位置, 看的點, 視角, 移動速度]，慢慢繞著人群走。
func shot() -> Array:
	var a := 0.5 + _clock * 0.09
	var r := lerpf(13.0, 8.5, smoothstep(0.0, 4.5, _clock))
	# 成績單在正中間，橫的畫面就把人群移到右邊
	var size := get_viewport().get_visible_rect().size
	var aside := 3.1 * smoothstep(SHOW_TIME - 0.6, SHOW_TIME + 0.8, _clock) if size.x > size.y else 0.0
	var left := Vector3(-cos(a), 0.0, sin(a)) * aside
	return [CENTER + Vector3(sin(a) * r, 1.5 + 0.12 * r, cos(a) * r) + left, CENTER + Vector3(0.0, 1.45, 0.0) + left, 42.0, 3.0]


func _rain() -> void:
	if _confetti == null:
		_confetti = CPUParticles3D.new()
		var paper := QuadMesh.new()
		paper.size = Vector2(0.09, 0.05)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paper.material = m
		_confetti.mesh = paper
		_confetti.amount = 260
		_confetti.lifetime = 6.0
		_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_confetti.emission_box_extents = Vector3(7.0, 0.5, 7.0)
		_confetti.direction = Vector3.DOWN
		_confetti.spread = 35.0
		_confetti.gravity = Vector3(0.0, -0.25, 0.0)
		_confetti.initial_velocity_min = 0.9
		_confetti.initial_velocity_max = 1.7
		_confetti.angle_max = 360.0
		_confetti.angular_velocity_min = -300.0
		_confetti.angular_velocity_max = 300.0
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		g.colors = PackedColorArray(COLORS)
		_confetti.color_initial_ramp = g
		_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_confetti.position = CENTER + Vector3(0.0, 8.5, 0.0)
		add_child(_confetti)
	_confetti.visible = true
	_confetti.restart()
	_confetti.emitting = true
