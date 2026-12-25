extends Node3D
## 場上的兩隊球員：守備的九個人、打者與三個壘上跑者。負責站位與待機動作，
## 以及照著 PlaySim 算好的結果播放一個 play（野手跑位、接球、傳球，跑者跑壘），並算出球在畫面上的位置。

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")
const Umpires := preload("res://scripts/game/umpires.gd")
const Dust := preload("res://scripts/game/dust.gd")
const Footwork := preload("res://scripts/game/footwork.gd")

const RUBBER_Z := -18.44
const CATCHER_POS := Vector3(0.0, 0.0, 1.2)
## 捕手放在這個渲染圖層：打擊視角的鏡頭不畫它，免得擋住好球帶。
const BEHIND_PLATE_LAYER := 2
const RUNNER_LEAD := 2.6
const STRIDE := 2.3      # 一個完整步伐週期跑多遠（公尺）
## 跑者該在的位置突然跳開時用跑的追上去：跳了 CATCH_UP_MIN 公尺以上才算，追到剩 CATCH_UP_DONE 公尺就算追上。
const CATCH_UP_MIN := 1.0
const CATCH_UP_DONE := 0.3
const CATCH_UP_MAX := 30.0
const CATCH_UP_SPEED := 13.0
const CATCH_UP_WATCH := 0.3   # allow_catch_up 之後多久內的跳動算數（秒）

const ASIDE := 1.3
const TURN_SPEED := 14.0      # 轉身的速度（rad/s）
## 滑壘：到壘前 SLIDE_TIME 秒坐下去，身體停在壘包前 SLIDE_SHORT 公尺（腳碰壘），躺 SLIDE_REST 秒再站起來。
const SLIDE_TIME := 0.42
const SLIDE_SHORT := 0.85
const SLIDE_REST := 0.55
## 飛撲：碰到球之前這麼久起跳，趴在地上這麼久才爬起來。
const DIVE_TIME := 0.36
const DIVE_REST := 0.62

var teams: Array = []    # 每隊 {fielders: Array, batter: Character, runners: Array, numbers: Array}
var fielding := 1
var batting := 0
var home: Array[Vector3] = []
var _catch_up_watch := 0.0
var _chasing := {}
var _phase := {}
var _last := {}
var _gait := {}          # 跑步的人現在的 {v 速度, yaw 方向, lean 前後傾, bank 左右傾}
var _dust: Array[Dust] = []
var umpires: Umpires
var _mood := {"kind": "", "t": 0.0}


## defs：兩隊的 {colors, numbers}（numbers 是九個棒次的背號，守備位置沿用同一組）。
func build(defs: Array) -> void:
	for t in 2:
		teams.append(_make_team(defs[t]))
	for i in 3:
		var d := Dust.new()
		add_child(d)
		_dust.append(d)
	umpires = Umpires.new()
	add_child(umpires)
	umpires.build(BEHIND_PLATE_LAYER)
	set_alignment(1)
	set_teams(1, 0)


## 換掉一隊的球員（球衣顏色是建模時烤進頂點色的，只能重建）。呼叫端之後要重新 set_teams 並更新自己手上的角色參照。
func rebuild_team(t: int, def: Dictionary) -> void:
	var old: Dictionary = teams[t]
	var chars: Array = old["fielders"] + [old["batter"]] + old["runners"]
	for c in chars:
		_last.erase(c)
		_phase.erase(c)
		_gait.erase(c)
		(c as Node).queue_free()
	teams[t] = _make_team(def)
	set_teams(fielding, batting)


func _make_team(d: Dictionary) -> Dictionary:
	var team := {"fielders": [], "batter": null, "runners": [], "numbers": d["numbers"]}
	for i in 9:
		var c := Character.new()
		add_child(c)
		c.fine = i == PlaySim.C or i == PlaySim.P
		c.setup("catcher" if i == PlaySim.C else "pitcher", d["colors"], str(d["numbers"][(i + 3) % 9]))
		team["fielders"].append(c)
	var b := Character.new()
	add_child(b)
	b.fine = true
	b.setup("batter", d["colors"], str(d["numbers"][0]))
	team["batter"] = b
	for k in 3:
		var r := Character.new()
		add_child(r)
		r.setup("batter", d["colors"], "0")
		team["runners"].append(r)
	(team["fielders"][PlaySim.C] as Character).set_layers(1 << (BEHIND_PLATE_LAYER - 1))
	return team


## 新比賽開始：球衣都洗乾淨。
func clean_up() -> void:
	Character.laundry.clear()
	for team in teams:
		for c in team["fielders"] + [team["batter"]] + team["runners"]:
			(c as Character).refresh_dirt()


func set_teams(fielding_team: int, batting_team: int) -> void:
	fielding = fielding_team
	batting = batting_team
	for t in 2:
		for c in teams[t]["fielders"]:
			c.visible = t == fielding
		teams[t]["batter"].visible = t == batting
		for c in teams[t]["runners"]:
			c.visible = false


func pitcher() -> Character:
	return teams[fielding]["fielders"][PlaySim.P]


func catcher() -> Character:
	return teams[fielding]["fielders"][PlaySim.C]


func batter() -> Character:
	return teams[batting]["batter"]


func fielder(i: int) -> Character:
	return teams[fielding]["fielders"][i]


## 換背號：numbers 是九個棒次，field_numbers 是九個守備位置。
func set_numbers(team: int, numbers: Array, field_numbers: Array) -> void:
	teams[team]["numbers"] = numbers
	for i in 9:
		(teams[team]["fielders"][i] as Character).set_number(str(field_numbers[i]))


func number_of(team: int, slot: int) -> String:
	return str(teams[team]["numbers"][slot])


## side：打者左右打，守備站位會往拉打方向偏。
var _idle_clock := 0.0


## 野手現在站的位置（地面上），給 PlaySim 當起點。
func positions() -> Array[Vector3]:
	var out: Array[Vector3] = home.duplicate()
	for i in range(PlaySim.B1, 9):
		var c := fielder(i)
		if _last.has(c):
			var p: Vector3 = _last[c]
			out[i] = Vector3(p.x, 0.0, p.z)
	return out


## 一、三壘手已經前壓到位。
func corners_set() -> bool:
	for i in [PlaySim.B1, PlaySim.B3]:
		var c := fielder(i)
		if not _last.has(c) or (_last[c] as Vector3).distance_to(home[i]) > 1.0:
			return false
	return true


func set_alignment(side: int, bunt := false) -> void:
	home = PlaySim.alignment(side, bunt)


## 投手丘的高度（投手、捕手以外的人都踩在平地上）。
static func ground_y(p: Vector3) -> float:
	var r := Vector2(p.x, p.z - RUBBER_Z).length()
	if r < 1.4:
		return 0.25
	if r < 2.74:
		return lerpf(0.25, 0.0, (r - 1.4) / 1.34)
	return 0.0


func _put(c: Character, p: Vector3, face: Vector3) -> void:
	var to := Vector3(p.x, ground_y(p), p.z)
	var jumped := c.position.distance_to(to) > 3.0
	c.position = to
	var d := Vector3(face.x - p.x, 0.0, face.z - p.z)
	if d.length() > 0.01:
		var yaw := atan2(-d.x, -d.z)
		if jumped:
			c.cut_pose()
		else:
			yaw = rotate_toward(c.rotation.y, yaw, TURN_SPEED * get_process_delta_time())
		c.rotation = Vector3(0.0, yaw, 0.0)


func _puff(at: Vector3, tint := Dust.DIRT, size := 1.0) -> void:
	var d: Dust = _dust.pop_front()
	_dust.append(d)
	d.puff(at, tint, size)


## 球打到地上的那一下揚起紅土或草屑，越重越大。
func _ball_marks(play: Dictionary, t: float, step: float) -> void:
	var s: PackedVector3Array = play["path"]["samples"]
	var end := int(play["ball_end"])
	var last := mini(int(t / PlaySim.DT), mini(s.size() - 2, end if end >= 0 else s.size()))
	for i in range(maxi(1, int((t - step) / PlaySim.DT) + 1), last + 1):
		var fall := (s[i - 1].y - s[i].y) / PlaySim.DT
		if s[i].y < 0.25 and fall > 1.2 and s[i + 1].y >= s[i].y:
			_puff(Vector3(s[i].x, 0.0, s[i].z), Dust.DIRT if _on_dirt(s[i]) else Dust.GRASS, clampf(fall / 16.0, 0.22, 0.8))


## 這個位置是紅土（跟 FieldBuilder 畫的內野、壘包周圍、投手丘一樣）。
static func _on_dirt(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() < 3.96 or Vector2(p.x, p.z - RUBBER_Z).length() < 2.74:
		return true
	if Vector2(p.x, p.z - RUBBER_Z).length() > 29.0 or absf(p.x) > -p.z:
		return PlaySim.FieldBuilder.outer_wall_radius(rad_to_deg(atan2(p.x, -p.z))) - Vector2(p.x, p.z).length() < 4.6
	return absf(p.x) + absf(p.z + 19.4) > 19.4 * 0.83


## 一球結束後守備方的反應："strikeout" 投捕握拳、"homer" 投手垂頭，空字串是沒有。下一球開始前呼叫端要清掉。
func react(kind: String) -> void:
	_mood = {"kind": kind, "t": 0.0}


## 投手投完球之後的反應；不是在反應就原樣回傳 pose。
func pitcher_reaction(pose: Dictionary, delta: float) -> Dictionary:
	if _mood["kind"] == "":
		return pose
	_mood["t"] += delta
	var t: float = _mood["t"] - 0.45
	if t < 0.0:
		return pose
	var out := Poses.cheer(0, t) if _mood["kind"] == "strikeout" else Poses.slump(t)
	# 反應時站在投球收尾落腳的地方，不要滑回投手板
	for k: String in ["pelvis", "foot_l", "foot_r", "hand_l", "hand_r", "elbow_l", "elbow_r"]:
		out[k] += Vector3(0.1, 0, -1.35)
	return out


## 依位移累積跑步的相位，回傳這一幀的速度（m/s）。
func _advance_phase(c: Character, p: Vector3, delta: float) -> float:
	var last: Vector3 = _last.get(c, p)
	var moved := Vector2(p.x - last.x, p.z - last.z).length()
	_last[c] = p
	if moved > 3.0:
		moved = 0.0   # 瞬間移動（換局、重新站位）不算跑步
	_phase[c] = fmod(float(_phase.get(c, 0.0)) + moved / STRIDE, 1.0)
	return moved / maxf(delta, 0.0001)


## 跑步的姿勢：起跑時身體往前壓、煞車時往後坐、轉彎時往內側傾。
func run_pose(c: Character, speed: float, top: float, glove: bool, delta: float) -> Dictionary:
	var g: Dictionary = _gait.get(c, {})
	if g.is_empty() or absf(speed - float(g["v"])) > 6.0:
		g = {"v": speed, "yaw": c.rotation.y, "lean": 0.0, "bank": 0.0}
		_gait[c] = g
	var dt := maxf(delta, 0.001)
	var w := 1.0 - exp(-dt * 9.0)
	var push := clampf((speed - float(g["v"])) / dt * 0.035, -0.26, 0.24)
	var turn := clampf(angle_difference(float(g["yaw"]), c.rotation.y) / dt * speed / 9.81 * 0.7, -0.32, 0.32)
	g["lean"] = lerpf(float(g["lean"]), push, w)
	g["bank"] = lerpf(float(g["bank"]), turn, w)
	g["v"] = speed
	g["yaw"] = c.rotation.y
	return Poses.lean(Poses.run(_phase[c], clampf(speed / top, 0.35, 1.0), glove), g["lean"], g["bank"])


# ---------------------------------------------------------------- 兩球之間

## 待機：野手在守備位置準備，捕手蹲捕，跑者離壘。crouch：投手投球時野手壓低重心。
## catcher_glove：捕手手套要對準的位置（世界座標）。
func idle(clock: float, crouch: float, catcher_glove: Vector3, bases: Array[int]) -> void:
	var dt := clampf(clock - _idle_clock, 0.0, 0.1)
	_idle_clock = clock
	for i in range(1, 9):
		var c := fielder(i)
		c.set_mood(Character.Mood.FOCUS)
		if i == PlaySim.C:
			_put(c, CATCHER_POS, Vector3(0, 0, -10))
			c.watch = null
			c.apply_pose(Poses.squat(c.to_local(catcher_glove)))
			continue
		# 防觸擊前壓／回原位這種短距離用跑的，其他（play 結束後）直接回定位
		var cur: Vector3 = _last.get(c, home[i])
		var p := home[i] if cur.distance_to(home[i]) > 15.0 else cur.move_toward(home[i], 8.0 * dt)
		_put(c, p, Vector3(0.0, 0.0, 0.0))
		_last[c] = p
		if p.distance_to(home[i]) > 0.05:
			_advance_phase(c, p, dt)
			c.apply_pose(Poses.run(_phase.get(c, 0.0), 0.7, false))
		else:
			# 投手動作之前各站各的，出手前大家一起壓低重心
			c.watch = Vector3(0.0, 1.0, 0.0)
			var style: int = (i * 7 + int(clock / 9.0 + i * 0.37)) % 4
			var sway := clock * 1.3 + i
			c.apply_pose(Poses.blend(_wait_pose(style, sway), Poses.ready(crouch, sway), smoothstep(0.3, 0.7, crouch)))
	place_runners(bases, clock, crouch)
	umpires.update(dt, clock, Vector3(0.0, 1.2, RUBBER_Z), smoothstep(0.25, 0.6, crouch))


## 待機姿勢換一種的時候標上不同的 tag，讓角色自己慢慢換過去。
func _wait_pose(style: int, sway: float) -> Dictionary:
	var pose := Poses.waiting(style, sway)
	pose["tag"] = "wait%d" % style
	pose["mix"] = 0.6
	return pose


func place_runners(bases: Array[int], clock: float, crouch: float) -> void:
	var team: Dictionary = teams[batting]
	for b in 3:
		var r: Character = team["runners"][b]
		r.visible = bases[b] >= 0
		if not r.visible:
			continue
		r.set_number(str(team["numbers"][bases[b]]))
		r.set_mood(Character.Mood.FOCUS)
		var p := PlaySim.base_path_pos(b + 1, RUNNER_LEAD * (0.6 + 0.4 * crouch) if b < 2 else 1.5)
		if b == 2:
			p += Vector3(-1.0, 0.0, 0.0)   # 三壘跑者站在界外區離壘
		_put(r, p, Vector3(0, 0, 0) if b != 0 else PlaySim.base_pos(0).lerp(PlaySim.base_pos(2), 0.5))
		_last[r] = p
		r.watch = Vector3(0.0, 1.2, RUBBER_Z) if crouch < 0.7 else Vector3(0.0, 1.0, 0.0)
		r.apply_pose(Poses.ready(0.4 + 0.4 * crouch, clock * 1.1 + b))


## 投球前後還沒擊球時，讓盜壘的跑者沿著 run（PlaySim._run 的格式）跑。
func run_runner(run: Dictionary, t: float, delta: float) -> void:
	var from: int = run["from"]
	var c: Character = teams[batting]["runners"][from - 1]
	var total := (int(run["to"]) - from) * PlaySim.BASE_DIST
	var dist := _runner_dist(run, t, total, float(run["lead"]))
	var p := PlaySim.base_path_pos(from, dist)
	var speed := _advance_phase(c, p, delta)
	_put(c, p, PlaySim.base_path_pos(from, dist + 1.0))
	c.watch = null
	if speed > 0.6:
		c.apply_pose(run_pose(c, speed, 8.0, false, delta))


# ---------------------------------------------------------------- 播放一個 play

## 在 t 秒（從擊球瞬間起算）擺好所有人。投手在還沒開始跑位之前交給投球動作，打者在起跑前交給打擊動作。
func animate_play(play: Dictionary, t: float, delta: float, rate := 1.0) -> void:
	_catch_up_watch = maxf(0.0, _catch_up_watch - delta)
	var by := _moves_by_fielder(play)
	var ball_now := ball_on_path(play, t)
	for i in 9:
		var c := fielder(i)
		var moves: Array = by.get(i, [])
		var m := {}
		for mv in moves:
			if t >= float(mv["start"]):
				m = mv
		c.watch = ball_now
		if i == PlaySim.P:
			c.set_mood(Character.Mood.FOCUS)
		if m.is_empty():
			if i == PlaySim.P:
				c.watch = null if t < 0.25 else ball_now
				continue
			var p0: Vector3 = moves[0]["from"] if not moves.is_empty() else (CATCHER_POS if i == PlaySim.C else home[i])
			_put(c, p0, ball_now)
			_advance_phase(c, p0, delta)
			if i == PlaySim.C and t < 0.5:
				c.apply_pose(Poses.squat(Vector3(-0.1, 0.7, -0.4)))
			else:
				c.apply_pose(Poses.ready(0.6, t * 2.0))
			continue
		var from: Vector3 = m["from"]
		var to: Vector3 = m["to"]
		var k: Dictionary = PlaySim.fielder_def(i)
		var aside := _aside(play, i, m, t)
		to += (Vector3(0, 0, RUBBER_Z) - to).normalized() * Vector3(1, 0, 1) * aside
		var total := Vector2(to.x - from.x, to.z - from.z).length()
		var dist := minf(total, PlaySim.run_dist(t - float(m["start"]), k["vmax"], k["acc"]))
		if _can_ease(play, i, m):
			var v := PlaySim.run_dist(float(m["arrive"]) - float(m["start"]), k["vmax"], k["acc"]) - PlaySim.run_dist(float(m["arrive"]) - float(m["start"]) - 0.1, k["vmax"], k["acc"])
			var left := Footwork.brake(float(m["arrive"]) - t, v / 0.1)
			if left >= 0.0:
				dist = maxf(0.0, total - left)
		var p := from.lerp(to, dist / total) if total > 0.001 else to
		var touch := _dive_time(play, i, m)
		if touch >= 0.0 and t > touch - DIVE_TIME and t < touch + DIVE_REST + 0.3:
			var stop := from.lerp(to, minf(total, PlaySim.run_dist(maxf(0.0, touch - DIVE_TIME - float(m["start"])), k["vmax"], k["acc"])) / maxf(total, 0.001))
			_dive(play, c, stop, to, touch, t - touch, delta)
			continue
		if float(m["start"]) < 0.0:
			p = _catch_up(c, p, delta, rate)   # play 開始之前就起跑的補位，畫面從原地追上去
		var moving := dist < total - 0.02
		var speed := _advance_phase(c, p, delta)
		if moving:
			_put(c, p, p + (to - from))
			var pose := run_pose(c, speed, 7.5, true, delta)
			var ft: float = play["field_time"]
			if m["role"] == "field" and t < ft + 0.1 and ft - t < 0.45:
				var w := clampf(1.0 - (ft - t) / 0.45, 0.0, 1.0)
				pose = Poses.blend(pose, Poses.catch_ball(c.to_local(ball_on_path(play, ft)), 1.0), w)
			c.apply_pose(pose)
			continue
		if speed > 0.8 and aside > 0.0 and aside < ASIDE:   # 從旁邊走回壘上
			_put(c, p, ball_now)
			c.apply_pose(run_pose(c, speed, 7.5, true, delta))
			continue
		_fielder_action(play, i, c, p, m, t, ball_now)
	_animate_runners(play, t, delta, rate)
	_base_calls(play, t, delta * rate)
	_ball_marks(play, t, delta * rate)
	umpires.update(delta, t, ball_now, 0.0)


## 補壘的人沒有球要接的時候，往內野站開多遠，讓路給跑者；球快傳來了再踩回壘上。
func _aside(play: Dictionary, i: int, m: Dictionary, t: float) -> float:
	if m["role"] != "cover" or _bag_near(m["to"] - ((Vector3(0, 0, RUBBER_Z) - m["to"]).normalized() * 0.6)) == Vector3.INF:
		return 0.0
	var away := 1.0
	for th in play["throws"]:
		if th["to_fielder"] == i or th["by"] == i:
			away = minf(away, maxf(smoothstep(1.0, 1.7, float(th["t0" if th["by"] == i else "t1"]) - t), smoothstep(1.0, 1.7, t - float(th["t1"]))))
	return ASIDE * away


## 這個野手跑到定位之後還有空檔，可以慢慢停下來（不用一到就接球）。
func _can_ease(play: Dictionary, i: int, m: Dictionary) -> bool:
	var free := float(m["arrive"]) + 0.8
	if m["role"] == "dive" or m["role"] == "carry" or m["role"] == "field" and float(play["field_time"]) < free:
		return false
	for th in play["throws"]:
		if th["to_fielder"] == i and float(th["t1"]) < free or th["by"] == i and m["role"] != "field" and float(th["t0"]) < free:
			return false
	return true


## 壘審的手勢：出局敲拳，驚險的安全上壘雙手一劃。
func _base_calls(play: Dictionary, t: float, step: float) -> void:
	for r in play["runners"]:
		var to: int = r["to"]
		if r["out"]:
			var at := float(r["out_time"]) + 0.12
			if t >= at and t - step < at:
				umpires.signal_call("out", to)
		elif r.get("_slide", false) or _close_at_first(play, r):
			var at := float(r["arrive"]) + 0.15
			if t >= at and t - step < at:
				umpires.signal_call("safe", to)


func _close_at_first(play: Dictionary, r: Dictionary) -> bool:
	if int(r["to"]) != 1 or int(r["from"]) != 0:
		return false
	for th in play["throws"]:
		if (th["to"] as Vector3).distance_to(PlaySim.base_pos(1)) < 3.0 and absf(float(th["t1"]) - float(r["arrive"])) < 0.8:
			return true
	return false


## 這個野手什麼時候撲到（或撲空）球；沒有要飛撲就回傳 -1。
func _dive_time(play: Dictionary, i: int, m: Dictionary) -> float:
	if m["role"] == "dive":
		return float(play["drop_time"])
	if m["role"] == "field" and play.get("dive", false) and int(play["fielder"]) == i and int(play.get("dropped", -1)) != i:
		return float(play["field_time"])
	return -1.0


## 飛撲：從 stop 起跳撲向球，趴一下，再爬起來站到 to。touch 是碰到球的時間，t 是相對於它的秒數。
func _dive(play: Dictionary, c: Character, stop: Vector3, to: Vector3, touch: float, t: float, delta: float) -> void:
	var ball := ball_on_path(play, touch)
	var flat := Vector3(ball.x, 0.0, ball.z)
	# 身體跟著騰空往前飛，手套剛好在碰到球的時候伸到球的位置
	var land := flat - (flat - stop).limit_length(0.75)
	c.watch = null
	if t < DIVE_REST:
		var at := stop.lerp(land, clampf(1.0 + t / DIVE_TIME, 0.0, 1.0))
		_put(c, at, ball)
		_advance_phase(c, at, delta)
		var down := smoothstep(0.02, 0.2, t)
		c.apply_pose(Poses.dive(c.to_local(ball), clampf(1.0 + t / DIVE_TIME, 0.0, 1.0), down))
		if t > 0.08 and t - delta <= 0.08:
			_puff(land)
			c.soil(0.3)
		return
	# 爬起來：身體本來就在前面，直接站到接球的位置
	var spot := land.lerp(to, smoothstep(DIVE_REST, DIVE_REST + 0.3, t))
	_put(c, spot, ball if spot.distance_to(ball) > 1.0 else Vector3.ZERO)
	_advance_phase(c, spot, delta)
	var up := Poses.ready(0.8, 0.0)
	up["mix"] = 0.3
	c.apply_pose(up)


## 跑到定位之後：等球、接球、傳球或補壘。
func _fielder_action(play: Dictionary, i: int, c: Character, p: Vector3, m: Dictionary, t: float, ball_now: Vector3) -> void:
	var role: String = m["role"]
	var ft: float = play["field_time"]
	var my_throw := {}
	var incoming := {}
	for th in play["throws"]:
		if th["by"] == i and t < float(th["t1"]) + 0.6 and my_throw.is_empty() and (role == "field" and t >= ft or role == "cover" or role == "carry"):
			if role == "field" or t >= float(th["t0"]) - 0.6:
				my_throw = th
		if th["to_fielder"] == i and t < float(th["t1"]) + 0.3 and incoming.is_empty():
			incoming = th
	if not my_throw.is_empty() and t >= float(my_throw["t0"]) - 0.45:
		_put(c, p, my_throw["to"])
		var u := (t - (float(my_throw["t0"]) - 0.4)) / 0.65
		if u < 1.15:
			c.apply_pose(Poses.throw_ball(u))
		else:   # 收尾之後站起來，看球傳到了沒有
			c.apply_pose(_eased(Poses.ready(0.12, t * 2.0), "after_throw", 0.4))
		return
	if role == "field" and t < ft + 0.25:
		var target := ball_on_path(play, ft)
		_put(c, p, target if t > ft - 0.6 else ball_now)
		var w := clampf(1.0 - (ft - t) / 0.55, 0.0, 1.0)
		c.apply_pose(Poses.catch_ball(c.to_local(target), w))
		return
	# 抓著球等補位的人到壘：先面向要傳的方向
	if role == "field" and not my_throw.is_empty():
		_put(c, p, my_throw["to"])
		c.apply_pose(Poses.ready(0.2, t * 2.0))
		return
	if not incoming.is_empty() and t >= float(incoming["t0"]):
		var w := clampf(1.0 - (float(incoming["t1"]) - t) / 0.45, 0.0, 1.0)
		var bag := _bag_near(incoming["to"])
		if role == "cover" and bag != Vector3.INF and not _throws_again(play, i, incoming):
			# 一腳踩著壘包，往球來的方向伸展出去接
			var way := ((incoming["from"] as Vector3) - bag) * Vector3(1, 0, 1)
			_put(c, p.lerp(bag + way.normalized() * 0.42, smoothstep(0.0, 0.8, w)), incoming["from"])
			c.apply_pose(Poses.stretch(smoothstep(0.1, 1.0, w)))
			return
		_put(c, p, incoming["from"])
		c.apply_pose(Poses.catch_ball(c.to_local(incoming["to"]), w))
		return
	_put(c, p, ball_now)
	# 剛完成出局的人握拳慶祝一下
	var done := t - float(play["end_time"])
	if done > -0.6 and int(play.get("outs", 0)) > 0 and _last_glove(play) == i:
		c.set_mood(Character.Mood.HAPPY)
		c.apply_pose(Poses.cheer(0, done + 0.6))
		return
	c.apply_pose(Poses.ready(0.35, t * 2.0 + i))


func _bag_near(p: Vector3) -> Vector3:
	for b in range(1, 4):
		var bag := PlaySim.base_pos(b)
		if Vector2(p.x - bag.x, p.z - bag.z).length() < 0.6:
			return bag
	return Vector3.INF


func _throws_again(play: Dictionary, i: int, incoming: Dictionary) -> bool:
	for th in play["throws"]:
		if th["by"] == i and float(th["t0"]) >= float(incoming["t1"]):
			return true
	return false


## 換上標籤，讓角色花 mix 秒慢慢換到這個姿勢。
static func _eased(pose: Dictionary, tag: String, mix: float) -> Dictionary:
	pose["tag"] = tag
	pose["mix"] = mix
	return pose


## 最後拿到球的野手。
func _last_glove(play: Dictionary) -> int:
	var throws: Array = play["throws"]
	return int(throws[-1]["to_fielder"]) if not throws.is_empty() else int(play["fielder"])


func _moves_by_fielder(play: Dictionary) -> Dictionary:
	if play.has("_by"):
		return play["_by"]
	var by := {}
	for m in play["moves"]:
		var f: int = m["fielder"]
		if not by.has(f):
			by[f] = []
		by[f].append(m)
	for f in by:
		(by[f] as Array).sort_custom(func(a, b): return float(a["start"]) < float(b["start"]))
	play["_by"] = by
	return by


func _animate_runners(play: Dictionary, t: float, delta: float, rate: float) -> void:
	var team: Dictionary = teams[batting]
	for r in play["runners"]:
		var from: int = r["from"]
		var c: Character = team["batter"] if from == 0 else team["runners"][from - 1]
		if from == 0 and t < float(r["start"]):
			continue
		if r.get("hold", false):
			# 離壘的跑者用跑的回到壘包旁，不要瞬移
			var hp := _catch_up(c, PlaySim.base_path_pos(from, 0.6), delta, rate)
			var back_speed := _advance_phase(c, hp, delta)
			_put(c, hp, PlaySim.base_pos(from) if back_speed > 0.6 else Vector3.ZERO)
			c.apply_pose(Poses.run(_phase[c], 0.5, false) if back_speed > 0.6 else Poses.ready(0.3, t))
			continue
		var to: int = r["to"]
		var total := (to - from) * PlaySim.BASE_DIST
		var slide := _slide_state(play, r, t)
		var p := _runner_spot(play, r, t)
		var ahead := _runner_spot(play, r, t + 0.12)
		if slide >= 0.0 or ahead.distance_to(p) < 0.06:
			ahead = p + Footwork.on_path(from, to, total) - Footwork.on_path(from, to, total - 1.0) if to > from else p
		var off_field: bool = (r["out"] or r["scored"]) and p.distance_to(Footwork.dugout(_bench_side())) < 1.0
		c.visible = not off_field
		if off_field:
			continue
		if r["scored"] and not r["out"] and t > float(r["arrive"]):
			c.set_mood(Character.Mood.HAPPY)
		p = _catch_up(c, p, delta, rate)
		var speed := _advance_phase(c, p, delta)
		_put(c, p, ahead)
		c.watch = null
		if slide >= 0.0:
			c.apply_pose(Poses.slide(slide))
			var mark := float(r["arrive"]) - 0.16
			if t >= mark and t - delta * rate < mark:
				_puff(p + (ahead - p) * 0.5)
				c.soil(0.35)
		elif speed > 0.6:
			var pose := run_pose(c, speed, 8.0, false, delta)
			if play["result"] == "hr" and from == 0 and t > float(play["path"]["hr_index"]) * PlaySim.DT:
				_home_run_trot(c, pose, t)
			c.apply_pose(pose)
		elif play.get("hit", false) and not r["out"] and from == 0 and t > float(r["arrive"]) + (2.6 if to == 1 else 0.5):
			# 安打上壘：對著休息區比一下
			c.set_mood(Character.Mood.HAPPY)
			c.apply_pose(Poses.cheer(2 if to > 1 else 0, t - float(r["arrive"]) - (2.6 if to == 1 else 0.5)))
		else:
			c.watch = ball_on_path(play, t)
			c.apply_pose(_eased(Poses.waiting(1, t), "on_base", 0.35))


## 攻方的休息區在哪一邊：客隊在一壘側。
func _bench_side() -> float:
	return 1.0 if batting == 0 else -1.0


## 跑者在 t 秒的位置。
func _runner_spot(play: Dictionary, r: Dictionary, t: float) -> Vector3:
	var from: int = r["from"]
	var to: int = r["to"]
	var total := (to - from) * PlaySim.BASE_DIST
	var lead: float = r.get("lead", 0.0)
	if r.has("back"):
		return PlaySim.base_path_pos(from, _back_dist(r, t))
	var dist := func(at: float) -> float: return _runner_dist(r, at, total, lead)
	_slide_state(play, r, t)
	if r["_slide"]:
		var up := t - float(r["arrive"]) - SLIDE_REST
		if up <= 0.0:
			return Footwork.on_path(from, to, minf(dist.call(t), total - SLIDE_SHORT))
		var bag := Footwork.on_path(from, to, total - SLIDE_SHORT * (1.0 - smoothstep(0.0, 0.45, up)))
		return Footwork.go_back(bag, Footwork.jog(up - 0.5), _bench_side()) if r["out"] or r["scored"] else bag
	if to <= from or r.has("speed") and not r["scored"]:
		return Footwork.on_path(from, to, dist.call(t))
	return Footwork.runner(play, r, t, dist, _bench_side())


## 滑壘的進度：-1 沒有在滑、0 剛往下坐 – 1 貼地。只有會被觸殺或封殺的驚險場面才滑。
func _slide_state(play: Dictionary, r: Dictionary, t: float) -> float:
	if not r.has("_slide"):
		r["_slide"] = _should_slide(play, r)
	var arrive: float = r["arrive"]
	if not r["_slide"] or t < arrive - SLIDE_TIME or t > arrive + SLIDE_REST:
		return -1.0
	return clampf((t - arrive + SLIDE_TIME) / 0.24, 0.0, 1.0)


func _should_slide(play: Dictionary, r: Dictionary) -> bool:
	var to: int = r["to"]
	if to < 2 or to == int(r["from"]) or r.has("back") or r.has("speed") or play.get("walk", false):
		return false
	for th in play["throws"]:
		var aim: Vector3 = th["to"]
		var bag := PlaySim.base_pos(to)
		if Vector2(aim.x - bag.x, aim.z - bag.z).length() < 3.0 and absf(float(th["t1"]) - float(r["arrive"])) < 1.1:
			return true
	return false


## 全壘打繞壘：一手高舉。
func _home_run_trot(c: Character, pose: Dictionary, t: float) -> void:
	c.set_mood(Character.Mood.HAPPY)
	pose["hand_r"] = Vector3(0.26, 2.05 + 0.05 * sin(t * 7.0), -0.22)
	pose["elbow_r"] = Vector3(0.7, 1.6, 0.0)
	pose["head_pitch"] = 0.2
	pose["tag"] = "trot"
	pose["mix"] = 0.4


## play 剛開始或剛被換掉（關鍵時刻改了結果）時呼叫：接下來跑者的位置如果跳開，用跑的追上去而不是瞬移。
func allow_catch_up() -> void:
	_catch_up_watch = CATCH_UP_WATCH


## rate：play 的播放倍率，快轉時追的速度跟著變快，才追得上。
func _catch_up(c: Character, target: Vector3, delta: float, rate: float) -> Vector3:
	var gap := target - c.position
	gap.y = 0.0
	var d := gap.length()
	if _catch_up_watch > 0.0 and d >= CATCH_UP_MIN:
		_chasing[c] = true
	if d > CATCH_UP_MAX:
		_chasing.erase(c)    # 換局之類的重新站位，不是要追的距離
	if not _chasing.has(c):
		return target
	var step := CATCH_UP_SPEED * maxf(rate, 1.0) * delta
	if d <= maxf(step, CATCH_UP_DONE):
		_chasing.erase(c)
		return target
	return Vector3(c.position.x + gap.x / d * step, target.y, c.position.z + gap.z / d * step)


## 盜壘折返的跑者：turn 之前照真實加速往前跑，之後停一下再往回跑，回到壘包就站著。
static func _back_dist(r: Dictionary, t: float) -> float:
	var turn: float = r["turn"]
	if t < turn:
		return minf(float(r["back"]), float(r["lead"]) + PlaySim.run_dist(maxf(0.0, t - float(r["start"])), PlaySim.RUN_VMAX, PlaySim.RUN_ACC))
	return maxf(0.0, float(r["back"]) - maxf(0.0, t - turn - 0.25) * 7.0)


## 跑者跑了多遠：照真實的加速曲線，但把時間縮放成剛好在 arrive 到達（繞壘多花的時間攤進去）。
static func _runner_dist(r: Dictionary, t: float, total: float, lead: float) -> float:
	var start: float = r["start"]
	var arrive: float = r["arrive"]
	if t <= start:
		return lead
	if t >= arrive:
		return total
	var u := (t - start) / maxf(arrive - start, 0.001)
	var run := total - lead
	if r.has("speed"):
		return lead + run * u
	var t0 := PlaySim.run_time(run, PlaySim.RUN_VMAX, PlaySim.RUN_ACC)
	return lead + run * PlaySim.run_dist(u * t0, PlaySim.RUN_VMAX, PlaySim.RUN_ACC) / maxf(PlaySim.run_dist(t0, PlaySim.RUN_VMAX, PlaySim.RUN_ACC), 0.001)


# ---------------------------------------------------------------- 球的位置

## 只看飛行路徑時，球在 t 秒的位置（超過 ball_end 就停在最後一點）。
static func ball_on_path(play: Dictionary, t: float) -> Vector3:
	var samples: PackedVector3Array = play["path"]["samples"]
	var last := samples.size() - 1
	var end: int = play["ball_end"] if int(play["ball_end"]) >= 0 else last
	var f := clampf(t / PlaySim.DT, 0.0, float(mini(end, last)))
	var i := int(f)
	if i >= mini(end, last):
		return samples[mini(end, last)]
	return samples[i].lerp(samples[i + 1], f - i)


## 球在 t 秒的位置：被接到之前沿著路徑飛，之後在野手手套裡或傳球途中。要在 animate_play 之後呼叫（用到手的位置）。
func ball_pos(play: Dictionary, t: float) -> Vector3:
	var f: int = play["fielder"]
	if f < 0 or t < float(play["field_time"]):
		return ball_on_path(play, t)
	var holder := f
	for th in play["throws"]:
		var t0: float = th["t0"]
		var t1: float = th["t1"]
		if t < t0:
			break
		if t <= t1:
			var u := (t - t0) / maxf(t1 - t0, 0.001)
			var a: Vector3 = th["from"]
			var b: Vector3 = th["to"]
			var hold := fielder(int(th["by"]))
			if hold.visible:
				a = hold.ball_pos["r"]
			var taker := fielder(int(th["to_fielder"]))
			if taker.visible and taker.hand_pos["l"].distance_to(b) < 1.6:
				b = b.lerp(taker.ball_pos["l"], smoothstep(0.3, 0.9, u))   # 飛進手套，不是飛到壘包正上方
			var arc := 9.81 * pow(t1 - t0, 2.0) / 8.0 * 4.0 * u * (1.0 - u)
			return a.lerp(b, u) + Vector3(0, arc * 0.5, 0)
		holder = th["to_fielder"]
	var c := fielder(holder)
	for th in play["throws"]:
		if th["by"] == holder and t > float(th["t0"]) - 0.3 and t < float(th["t0"]):
			return c.ball_pos["r"]
	return c.ball_pos["l"]
