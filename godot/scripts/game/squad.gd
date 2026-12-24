extends Node3D
## 場上的兩隊球員：守備的九個人、打者與三個壘上跑者。負責站位與待機動作，
## 以及照著 PlaySim 算好的結果播放一個 play（野手跑位、接球、傳球，跑者跑壘），並算出球在畫面上的位置。

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")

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

var teams: Array = []    # 每隊 {fielders: Array, batter: Character, runners: Array, numbers: Array}
var fielding := 1
var batting := 0
var home: Array[Vector3] = []
var _catch_up_watch := 0.0
var _chasing := {}
var _phase := {}
var _last := {}


## defs：兩隊的 {colors, numbers}（numbers 是九個棒次的背號，守備位置沿用同一組）。
func build(defs: Array) -> void:
	for t in 2:
		teams.append(_make_team(defs[t]))
	set_alignment(1)
	set_teams(1, 0)


## 換掉一隊的球員（球衣顏色是建模時烤進頂點色的，只能重建）。呼叫端之後要重新 set_teams 並更新自己手上的角色參照。
func rebuild_team(t: int, def: Dictionary) -> void:
	var old: Dictionary = teams[t]
	var chars: Array = old["fielders"] + [old["batter"]] + old["runners"]
	for c in chars:
		_last.erase(c)
		_phase.erase(c)
		(c as Node).queue_free()
	teams[t] = _make_team(def)
	set_teams(fielding, batting)


func _make_team(d: Dictionary) -> Dictionary:
	var team := {"fielders": [], "batter": null, "runners": [], "numbers": d["numbers"]}
	for i in 9:
		var c := Character.new()
		add_child(c)
		c.setup("catcher" if i == PlaySim.C else "pitcher", d["colors"], str(d["numbers"][(i + 3) % 9]))
		team["fielders"].append(c)
	var b := Character.new()
	add_child(b)
	b.setup("batter", d["colors"], str(d["numbers"][0]))
	team["batter"] = b
	for k in 3:
		var r := Character.new()
		add_child(r)
		r.setup("batter", d["colors"], "0")
		team["runners"].append(r)
	(team["fielders"][PlaySim.C] as Character).set_layers(1 << (BEHIND_PLATE_LAYER - 1))
	return team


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
	c.position = Vector3(p.x, ground_y(p), p.z)
	var d := Vector3(face.x - p.x, 0.0, face.z - p.z)
	if d.length() > 0.01:
		c.rotation = Vector3(0.0, atan2(-d.x, -d.z), 0.0)


## 依位移累積跑步的相位，回傳這一幀的速度（m/s）。
func _advance_phase(c: Character, p: Vector3, delta: float) -> float:
	var last: Vector3 = _last.get(c, p)
	var moved := Vector2(p.x - last.x, p.z - last.z).length()
	_last[c] = p
	if moved > 3.0:
		moved = 0.0   # 瞬間移動（換局、重新站位）不算跑步
	_phase[c] = fmod(float(_phase.get(c, 0.0)) + moved / STRIDE, 1.0)
	return moved / maxf(delta, 0.0001)


# ---------------------------------------------------------------- 兩球之間

## 待機：野手在守備位置準備，捕手蹲捕，跑者離壘。crouch：投手投球時野手壓低重心。
## catcher_glove：捕手手套要對準的位置（世界座標）。
func idle(clock: float, crouch: float, catcher_glove: Vector3, bases: Array[int]) -> void:
	var dt := clampf(clock - _idle_clock, 0.0, 0.1)
	_idle_clock = clock
	for i in range(1, 9):
		var c := fielder(i)
		if i == PlaySim.C:
			_put(c, CATCHER_POS, Vector3(0, 0, -10))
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
			c.apply_pose(Poses.ready(crouch, clock * 1.3 + i))
	place_runners(bases, clock, crouch)


func place_runners(bases: Array[int], clock: float, crouch: float) -> void:
	var team: Dictionary = teams[batting]
	for b in 3:
		var r: Character = team["runners"][b]
		r.visible = bases[b] >= 0
		if not r.visible:
			continue
		r.set_number(str(team["numbers"][bases[b]]))
		var p := PlaySim.base_path_pos(b + 1, RUNNER_LEAD * (0.6 + 0.4 * crouch) if b < 2 else 1.5)
		if b == 2:
			p += Vector3(-1.0, 0.0, 0.0)   # 三壘跑者站在界外區離壘
		_put(r, p, Vector3(0, 0, 0) if b != 0 else PlaySim.base_pos(0).lerp(PlaySim.base_pos(2), 0.5))
		_last[r] = p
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
	if speed > 0.6:
		c.apply_pose(Poses.run(_phase[c], clampf(speed / 8.0, 0.35, 1.0), false))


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
		if m.is_empty():
			if i == PlaySim.P:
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
		var total := Vector2(to.x - from.x, to.z - from.z).length()
		var dist := minf(total, PlaySim.run_dist(t - float(m["start"]), k["vmax"], k["acc"]))
		var p := from.lerp(to, dist / total) if total > 0.001 else to
		if float(m["start"]) < 0.0:
			p = _catch_up(c, p, delta, rate)   # play 開始之前就起跑的補位，畫面從原地追上去
		var moving := dist < total - 0.02
		var speed := _advance_phase(c, p, delta)
		if moving:
			_put(c, p, p + (to - from))
			var pose := Poses.run(_phase[c], clampf(speed / 7.5, 0.35, 1.0))
			var ft: float = play["field_time"]
			if m["role"] == "field" and t < ft + 0.1 and ft - t < 0.45:
				var w := clampf(1.0 - (ft - t) / 0.45, 0.0, 1.0)
				pose = Poses.blend(pose, Poses.catch_ball(c.to_local(ball_on_path(play, ft)), 1.0), w)
			c.apply_pose(pose)
			continue
		_fielder_action(play, i, c, p, m, t, ball_now)
	_animate_runners(play, t, delta, rate)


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
		c.apply_pose(Poses.throw_ball((t - (float(my_throw["t0"]) - 0.4)) / 0.65))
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
		_put(c, p, incoming["from"])
		var w := clampf(1.0 - (float(incoming["t1"]) - t) / 0.45, 0.0, 1.0)
		c.apply_pose(Poses.catch_ball(c.to_local(incoming["to"]), w))
		return
	if role == "dive" and t < float(play.get("drop_time", 0.0)) + 0.8:
		var dq := ball_on_path(play, float(play["drop_time"]))
		_put(c, p, dq)
		c.apply_pose(Poses.catch_ball(c.to_local(dq), 1.0))
		return
	_put(c, p, ball_now)
	c.apply_pose(Poses.ready(0.35, t * 2.0 + i))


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
		var lead: float = r.get("lead", 0.0)
		var total := (to - from) * PlaySim.BASE_DIST
		var dist := _runner_dist(r, t, total, lead)   # 出局了也繼續跑完，不會在半路定住
		var p := PlaySim.base_path_pos(from, dist)
		var ahead := PlaySim.base_path_pos(from, minf(dist + 0.5, total + 0.5))
		if dist >= total - 0.01:
			ahead = p + (PlaySim.base_path_pos(from, total) - PlaySim.base_path_pos(from, total - 1.0))
		if r.has("back"):
			dist = _back_dist(r, t)
			p = PlaySim.base_path_pos(from, dist)
			var returning := t >= float(r["turn"])
			ahead = PlaySim.base_path_pos(from, dist + (-0.5 if returning else 0.5))
		var gone := false
		if r["out"] and t > maxf(float(r["out_time"]) + 1.4, float(r["arrive"]) + 0.6):
			gone = true
		if r["scored"] and t > float(r["arrive"]) + 1.6:
			gone = true
		if r["scored"] and t > float(r["arrive"]):
			var side := 1.0 if batting == 0 else -1.0   # 客隊休息區在一壘側
			p = Vector3(0, 0, 0) + Vector3(side, 0, 0.6).normalized() * (t - float(r["arrive"])) * 3.0
			ahead = p + Vector3(side, 0, 0.6)
		c.visible = not gone
		if gone:
			continue
		p = _catch_up(c, p, delta, rate)
		var speed := _advance_phase(c, p, delta)
		_put(c, p, ahead)
		if speed > 0.6:
			c.apply_pose(Poses.run(_phase[c], clampf(speed / 8.0, 0.35, 1.0), false))
		else:
			c.apply_pose(Poses.ready(0.2, t))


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
				a = hold.hand_pos["r"]
			var arc := 9.81 * pow(t1 - t0, 2.0) / 8.0 * 4.0 * u * (1.0 - u)
			return a.lerp(b, u) + Vector3(0, arc * 0.5, 0)
		holder = th["to_fielder"]
	var c := fielder(holder)
	for th in play["throws"]:
		if th["by"] == holder and t > float(th["t0"]) - 0.3 and t < float(th["t0"]):
			return c.hand_pos["r"]
	return c.hand_pos["l"]
