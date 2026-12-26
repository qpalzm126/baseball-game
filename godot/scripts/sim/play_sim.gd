extends RefCounted
## 打進場內之後的守備與跑壘模擬。擊球的瞬間就把整個 play 算完，畫面只負責照著播放：
##
## 1. 用球的物理把整條飛行路徑（含落地反彈、撞牆、全壘打、界內外判定）先模擬出來。
## 2. 每位野手用「反應時間 + 加速跑」算出最早能在哪一點碰到球；空中接到是接殺，落地後是處理滾地球。
## 3. 拿到球之後比較「球傳到某個壘的時間」與「跑者跑到那個壘的時間」，決定傳哪裡、誰出局、跑者跑幾個壘。
##
## 全部是純邏輯，不碰場景節點，測試可以直接呼叫。隨機只用在接球失誤與跑者的積極程度，由傳入的 rng 決定。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const FieldBuilder := preload("res://scripts/game/field_builder.gd")

const DT := 1.0 / 60.0           # 路徑取樣間隔
const SUB := 4                   # 每個取樣再細分的物理步數
const BASE_DIST := 27.43
const MAX_TIME := 14.0

## 守備位置編號跟記分慣例一樣（1 投手 … 9 右外野手），陣列索引是編號 - 1。
const P := 0
const C := 1
const B1 := 2
const B2 := 3
const B3 := 4
const SS := 5
const LF := 6
const CF := 7
const RF := 8
const POS_NAMES := ["投手", "捕手", "一壘手", "二壘手", "三壘手", "游擊手", "左外野手", "中外野手", "右外野手"]

## 野手能力：極速（m/s）、加速度（m/s²）、反應時間（s）、手套可及範圍（m）、接到球到出手（s）、傳球速度（m/s）。
const FIELDER := {
	"if": {"vmax": 7.4, "acc": 7.0, "react": 0.22, "reach": 0.9, "transfer": 0.6, "throw": 33.0},
	"of": {"vmax": 8.2, "acc": 7.0, "react": 0.38, "reach": 1.0, "transfer": 0.85, "throw": 32.0},
	"p": {"vmax": 6.8, "acc": 6.5, "react": 0.55, "reach": 0.8, "transfer": 0.6, "throw": 30.0},
	"c": {"vmax": 6.2, "acc": 6.0, "react": 0.3, "reach": 0.8, "transfer": 0.6, "throw": 32.0},
}
## 飛撲多出來的距離。撲到的機率見 DIVE_CATCH。
## 就算早就在等（防觸擊前壓），看到球離棒到起動也要這麼久。
const MIN_REACT := 0.22
## 捕手處理滾地球（觸擊）要先從蹲姿站起來、拿掉面罩。
const CATCHER_RISE := 0.4
const DIVE_REACH := 1.7
## 補壘的人比處理球的人晚這麼久起跑；接到球之後決定自己踩壘，到起跑要這麼久。
const COVER_DELAY := 0.1
const CARRY_DELAY := 0.25
const YIELD_DIST := 4.0
const DIVE_CATCH := 0.42
## 高飛球伸手跳起來能接到的高度、滾地球能處理的高度。
const CATCH_HEIGHT := 2.45
const FIELD_HEIGHT := 1.5
const FOUL_CHASE := 72            # 確定界外之後，野手最多再追幾個取樣（飛球還是可以接殺）

## 跑者：極速、加速度、打者跑出打擊區前的延遲、跑者離壘的距離、每繞過一個壘多花的時間。
const RUN_VMAX := 8.9
const RUN_ACC := 7.5
const BATTER_DELAY := 0.6
const BUNT_DELAY := 0.3          # 觸擊不用收棒，打者比較早起跑
const LEAD := 3.2
const TURN_PENALTY := 0.2
## 跑者覺得「安全」才往下一個壘跑的時間餘裕。
const SAFE_MARGIN := 0.15
const HR_TROT := 6.0
## 盜壘：捕手接球到出手、觸殺的時間，二壘跑者盜三壘時的離壘距離。
const CATCHER_TRANSFER := 0.55
const TAG_TIME := 0.08
const STEAL3_LEAD := 6.0
## MOMENT：關鍵時刻。catch_moment / throw_moment = {"t": 接球或出手的時間, "fielder": 誰}；
## send_option = {"from": 跑者原本的壘, "to": 多衝的那個壘, "deadline": 最晚什麼時候要決定,
##   "gap": 傳球照正常速度會比跑者晚到幾秒（負的 = 球先到，要靠傳球偏掉才安全）}。
## 傳球到壘的時間本來就有這麼多的隨機誤差；
## 傳球與跑者到壘的時間差在 CLOSE_* 以內算驚險，玩家抓到時機就把誤差推到對守備方有利的那一端。
const INFIELD_JITTER := 0.08
const OUTFIELD_JITTER := 0.15
const CLOSE_INFIELD := 0.2
## 雙殺轉傳：跟打者到一壘的時間差在這個範圍內算驚險，玩家有沒有抓到時機直接決定雙殺成不成立。
const CLOSE_DP := 0.3
const CLOSE_OUTFIELD := 0.25
## 外野手急著長傳阻殺多衝的跑者時，球最多會偏掉多花這麼久。
const RUSHED_THROW_LOSS := 0.4
## 跑者比球晚到超過這麼多就不問要不要衝（幾乎必死）；決定的時間不到這麼久也不問（來不及反應）。
const SEND_MAX_LATE := -0.45
const SEND_MIN_NOTICE := 0.8


static func base_pos(k: int) -> Vector3:
	var h := BASE_DIST * 0.70710678
	match k % 4:
		1: return Vector3(h, 0.0, -h)
		2: return Vector3(0.0, 0.0, -2.0 * h)
		3: return Vector3(-h, 0.0, -h)
	return Vector3.ZERO


## 跑者沿壘包路線、從 from 壘出發跑了 dist 公尺的位置（超過本壘就停在本壘）。
static func base_path_pos(from: int, dist: float) -> Vector3:
	var seg := clampf(dist, 0.0, (4 - from) * BASE_DIST)
	var k := from + int(seg / BASE_DIST)
	if k >= 4:
		return base_pos(0)
	var f := fmod(seg, BASE_DIST) / BASE_DIST
	return base_pos(k).lerp(base_pos(k + 1), f)


## 九個守備位置的站位。side = 打者 1 右打 / -1 左打：內外野都往拉打方向偏一點。
## bunt：打者擺出觸擊姿勢，一、三壘手前壓防觸擊。
static func alignment(side: int, bunt := false) -> Array[Vector3]:
	var pull := -4.0 * side
	var polar := [
		[0.0, 17.2], [0.0, -1.15],
		[36.0, 31.0], [14.0, 44.0], [-34.0, 32.0], [-13.0, 44.5],
		[-27.0, 87.0], [0.0, 96.0], [27.0, 87.0],
	]
	if bunt:
		polar[B1] = [38.0, 21.0]
		polar[B3] = [-38.0, 20.0]
		pull = 0.0
	var out: Array[Vector3] = []
	for i in 9:
		var a: float = polar[i][0]
		var r: float = polar[i][1]
		if i >= B1:
			a += pull * (1.25 if i >= LF else 1.0)
		if i == C:
			out.append(Vector3(0.0, 0.0, -r))
		else:
			out.append(FieldBuilder.dir_of(a) * r)
	return out


static func kind_of(i: int) -> String:
	if i == P:
		return "p"
	if i == C:
		return "c"
	return "of" if i >= LF else "if"


## 九個守備位置的能力倍率（card_rules.gd 的 fielder_mults），空的就全部用 FIELDER 的標準值。
## 跟 runner_speed 一樣由呼叫端在模擬之前設好。
static var fielder_mods: Array = []


## 第 i 個守備位置的野手能力：FIELDER 乘上球員卡的倍率，dive 是飛撲接到的機率加多少。
static func fielder_def(i: int) -> Dictionary:
	var d: Dictionary = FIELDER[kind_of(i)].duplicate()
	d["dive"] = 0.0
	if i < fielder_mods.size():
		var m: Dictionary = fielder_mods[i]
		d["vmax"] *= m["range"]
		d["acc"] *= m["range"]
		d["react"] *= m["react"]
		d["transfer"] *= m["react"]
		d["throw"] *= m["arm"]
		d["dive"] = m["dive"]
	return d


## 從靜止加速跑 d 公尺要多久。
static func run_time(d: float, vmax: float, acc: float) -> float:
	if d <= 0.0:
		return 0.0
	var d_acc := vmax * vmax / (2.0 * acc)
	if d <= d_acc:
		return sqrt(2.0 * d / acc)
	return vmax / acc + (d - d_acc) / vmax


## run_time 的反函數：跑了 t 秒的距離。
static func run_dist(t: float, vmax: float, acc: float) -> float:
	if t <= 0.0:
		return 0.0
	var t_acc := vmax / acc
	if t <= t_acc:
		return 0.5 * acc * t * t
	return vmax * vmax / (2.0 * acc) + (t - t_acc) * vmax


static func throw_time(a: Vector3, b: Vector3, speed: float) -> float:
	var d := Vector2(a.x - b.x, a.z - b.z).length()
	return 0.08 + d / speed * (1.0 + d / 600.0)


# ---------------------------------------------------------------- 球的路徑

## 模擬擊出去的球。回傳：
## samples：每 DT 秒的位置；first_bounce：第一次落地的取樣索引（-1 = 沒落地）；
## home_run / hr_index；foul / foul_index；ground_rule（彈地出牆）；hit_wall。
static func simulate_path(pos: Vector3, vel: Vector3, spin: Vector3) -> Dictionary:
	var b := BallPhysics.Ball.new()
	b.pos = pos
	b.vel = vel
	b.spin = spin
	var samples := PackedVector3Array([pos])
	var r := {"first_bounce": -1, "home_run": false, "hr_index": -1, "foul": false, "foul_index": -1,
		"ground_rule": false, "hit_wall": false, "fair_index": -1, "stop_index": -1}
	var landed := false
	var fair_state := 0
	var spray0 := rad_to_deg(atan2(vel.x, -vel.z))
	if absf(spray0) > 95.0:
		fair_state = -1
		r["foul"] = true
		r["foul_index"] = 0
	var h := DT / SUB
	var i := 0
	var gone := false   # 飛進看台或彈出牆外，之後只模擬給畫面用
	while i * DT < MAX_TIME:
		for _s in SUB:
			BallPhysics.integrate(b, h)
			var horiz := Vector2(b.pos.x, b.pos.z)
			var dist := horiz.length()
			var spray := rad_to_deg(atan2(b.pos.x, -b.pos.z))
			var fair_angle := absf(spray) <= 45.0
			if not gone and dist > 10.0:
				var wr := FieldBuilder.outer_wall_radius(spray)
				var wall_h := FieldBuilder.FENCE_HEIGHT if fair_angle else 1.2
				if dist >= wr:
					if b.pos.y > wall_h:
						gone = true
						if fair_angle and fair_state != -1:
							if not landed:
								r["home_run"] = true
								r["hr_index"] = i + 1
							else:
								r["ground_rule"] = true
								r["stop_index"] = i + 1
							fair_state = 1
						elif fair_state == 0:
							fair_state = -1
							r["foul"] = true
							r["foul_index"] = i + 1
					else:
						var n := Vector3(b.pos.x, 0.0, b.pos.z).normalized()
						var vn := b.vel.dot(n)
						if vn > 0.0:
							b.vel -= n * vn * 1.45
							b.vel *= 0.6
							b.pos -= n * (dist - wr + 0.05)
							b.on_ground = false
							r["hit_wall"] = true
							if fair_state == 0:
								fair_state = 1 if fair_angle else -1
								if fair_state == -1:
									r["foul"] = true
									r["foul_index"] = i + 1
			if gone and b.pos.y < -2.0:
				b.vel = Vector3.ZERO
				b.on_ground = true
			if not gone and BallPhysics.ground(b):
				if not landed:
					landed = true
					r["first_bounce"] = i + 1
					if fair_state == 0 and dist > BASE_DIST:
						fair_state = 1 if fair_angle else -1
						if fair_state == -1:
							r["foul"] = true
							r["foul_index"] = i + 1
			if fair_state == 0:
				if b.pos.z > 0.6 and b.vel.z > 0.0:
					fair_state = -1
					r["foul"] = true
					r["foul_index"] = i + 1
				elif landed and (dist > BASE_DIST or b.vel.length() < 0.3):
					fair_state = 1 if fair_angle else -1
					if fair_state == -1:
						r["foul"] = true
						r["foul_index"] = i + 1
		i += 1
		samples.append(b.pos)
		if fair_state == 1 and r["fair_index"] < 0:
			r["fair_index"] = i
		if b.on_ground and b.vel.length() < 0.05 and r["stop_index"] < 0:
			r["stop_index"] = i
			break
	r["samples"] = samples
	r["fair_state"] = fair_state
	return r


## 某個取樣時球是不是還算界內未定／界內（界外確定之後就是死球）。
static func _live_at(path: Dictionary, i: int) -> bool:
	return not path["foul"] or i < int(path["foul_index"])


# ---------------------------------------------------------------- 接球

## 找出每位野手最早能碰到球的取樣點，回傳 {fielder, index, air, margin, dive}；沒有人碰得到回傳空字典。
## from_index：從哪個取樣開始找（球被漏接之後重新找）。delays：各野手額外的延遲（剛漏接、剛飛撲）。
static func _intercept(path: Dictionary, fielders: Array[Vector3], from_index: int, delays: Array[float], allow_dive: bool) -> Dictionary:
	var samples: PackedVector3Array = path["samples"]
	var fb: int = path["first_bounce"]
	var end := samples.size()
	if path["home_run"]:
		end = mini(end, int(path["hr_index"]))
	if path["ground_rule"]:
		end = mini(end, int(path["stop_index"]))
	if path["foul"]:
		end = mini(end, int(path["foul_index"]) + FOUL_CHASE)    # 之後的路徑只給畫面用
	var best := {}
	# 取樣在球停下來時就結束；比球停下來還晚跑到的野手要另外算（觸擊、軟弱滾地球）
	var rests: bool = int(path["stop_index"]) >= 0 and not path["ground_rule"] and not path["home_run"] \
		and end == samples.size() and _live_at(path, end - 1)
	for f in fielders.size():
		var k: Dictionary = fielder_def(f)
		var p0 := fielders[f]
		var reached := false
		for i in range(maxi(from_index, 1), end):
			var q := samples[i]
			var air := fb < 0 or i < fb
			if not air and not _live_at(path, i):
				break
			var t := i * DT
			if not best.is_empty() and t >= float(best["t"]):
				break
			var limit := CATCH_HEIGHT if air else FIELD_HEIGHT
			if q.y > limit:
				continue
			var dist := Vector2(q.x - p0.x, q.z - p0.z).length()
			if dist > 140.0:
				continue
			if air and Vector2(q.x, q.z).length() > FieldBuilder.outer_wall_radius(rad_to_deg(atan2(q.x, -q.z))) - 0.4:
				continue
			var reach: float = k["reach"]
			var tr := maxf(delays[f] + float(k["react"]), MIN_REACT) + (0.0 if air or f != C else CATCHER_RISE) + run_time(maxf(0.0, dist - reach), k["vmax"], k["acc"])
			var dive := false
			if tr > t and allow_dive and air:
				var td := maxf(delays[f] + float(k["react"]), MIN_REACT) + run_time(maxf(0.0, dist - reach - DIVE_REACH), k["vmax"], k["acc"])
				if td <= t:
					tr = td
					dive = true
			if tr <= t:
				reached = true
				# 接殺之外，界外的滾地球不用處理
				if air or _live_at(path, i):
					best = {"fielder": f, "index": i, "t": t, "air": air, "margin": t - tr, "dive": dive}
				break
		if not reached and rests and end - 1 >= from_index:
			var q := samples[end - 1]
			var dist := Vector2(q.x - p0.x, q.z - p0.z).length()
			var tr := maxf(delays[f] + float(k["react"]), MIN_REACT) + (CATCHER_RISE if f == C else 0.0) + run_time(maxf(0.0, dist - float(k["reach"])), k["vmax"], k["acc"])
			tr = maxf(tr, (end - 1) * DT)
			if best.is_empty() or tr < float(best["t"]):
				best = {"fielder": f, "index": end - 1, "t": tr, "air": false, "margin": 0.3, "dive": false}
	return best


# ---------------------------------------------------------------- 主流程

## 模擬一個打進場內的球。
## bases：一二三壘上跑者的 id（-1 空壘）；batter：打者 id；outs：目前出局數；side：打者左右打。
## 回傳的字典給畫面播放與更新比賽狀態用，欄位見檔案最後的 _finish。
## steal：擊球時正在盜壘的跑者 {"from": 壘號, "start": 起跑時間（相對擊球，負的）}，沒有就給空字典。
## bunt：這球是觸擊；bunt_shown：投手出手前就擺出觸擊姿勢（內野已經前壓）。
## start：野手實際站的位置（9 個，畫面上正在前壓或回位時用），空的就用標準站位。
## force：玩家在關鍵時刻的操作結果，沒給的 key 照原本的機率決定。
##   "catch"（bool）飛撲有沒有接到；"throw"（bool）驚險傳球是不是又快又準；
##   "send"（bool）外野安打時領先的跑者要不要多衝一個壘（有給這個 key 跑者就不會自己冒險）。
## 用同一個 rng 狀態、不同的 force 重算，關鍵時刻之前的部分會完全一樣。
## 這球有關鍵時刻時 play 會多出 catch_moment / throw_moment / send_option（欄位見 MOMENT 註解）。
static func simulate(pos: Vector3, vel: Vector3, spin: Vector3, bases: Array[int], batter: int, outs: int, side: int, rng: RandomNumberGenerator, steal := {}, bunt := false, bunt_shown := false, start: Array[Vector3] = [], force := {}) -> Dictionary:
	var path := simulate_path(pos, vel, spin)
	var fielders := start.duplicate() if start.size() == 9 else alignment(side, bunt_shown)
	var play := _new_play(path, fielders)
	var samples: PackedVector3Array = path["samples"]
	var ev := vel.length()
	var la := rad_to_deg(asin(clampf(vel.y / maxf(ev, 0.01), -1.0, 1.0)))
	play["la"] = la

	if path["home_run"]:
		_home_run(play, bases, batter, path)
		return _finish(play)

	var delays: Array[float] = []
	delays.resize(9)
	delays.fill(0.0)
	if bunt_shown:
		for f in [P, C, B1, B3]:
			delays[f] = -0.2    # 早就在等觸擊，球一碰到棒子就衝
	var catch := _intercept(path, fielders, 1, delays, true)
	var dropped := false
	if not catch.is_empty() and catch["air"]:
		var f: int = catch["fielder"]
		var p_catch := 0.995 if catch["margin"] > 0.3 else lerpf(0.6, 0.995, float(catch["margin"]) / 0.3)
		if catch["dive"]:
			p_catch = DIVE_CATCH + float(fielder_def(f)["dive"])
		play["fielder"] = f
		play["dive"] = catch["dive"]
		var caught := rng.randf() < p_catch
		if catch["dive"]:
			play["catch_moment"] = {"t": catch["t"], "fielder": f}
			caught = force.get("catch", caught)
		if caught:
			_fly_out(play, catch, bases, batter, outs, path, la, steal)
			return _finish(play)
		dropped = true
		play["dropped"] = f
		play["drop_time"] = catch["t"]
		play["drop_index"] = catch["index"]
		play["error"] = not catch["dive"] and catch["margin"] > 0.25
		var after_drop: Array[Vector3] = fielders.duplicate()
		var dq := samples[int(catch["index"])]
		after_drop[f] = Vector3(dq.x, 0.0, dq.z)
		var react: float = fielder_def(f)["react"]
		delays[f] = float(catch["t"]) + (1.0 if catch["dive"] else 0.5) - react
		catch = _intercept(path, after_drop, int(catch["index"]) + 1, delays, false)
		play["after_drop"] = after_drop
	if path["foul"] and (catch.is_empty() or int(catch["index"]) >= int(path["foul_index"])):
		play["result"] = "foul"
		play["desc"] = "界外球"
		play["end_time"] = float(path["foul_index"]) * DT + 1.0
		play["ball_end"] = samples.size() - 1    # 讓球自己落地或飛進看台，不要停在半空中
		if not steal.is_empty():
			var sb: int = steal["from"]
			var back := _back_run(bases[sb - 1], sb, steal, 0.4)
			play["runners"] = [back]
			play["end_time"] = maxf(float(play["end_time"]), float(back["arrive"]) + 0.3)
		return _finish(play)
	if path["ground_rule"] and (catch.is_empty() or int(catch["index"]) >= int(path["stop_index"])):
		_ground_rule(play, bases, batter, path)
		return _finish(play)
	if catch.is_empty():
		# 理論上不會發生（球停下來一定有人撿得到），保險起見當成一壘安打
		catch = {"fielder": CF, "index": samples.size() - 1, "t": (samples.size() - 1) * DT, "air": false, "margin": 1.0, "dive": false}
	_fielded(play, catch, bases, batter, outs, path, rng, dropped, steal, BUNT_DELAY if bunt else BATTER_DELAY, force)
	return _finish(play)


static func _new_play(path: Dictionary, fielders: Array[Vector3]) -> Dictionary:
	return {
		"path": path,
		"fielders": fielders,
		"fielder": -1,          # 第一個碰到球的野手
		"field_time": -1.0,
		"field_index": -1,
		"field_pos": Vector3.ZERO,
		"dive": false,
		"dropped": -1,
		"error": false,
		"moves": [],            # 野手跑位：{fielder, to, start, arrive}
		"throws": [],           # 傳球：{from, to, t0, t1, by, to_fielder}
		"runners": [],          # 跑者：{id, from, to, start, arrive, out, out_time, scored, standing}
		"outs": 0,
		"runs": 0,
		"bases_after": [-1, -1, -1] as Array[int],
		"result": "",           # single / double / triple / hr / out / dp / fc / error / foul / sac_fly
		"desc": "",
		"notation": "",
		"hit": false,
		"end_time": 3.0,
		"ball_end": -1,         # 球沿路徑播到第幾個取樣為止（之後跟著野手／傳球）
		"la": 0.0,
	}


static func _home_run(play: Dictionary, bases: Array[int], batter: int, path: Dictionary) -> void:
	var t0 := float(path["hr_index"]) * DT * 0.5
	var runners: Array = []
	var order := [2, 1, 0]
	for b in order:
		if bases[b] >= 0:
			runners.append(_trot(bases[b], b + 1, 4, t0 * 0.6))
	runners.append(_trot(batter, 0, 4, t0))
	play["runners"] = runners
	play["runs"] = runners.size()
	play["result"] = "hr"
	play["hit"] = true
	play["desc"] = ["陽春全壘打", "兩分全壘打", "三分全壘打", "滿貫全壘打！"][runners.size() - 1]
	var last: float = 0.0
	for r in runners:
		last = maxf(last, float(r["arrive"]))
	play["end_time"] = minf(last + 0.5, float(path["hr_index"]) * DT + 3.2)
	play["ball_end"] = (path["samples"] as PackedVector3Array).size() - 1


## 保送：打者慢跑上一壘，被迫進壘的跑者各推進一個壘。只有跑者，沒有球。
static func walk_play(bases: Array[int], batter: int, start := 0.3) -> Dictionary:
	var runners: Array = [_trot(batter, 0, 1, start, 4.5)]
	var forced := true
	for b in 3:
		forced = forced and bases[b] >= 0
		if forced:
			runners.append(_trot(bases[b], b + 1, b + 2, start, 4.5))
	return _no_ball_play("walk", runners, true)


## 觸身球：跟保送一樣推進，打者先痛一下才起跑。steal 是正在盜壘的跑者（{"from", "start"}），沒被迫進壘就要回原壘。
static func hbp_play(bases: Array[int], batter: int, steal := {}) -> Dictionary:
	var play := walk_play(bases, batter, 0.9)
	play["result"] = "hbp"
	if not steal.is_empty():
		var from: int = steal["from"]
		var forced: bool = play["runners"].any(func(r: Dictionary) -> bool: return int(r["from"]) == from)
		if not forced:
			play["runners"].append(_back_run(bases[from - 1], from, steal, 0.3))
	return play


## 死球而且沒有人進壘（例如揮棒時球打到身體）：盜壘的跑者回原壘。
static func dead_ball_play(bases: Array[int], steal: Dictionary) -> Dictionary:
	var from: int = steal["from"]
	return _no_ball_play("dead", [_back_run(bases[from - 1], from, steal, 0.3)], false)


## 只有跑者在動、沒有球的 play。walk：打者要跑向一壘。
static func _no_ball_play(result: String, runners: Array, walk: bool) -> Dictionary:
	return {"walk": walk, "runners": runners, "fielder": -1, "field_time": -1.0, "throws": [], "moves": [],
		"path": {"samples": PackedVector3Array([Vector3.ZERO])}, "ball_end": 0, "result": result, "end_time": 3.0}


## 牽制：投手在 t = 0 開始轉身傳 base 壘（1 或 2）。跑者大多來得及撲回去；偶爾被抓到重心在外（離壘大、反應慢）就出局，
## 也偶爾傳太偏讓跑者多跑一個壘。lean_chance：跑者重心在外的機率（準備盜壘的跑者比較高）。
static func pickoff_play(bases: Array[int], base: int, side: int, rng: RandomNumberGenerator, lean_chance := 0.08, start: Array[Vector3] = []) -> Dictionary:
	var fielders := start.duplicate() if start.size() == 9 else alignment(side)
	fielders[P] = Vector3(0, 0, FieldBuilder.RUBBER_Z)
	var leaning := rng.randf() < lean_chance
	var lead := (LEAD + rng.randf() * 0.6 if base == 1 else LEAD + 1.8) + (1.2 if leaning else 0.0)
	var react := 0.7 if leaning else 0.2
	var bp := base_pos(base)
	var from_pos: Vector3 = fielders[P] + Vector3(0, 1.8, 0)
	var t0 := 0.35
	var t1 := t0 + throw_time(from_pos, bp, fielder_def(P)["throw"])
	var wild := rng.randf() < 0.04
	var cover := B1 if base == 1 else SS
	var runner := {"id": bases[base - 1], "from": base, "to": base, "start": -10.0, "arrive": react + lead / 7.0,
		"out": false, "out_time": -1.0, "scored": false, "lead": lead, "back": lead, "turn": react - 0.25}
	var after: Array[int] = bases.duplicate()
	var result := "pickoff_safe"
	var desc := "牽制：跑者安全回壘"
	var outs := 0
	var runners: Array = []
	if wild and bases[base] < 0:
		result = "pickoff_error"
		desc = "牽制暴傳！跑者上到%s" % ("二壘" if base == 1 else "三壘")
		runner = _run(bases[base - 1], base, base + 1, t1 + 0.3, lead * 0.5)
		after[base] = bases[base - 1]
		after[base - 1] = -1
	elif t1 + TAG_TIME < float(runner["arrive"]):
		result = "pickoff_out"
		desc = "牽制出局！"
		outs = 1
		runner["out"] = true
		runner["out_time"] = t1 + TAG_TIME
		after[base - 1] = -1
	runners.append(runner)
	for b in 3:
		if bases[b] >= 0 and b != base - 1:
			runners.append(_hold(bases[b], b + 1))
	var cover_at := bp + (Vector3(0, 0, -19.4) - bp).normalized() * 0.5
	var target := bp + Vector3(0, 0.5, 0)
	if result == "pickoff_error":
		target = bp + (bp - fielders[P]).normalized() * 14.0 + Vector3(0, 0.3, 0)
	return {
		"throw_play": true, "path": {"samples": PackedVector3Array([from_pos])}, "fielders": fielders,
		"fielder": P, "field_time": 0.0, "field_index": 0, "field_pos": from_pos, "ball_end": 0,
		"dive": false, "dropped": -1, "error": result == "pickoff_error",
		"moves": [{"fielder": P, "from": fielders[P], "to": fielders[P], "start": 0.0, "arrive": 0.0, "role": "field"},
			_cover_by(cover, fielders[cover], cover_at, -1.0, t1)],
		"throws": [{"from": from_pos, "to": target, "t0": t0, "t1": t1, "by": P, "to_fielder": cover}],
		"runners": runners, "outs": outs, "runs": 0, "bases_after": after,
		"result": result, "desc": desc, "sub": "", "notation": "PO", "hit": false,
		"end_time": maxf(t1, _last_arrival(runners)) + 1.0,
	}


## 盜壘中的跑者在 turn 秒停下來折返原壘的紀錄。squad 看到 "back" 就照「先往前跑、再往回跑」播。
static func _back_run(id: int, base: int, steal: Dictionary, turn: float) -> Dictionary:
	return _retreat(id, base, float(steal["start"]), LEAD if base == 1 else STEAL3_LEAD, turn)


## 跑者在 start 從離壘 lead 公尺的地方往下一個壘跑，turn 秒時停下來折返原壘。
static func _retreat(id: int, base: int, start: float, lead: float, turn: float) -> Dictionary:
	var d0 := minf(BASE_DIST, lead + run_dist(maxf(0.0, turn - start), _vmax(id), RUN_ACC))
	return {"id": id, "from": base, "to": base, "start": start, "arrive": turn + 0.25 + d0 / 7.0,
		"out": false, "out_time": -1.0, "scored": false, "lead": lead, "back": d0, "turn": turn}


## 盜壘跑者的起跑時間，相對投手出手（負的 = 出手前就跑了）。
static func steal_jump(rng: RandomNumberGenerator) -> float:
	return -0.95 + rng.randf() * 0.3


## 盜壘：捕手在 t = 0 接到球。from 是盜壘跑者所在的壘（1 或 2），start 是他相對接球的起跑時間（負的）。
## catch_pos 是捕手接球的位置；wild 代表球投偏了，捕手要多花一點時間。
static func steal_play(bases: Array[int], from: int, start: float, side: int, catch_pos: Vector3, wild: bool, rng: RandomNumberGenerator) -> Dictionary:
	var fielders := alignment(side)
	var to := from + 1
	var lead := LEAD if from == 1 else STEAL3_LEAD
	var runner := _run(bases[from - 1], from, to, start, lead)
	var cover := B3 if to == 3 else (SS if side > 0 else B2)
	var bp := base_pos(to)
	var cover_at := bp + (Vector3(0, 0, -19.4) - bp).normalized() * 0.5
	var transfer := CATCHER_TRANSFER + rng.randf() * 0.2 + (0.12 if wild else 0.0)
	var from_pos := catch_pos + Vector3(0, 0.6, 0)
	var t1 := transfer + throw_time(from_pos, bp, fielder_def(C)["throw"]) + rng.randfn(0.0, 0.06)
	var tag := t1 + TAG_TIME
	var out := tag < float(runner["arrive"])
	if out:
		runner["out"] = true
		runner["out_time"] = tag
	var runners: Array = [runner]
	for b in 3:
		if bases[b] >= 0 and b != from - 1:
			runners.append(_hold(bases[b], b + 1))
	var after: Array[int] = bases.duplicate()
	after[from - 1] = -1
	if not out:
		after[to - 1] = bases[from - 1]
	var cover_move := _cover_by(cover, fielders[cover], cover_at, -0.4, t1)
	var catcher_move := {"fielder": C, "from": fielders[C], "to": fielders[C], "start": 0.0, "arrive": 0.0, "role": "field"}
	var base_name := "二壘" if to == 2 else "三壘"
	return {
		"throw_play": true, "path": {"samples": PackedVector3Array([catch_pos])}, "fielders": fielders,
		"fielder": C, "field_time": 0.0, "field_index": 0, "field_pos": catch_pos, "ball_end": 0,
		"dive": false, "dropped": -1, "error": false,
		"moves": [catcher_move, cover_move],
		"throws": [{"from": from_pos, "to": bp + Vector3(0, 0.5, 0), "t0": transfer, "t1": t1, "by": C, "to_fielder": cover}],
		"runners": runners, "outs": 1 if out else 0, "runs": 0, "bases_after": after,
		"result": "cs" if out else "sb", "desc": ("盜%s失敗" if out else "盜%s成功") % base_name, "sub": "",
		"notation": ("CS" if out else "SB") + str(to), "hit": false,
		"end_time": maxf(tag, float(runner["arrive"])) + 1.2,
	}


static func _trot(id: int, from: int, to: int, start: float, speed := HR_TROT) -> Dictionary:
	var d := (to - from) * BASE_DIST
	return {"id": id, "from": from, "to": to, "start": start, "arrive": start + d / speed, "out": false,
		"out_time": -1.0, "scored": to == 4, "speed": speed}


static func _ground_rule(play: Dictionary, bases: Array[int], batter: int, path: Dictionary) -> void:
	var t: float = float(path["stop_index"]) * DT
	var runners: Array = []
	var after: Array[int] = [-1, -1, -1]
	var runs := 0
	for b in [2, 1, 0]:
		if bases[b] >= 0:
			var to := mini(b + 3, 4)
			runners.append(_run(bases[b], b + 1, to, 0.0, LEAD))
			if to == 4:
				runs += 1
			else:
				after[to - 1] = bases[b]
	runners.append(_run(batter, 0, 2, BATTER_DELAY, 0.0))
	after[1] = batter
	play["runners"] = runners
	play["runs"] = runs
	play["bases_after"] = after
	play["result"] = "double"
	play["hit"] = true
	play["desc"] = "場地規則二壘安打"
	play["end_time"] = maxf(t + 1.5, _last_arrival(runners) + 0.6)
	play["ball_end"] = int(path["stop_index"])


## 每個跑者（id）的腳程倍率，乘在極速上；沒列的是 1.0。由呼叫端在模擬之前設好。
static var runner_speed := {}


static func _vmax(id: int) -> float:
	return RUN_VMAX * float(runner_speed.get(id, 1.0))


## 跑者紀錄。lead：出發時已經離壘多遠；speed 只用在全壘打繞壘。
static func _run(id: int, from: int, to: int, start: float, lead: float) -> Dictionary:
	var arrive := _arrive(from, to, start, lead, id)
	return {"id": id, "from": from, "to": to, "start": start, "arrive": arrive, "out": false,
		"out_time": -1.0, "scored": to == 4, "lead": lead}


## 跑者 id 從 from 出發，跑到 to 壘的時間。
static func _arrive(from: int, to: int, start: float, lead: float, id: int) -> float:
	if to <= from:
		return start
	var d := maxf(0.0, (to - from) * BASE_DIST - lead)
	return start + run_time(d, _vmax(id), RUN_ACC) + maxi(0, to - from - 1) * TURN_PENALTY


static func _last_arrival(runners: Array) -> float:
	var t := 0.0
	for r in runners:
		t = maxf(t, float(r["out_time"]) if r["out"] else float(r["arrive"]))
	return t


## 誰去補哪個壘（索引 0 = 本壘），一個人只補一個壘。平常一壘手補一壘、二游看球往哪邊決定誰補二壘、三壘手補三壘、
## 捕手守本壘；busy 是去處理球或正趴在地上的人，他的壘由名單上的下一個人補（例如一壘手去接球就換投手）。
static func _coverage(busy: Array, spray: float) -> Array[int]:
	var mid := [SS, B2] if spray > 0.0 else [B2, SS]
	var lists := {1: [B1, P, B2], 2: mid + [P], 0: [C, P, B1], 3: [B3, SS, P, B2]}
	var cov: Array[int] = [-1, -1, -1, -1]
	for b: int in lists:
		for who: int in lists[b] + [B2, SS, P, B1, B3, C]:
			if not busy.has(who) and not cov.has(who):
				cov[b] = who
				break
	return cov


## 補壘的人站的位置：壘包靠內野的那一側。
static func _cover_spot(base: int) -> Vector3:
	var b := base % 4
	var bp := base_pos(b)
	return bp + ((Vector3(0, 0, -19.4) - bp).normalized() * 0.6 if b != 0 else Vector3(0, 0, -0.6))


## 補壘的人什麼時候跑到壘上。
static func _cover_time(play: Dictionary, who: int, base: int) -> float:
	return float(_move(who, (play["fielders"] as Array[Vector3])[who], _cover_spot(base), COVER_DELAY, "cover")["arrive"])


## 處理球的野手停下來的位置：球前面一點，讓伸出去的手套剛好碰到球。
static func _field_spot(play: Dictionary) -> Vector3:
	var f: int = play["fielder"]
	var q: Vector3 = play["field_pos"]
	var from: Vector3 = (play["after_drop"] if f == int(play["dropped"]) else play["fielders"])[f]
	var back := Vector3(from.x - q.x, 0.0, from.z - q.z)
	return Vector3(q.x, 0.0, q.z) + back.normalized() * minf(float(fielder_def(f)["reach"]) * 0.6, back.length())


## 野手 f 在 field_time 拿到球、最快 release 出手，球要怎麼到 base 壘：傳給補位的人，或自己跑去踩壘（carry）比較快就自己踩。
## 補位的人還沒到就先抓著球，算準他踩到壘的時候球剛好到。回傳 {"t": 球到壘的時間, "t0": 出手（或起跑）的時間, "carry"}。
static func _ball_to_base(play: Dictionary, f: int, base: int, release: float) -> Dictionary:
	var k: Dictionary = fielder_def(f)
	var flight := throw_time(play["field_pos"], base_pos(base), k["throw"])
	var t := maxf(release + flight, _cover_time(play, play["cover"][base % 4], base))
	if f <= SS:
		var spot := _field_spot(play)
		var go := release - float(k["transfer"]) + CARRY_DELAY
		var d := spot.distance_to(_cover_spot(base))
		var on_foot := go + run_time(d, k["vmax"], k["acc"])
		if on_foot <= t:
			return {"t": on_foot, "t0": go, "carry": true}
	return {"t": t, "t0": t - flight, "carry": false}


## 牽制與盜壘的補位：平常在 delay 起跑，來不及在 by 之前到就提早起跑（跟投手套好的暗號、看到跑者動就跟著動）。
static func _cover_by(who: int, from: Vector3, to: Vector3, delay: float, by: float) -> Dictionary:
	var m := _move(who, from, to, delay, "cover")
	var late := maxf(0.0, float(m["arrive"]) - by)
	m["start"] -= late
	m["arrive"] -= late
	return m


## 自己踩壘的跑位紀錄。
static func _carry_move(play: Dictionary, base: int, way: Dictionary) -> Dictionary:
	return {"fielder": play["fielder"], "from": _field_spot(play), "to": _cover_spot(base), "start": way["t0"], "arrive": way["t"], "role": "carry"}


static func _fly_out(play: Dictionary, catch: Dictionary, bases: Array[int], batter: int, outs: int, path: Dictionary, la: float, steal := {}) -> void:
	var samples: PackedVector3Array = path["samples"]
	var f: int = catch["fielder"]
	var i: int = catch["index"]
	var t: float = catch["t"]
	var q := samples[i]
	play["field_time"] = t
	play["field_index"] = i
	play["field_pos"] = q
	play["ball_end"] = i
	play["outs"] = 1
	play["result"] = "out"
	var foul: bool = path["foul"] and i >= int(path["foul_index"]) or absf(rad_to_deg(atan2(q.x, -q.z))) > 45.0
	var what := "高飛球"
	if la < 18.0 and f != C:
		what = "平飛球"
	elif f <= SS and la > 50.0:
		what = "內野高飛球"
	if foul:
		what = "界外飛球"
	play["desc"] = "%s%s接殺" % [POS_NAMES[f], "飛撲" if catch["dive"] else ""]
	play["sub"] = what
	play["notation"] = ("L" if what == "平飛球" else "F") + str(f + 1)
	var runners: Array = []
	var after: Array[int] = bases.duplicate()
	var runs := 0
	var k: Dictionary = fielder_def(f)
	var throw_target := -1
	var sb: int = int(steal["from"]) - 1 if not steal.is_empty() else -1
	var doubled_off := false
	var release := t + float(k["transfer"])
	var cov := _coverage([f], 0.0)
	play["cover"] = cov
	if sb >= 0:
		# 盜壘中的跑者看到球被接要折返原壘，球先回到就是雙殺
		var back := _back_run(bases[sb], sb + 1, steal, minf(t, 1.0))
		var ball_back: float = _ball_to_base(play, f, sb + 1, release)["t"] + TAG_TIME
		if outs + 1 < 3 and ball_back < float(back["arrive"]):
			back["out"] = true
			back["out_time"] = ball_back
			doubled_off = true
			after[sb] = -1
			play["outs"] = 2
			throw_target = sb + 1
		runners.append(back)
	# 飛撲接到的球：接到之前跑者照「球會落地」在跑（跟沒接到的結果一樣），接到才折返，來不及回去觸壘再跑
	var dive: bool = catch["dive"]
	var jumps := _jumps(bases, outs, path, la, steal)
	var stay := func(b: int) -> Dictionary:
		if dive:
			return _retreat(bases[b], b + 1, jumps["starts"][b], jumps["leads"][b], t)
		return _hold(bases[b], b + 1)
	# 觸壘後進壘：只有外野夠深的飛球、出局數還沒滿才有機會
	if outs + 1 < 3 and not doubled_off:
		var blocked := 5
		for b in [2, 1, 0]:
			if bases[b] < 0:
				continue
			if b == sb:
				blocked = b + 1
				continue
			var next: int = b + 2   # 壘號：一壘上的跑者下一個是二壘
			var r_t := _arrive(b + 1, next, t, 0.0, bases[b])
			var b_t: float = _ball_to_base(play, f, next, release)["t"]
			if next < blocked and r_t + SAFE_MARGIN < b_t and f >= LF and not dive:
				runners.append(_run(bases[b], b + 1, next, t, 0.0))
				after[b] = -1
				if next == 4:
					runs += 1
				else:
					after[next - 1] = bases[b]
				blocked = next
				if throw_target < 0:
					throw_target = next
			else:
				runners.append(stay.call(b))
				blocked = b + 1
	else:
		for b in 3:
			if bases[b] >= 0 and b != sb:
				runners.append(stay.call(b))
	var br := _run(batter, 0, 1, BATTER_DELAY, 0.0)
	br["out"] = true
	br["out_time"] = t
	br["jog"] = true
	runners.append(br)
	play["runners"] = runners
	play["runs"] = runs
	play["bases_after"] = after
	if runs > 0:
		play["result"] = "sac_fly"
		play["desc"] = "高飛犧牲打"
		play["sub"] = "%s接殺，三壘跑者回來得分" % POS_NAMES[f]
	if doubled_off:
		play["result"] = "dp"
		play["desc"] = "%s接殺雙殺" % POS_NAMES[f]
		play["sub"] = "盜壘的跑者來不及回壘"
	var t0 := release
	if f <= SS and not doubled_off:
		# 內野接殺：回傳給留在投手丘的投手；投手自己接到就不用傳
		if f != P:
			cov = _coverage([f, P], 0.0)
			play["cover"] = cov
			var mound: Vector3 = (play["fielders"] as Array[Vector3])[P]
			var tgt := mound + Vector3(0, 1.2, 0)
			play["moves"] = [_move(P, mound, mound, COVER_DELAY, "cover")]
			play["throws"] = [{"from": q, "to": tgt, "t0": t0, "t1": t0 + throw_time(q, tgt, k["throw"]), "by": f, "to_fielder": P}]
	else:
		var to_base := throw_target if throw_target > 0 else 2
		var way := _ball_to_base(play, f, to_base, release)
		t0 = way["t0"]
		if way["carry"]:
			play["moves"] = [_carry_move(play, to_base, way)]
		else:
			play["throws"] = [{"from": q, "to": base_pos(to_base) + Vector3(0, 1.2, 0), "t0": t0, "t1": way["t"], "by": f, "to_fielder": cov[to_base % 4]}]
	play["end_time"] = maxf(t0 + 1.6, _last_arrival(runners) + 0.6)


## 球落地的話三個壘上的跑者各自什麼時候起跑、起跑時離壘多遠：{"starts": Array[float], "leads": Array[float]}。
## 兩出局或被迫進壘的跑者一打出去就跑；高飛球（沒有兩出局）跑者先離壘一半，看到球落地才全速跑。
static func _jumps(bases: Array[int], outs: int, path: Dictionary, la: float, steal: Dictionary) -> Dictionary:
	var air_ball := int(path["first_bounce"]) > 0 and la > 12.0
	var land_t := float(path["first_bounce"]) * DT
	var forced: Array[bool] = [true, bases[0] >= 0, bases[0] >= 0 and bases[1] >= 0]
	var starts: Array[float] = [0.0, 0.0, 0.0]
	var leads: Array[float] = [LEAD, LEAD + 1.8, LEAD]   # 二壘跑者的第二次離壘比較大
	for b in 3:
		if air_ball and outs < 2:
			starts[b] = maxf(0.0, land_t - 0.9)
			leads[b] = 9.0 if forced[b] else 6.0
		elif outs == 2:
			starts[b] = -0.25    # 兩出局：投手出手就起跑
			leads[b] += 1.0
	if not steal.is_empty():
		var sb: int = int(steal["from"]) - 1
		starts[sb] = steal["start"]
		leads[sb] = LEAD if sb == 0 else STEAL3_LEAD
	return {"starts": starts, "leads": leads}


static func _hold(id: int, base: int) -> Dictionary:
	return {"id": id, "from": base, "to": base, "start": 0.0, "arrive": 0.0, "out": false, "out_time": -1.0,
		"scored": false, "lead": 0.0, "hold": true}


## 球落地之後被野手 f 拿到（或撿到）。決定傳哪裡、誰出局、每個跑者停在哪。
static func _fielded(play: Dictionary, catch: Dictionary, bases: Array[int], batter: int, outs: int, path: Dictionary, rng: RandomNumberGenerator, dropped: bool, steal := {}, batter_delay := BATTER_DELAY, force := {}) -> void:
	var samples: PackedVector3Array = path["samples"]
	var f: int = catch["fielder"]
	var i: int = catch["index"]
	var t: float = catch["t"]
	var q := samples[i]
	var k: Dictionary = fielder_def(f)
	var spray := rad_to_deg(atan2(q.x, -q.z))
	var infield := f <= SS
	var transfer: float = k["transfer"]
	var bobble := false
	if infield and not dropped and rng.randf() < (0.012 if catch["margin"] > 0.2 else 0.045):
		bobble = true
		transfer += 1.1
	play["fielder"] = f
	play["field_time"] = t
	play["field_index"] = i
	play["field_pos"] = q
	play["ball_end"] = i
	var cov := _coverage([f, play["dropped"]], spray)
	play["cover"] = cov
	var release := t + transfer

	# 每個跑者：出發時間與離壘距離。兩出局或被迫進壘的跑者一打出去就跑；
	# 高飛球（沒有兩出局）跑者先離壘一半，看到球落地才全速跑。
	var occupied: Array[bool] = [bases[0] >= 0, bases[1] >= 0, bases[2] >= 0]
	var forced: Array[bool] = [true, occupied[0], occupied[0] and occupied[1]]
	var jumps := _jumps(bases, outs, path, float(play["la"]), steal)
	var starts: Array[float] = jumps["starts"]
	var leads: Array[float] = jumps["leads"]

	var ball_at := func(base: int) -> float:
		return _ball_to_base(play, f, base, release)["t"]
	var runner_at := func(from: int, to: int) -> float:
		if from == 0:
			return _arrive(0, to, batter_delay, 0.0, batter)
		return _arrive(from, to, starts[from - 1], leads[from - 1], bases[from - 1])

	# 守備方決定第一個傳球：能封殺的最前面的跑者（含打者）；都來不及就不傳（或傳了也來不及）
	var target := -1      # 傳向的壘號
	var target_from := -1 # 被傳殺的跑者原本在哪（0 = 打者）
	var out_margin := 0.15
	if infield:
		for b in [2, 1, 0, -1]:
			var from: int = b + 1
			if from > 0 and (not occupied[b] or not forced[b]):
				continue
			var to: int = from + 1
			if ball_at.call(to) + out_margin < runner_at.call(from, to):
				target = to
				target_from = from
				break
		if target == 1 and bobble:
			target = -1

	var runners: Array = []
	var after: Array[int] = [-1, -1, -1]
	var runs := 0
	var new_outs := 0
	var throws: Array = []
	var desc := ""
	var sub := ""
	var notation := ""
	var result := ""

	if infield:
		# 傳一壘一定會傳（除非掉球），結果看誰先到；封殺前面的跑者則要有把握才傳
		if target < 0 and not bobble:
			target = 1
			target_from = 0
		var way := _ball_to_base(play, f, target, release) if target > 0 else {"t": -1.0, "t0": -1.0, "carry": false}
		var t_first: float = way["t"]
		var carry: bool = way["carry"]
		var jitter := rng.randf_range(-INFIELD_JITTER, INFIELD_JITTER)
		if carry or target != 1:
			jitter = 0.0    # 自己踩壘沒有傳球誤差；封殺前面的跑者有把握才傳，不受誤差影響
		# 只有傳一壘才會真的來不及；封殺前面的跑者是有把握（out_margin）才傳的
		if target == 1 and not carry and absf(t_first - runner_at.call(target_from, target)) < CLOSE_INFIELD:
			play["throw_moment"] = {"t": way["t0"], "fielder": f}
			if force.has("throw"):
				jitter = -CLOSE_INFIELD if force["throw"] else CLOSE_INFIELD
		# 球真正到壘的時間含傳球誤差，畫面照這個時間播，誰先到才會跟判定一致
		if target > 0:
			t_first = maxf(t_first + jitter, float(way["t0"]) + 0.05)
		var target_out: bool = target > 0 and t_first < runner_at.call(target_from, target)
		var dp := false
		var dp_time := -1.0
		if target_out and target >= 2 and outs + 1 < 3:
			var relay_from := f if carry else cov[target % 4]
			var relay_flight := throw_time(base_pos(target), base_pos(1), 32.0)
			var t_relay := maxf(t_first + 0.4 + relay_flight, _cover_time(play, cov[1], 1))
			var t_turn := t_relay - relay_flight
			if not play.has("throw_moment") and absf(t_relay - runner_at.call(0, 1)) < CLOSE_DP:
				play["throw_moment"] = {"t": t_turn, "fielder": relay_from}
				if force.has("throw"):
					t_relay = runner_at.call(0, 1) + (-0.05 if force["throw"] else 0.05)
			if t_relay < runner_at.call(0, 1):
				dp = true
				dp_time = t_relay
				throws.append({"from": base_pos(target) + Vector3(0, 1.2, 0), "to": base_pos(1) + Vector3(0, 1.2, 0),
					"t0": t_turn, "t1": t_relay, "by": relay_from, "to_fielder": cov[1]})
		if carry:
			(play["moves"] as Array).append(_carry_move(play, target, way))
		elif target > 0:
			throws.push_front({"from": q + Vector3(0, 1.0, 0), "to": base_pos(target) + Vector3(0, 1.2, 0), "t0": way["t0"],
				"t1": t_first, "by": f, "to_fielder": cov[target % 4]})
		# 球傳去別的壘之後，其他跑者要再被傳殺得多花一段時間
		var threat_at := func(x: int) -> float:
			if target > 0:
				return t_first + 0.35 + throw_time(base_pos(target), base_pos(x), 32.0)
			return ball_at.call(x)
		var limit := 5
		for b in [2, 1, 0, -1]:
			var from: int = b + 1
			if from > 0 and not occupied[b]:
				continue
			var id: int = batter if from == 0 else bases[b]
			var start: float = batter_delay if from == 0 else starts[b]
			var lead: float = 0.0 if from == 0 else leads[b]
			var to := from + 1 if (from == 0 or forced[b]) else from
			if (from == target_from and target_out) or (from == 0 and dp):
				var r := _run(id, from, to, start, lead)
				r["out"] = true
				r["out_time"] = t_first if from == target_from else dp_time
				runners.append(r)
				new_outs += 1
				limit = mini(limit, to)
				continue
			# 打者與被傳的跑者停在原本要去的壘，其他人看傳球去哪決定要不要多跑
			var greedy := from != 0 and from != target_from
			while greedy and to + 1 < limit and to + 1 <= 4 and _arrive(from, to + 1, start, lead, id) + SAFE_MARGIN < threat_at.call(to + 1):
				to += 1
			runners.append(_run(id, from, to, start, lead) if to != from else _hold(id, from))
			limit = 5 if to >= 4 else to
			if to >= 4:
				runs += 1
			else:
				after[to - 1] = id
		if outs + new_outs >= 3:
			runs = 0     # 第三個出局是封殺或打者在一壘前出局：跑回來的分不算
		if dp:
			result = "dp"
			desc = "雙殺打"
			notation = "%d-%d" % [f + 1, cov[1] + 1] if carry else "%d-%d-%d" % [f + 1, cov[target % 4] + 1, cov[1] + 1]
			sub = "%s滾地球 %s" % [POS_NAMES[f], notation]
		elif target == 1 and target_out:
			result = "out"
			desc = "%s滾地球出局" % POS_NAMES[f]
			notation = "%dU" % (f + 1) if carry else "%d-%d" % [f + 1, cov[1] + 1]
			if carry:
				sub = "%s自己踩壘" % POS_NAMES[f]
		elif target > 1 and target_out:
			result = "fc"
			desc = "野手選擇"
			notation = "%dU" % (f + 1) if carry else "%d-%d" % [f + 1, cov[target % 4] + 1]
			sub = ("%s自己踩%s封殺" if carry else "%s傳%s封殺") % [POS_NAMES[f], ["", "一壘", "二壘", "三壘", "本壘"][target]]
		elif bobble:
			result = "error"
			desc = "失誤上壘"
			sub = "%s漏接（E%d）" % [POS_NAMES[f], f + 1]
			play["error"] = true
		else:
			result = "single"
			desc = "內野安打"
			sub = "打者腳程比傳球快！"
	else:
		# 外野：跑者由前往後決定要跑幾個壘，偶爾會冒險多跑一個
		var limit := 5
		var risky := -1
		var risky_target := -1
		var offered := false
		var plan: Array = []
		for b in [2, 1, 0, -1]:
			var from: int = b + 1
			if from > 0 and not occupied[b]:
				continue
			var id: int = batter if from == 0 else bases[b]
			var start: float = batter_delay if from == 0 else starts[b]
			var lead: float = 0.0 if from == 0 else leads[b]
			var to: int = from + 1
			while to + 1 < limit and to + 1 <= 4 and _arrive(from, to + 1, start, lead, id) + SAFE_MARGIN < ball_at.call(to + 1):
				to += 1
			if to >= limit and limit <= 4:
				to = limit - 1
			to = maxi(to, from + (1 if from == 0 or forced[b] else 0))
			if risky < 0 and not offered and to + 1 < limit and to + 1 <= 4 and to + 1 >= 3:
				var gap: float = ball_at.call(to + 1) - _arrive(from, to + 1, start, lead, id)
				var go := gap > -0.25 and rng.randf() < 0.35
				if force.has("send"):
					go = false
					var deadline := minf(release, _arrive(from, to, start, lead, id) - 0.25)
					if gap > SEND_MAX_LATE and deadline > SEND_MIN_NOTICE:
						offered = true
						play["send_option"] = {"from": from, "to": to + 1, "deadline": deadline, "gap": gap}
						go = force["send"]
				if go:
					to += 1
					risky = from
					risky_target = to
			plan.append({"from": from, "to": to, "id": id, "start": start, "lead": lead})
			limit = 5 if to >= 4 else to
		# 外野回傳：有人衝就傳那個壘，否則傳到領先跑者要去的壘（只有打者就傳二壘）
		var throw_base := risky_target if risky >= 0 else clampi(int(plan[0]["to"]), 2, 4)
		var back_way := _ball_to_base(play, f, throw_base, release)
		var t_throw: float = back_way["t"]
		throws.append({"from": q + Vector3(0, 1.4, 0), "to": base_pos(throw_base) + Vector3(0, 1.2, 0), "t0": back_way["t0"],
			"t1": t_throw, "by": f, "to_fielder": cov[throw_base % 4]})
		for p in plan:
			var r := _run(p["id"], p["from"], p["to"], p["start"], p["lead"])
			if p["from"] == risky:
				var jitter := rng.randf_range(-OUTFIELD_JITTER, OUTFIELD_JITTER) - rng.randf_range(0.0, RUSHED_THROW_LOSS)
				if absf(float(r["arrive"]) - t_throw) < CLOSE_OUTFIELD:
					play["throw_moment"] = {"t": back_way["t0"], "fielder": f}
					if force.has("throw"):
						jitter = CLOSE_OUTFIELD if force["throw"] else -CLOSE_OUTFIELD
				# 傳偏了球就晚到，畫面也照晚到的時間播
				t_throw -= jitter
				throws[0]["t1"] = t_throw
				if float(r["arrive"]) > t_throw:
					r["out"] = true
					r["out_time"] = t_throw + 0.15
					new_outs += 1
			runners.append(r)
			if not r["out"]:
				if int(p["to"]) >= 4:
					runs += 1
				else:
					after[int(p["to"]) - 1] = p["id"]
		# 被觸殺出局的是第三個出局時，比他晚回到本壘的分不算
		if outs + new_outs >= 3:
			var t3 := t_throw + 0.15
			runs = 0
			for r in runners:
				if r["scored"] and not r["out"] and float(r["arrive"]) < t3:
					runs += 1
		play["runners"] = runners
		var batter_to := 0
		for r in runners:
			if r["id"] == batter and r["from"] == 0:
				# 打者衝下一個壘被觸殺：照規則記成他安全抵達的最後一個壘
				batter_to = int(r["to"]) if not r["out"] else int(r["to"]) - 1
		var field := _field_name(spray)
		match batter_to:
			1: result = "single"
			2: result = "double"
			3: result = "triple"
			4: result = "hr"
			_: result = "single"
		desc = {"single": "%s安打", "double": "%s二壘安打", "triple": "%s三壘安打", "hr": "場內全壘打！"}[result]
		if "%s" in desc:
			desc = desc % field
		if dropped and play["error"]:
			result = "error"
			desc = "失誤"
			sub = "%s掉球（E%d）" % [POS_NAMES[int(play["dropped"])], int(play["dropped"]) + 1]
		elif risky >= 0:
			var who := "打者" if risky == 0 else "跑者"
			var base_name: String = ["", "一壘", "二壘", "三壘", "本壘"][risky_target]
			for r in runners:
				if r["from"] == risky:
					sub = ("%s衝%s被觸殺出局" if r["out"] else "%s衝上%s！") % [who, base_name]
		if dropped and not play["error"] and sub == "":
			sub = "%s飛撲沒接到" % POS_NAMES[int(play["dropped"])]
	play["throws"] = throws
	play["runners"] = runners
	play["outs"] = new_outs
	play["runs"] = runs
	play["bases_after"] = after
	play["result"] = result
	play["desc"] = desc
	if sub != "":
		play["sub"] = sub
	play["notation"] = notation
	play["hit"] = result in ["single", "double", "triple", "hr"]
	var end := maxf(release + 1.2, _last_arrival(runners) + 0.6)
	for th in throws:
		end = maxf(end, float(th["t1"]) + 0.8)
	play["end_time"] = end


static func _field_name(spray: float) -> String:
	if spray < -15.0:
		return "左外野"
	if spray > 15.0:
		return "右外野"
	return "中外野"


## 補上野手跑位。每筆 move：{fielder, from, to, start, arrive, role}，同一位野手可以有好幾段，依 start 排序。
## role：field（去接球）、dive（去接但掉了）、cover（補壘）、backup（外野手往球的方向補位）。
static func _finish(play: Dictionary) -> Dictionary:
	var fielders: Array[Vector3] = play["fielders"]
	var moves: Array = play["moves"]   # 自己踩壘、留在投手丘的投手已經先放進來了
	var f: int = play["fielder"]
	var cov: Array = play.get("cover", [])
	var used := {}
	for m in moves:
		used[m["fielder"]] = true
	var df: int = play["dropped"]
	if df >= 0:
		var dq: Vector3 = (play["after_drop"] as Array[Vector3])[df]
		moves.append(_move(df, fielders[df], dq, 0.0, "dive"))
		used[df] = true
	if f >= 0:
		var from := fielders[f]
		var start := 0.0
		if f == df:
			from = (play["after_drop"] as Array[Vector3])[df]
			start = float(play["drop_time"]) + 0.5
		moves.append(_move(f, from, _field_spot(play), start, "field"))
		used[f] = true
	if not cov.is_empty():
		for b in 4:
			var who: int = cov[b]
			if used.has(who):
				continue
			used[who] = true
			var spot := _cover_spot(b)
			if moves.any(func(m: Dictionary) -> bool: return m["role"] == "carry" and spot.is_equal_approx(m["to"])):
				spot = spot.move_toward(fielders[who], YIELD_DIST)   # 處理球的人自己來踩壘，補位的人讓出壘包
			moves.append(_move(who, fielders[who], spot, COVER_DELAY, "cover"))
	if f >= 0:
		var q: Vector3 = play["field_pos"]
		for o in [LF, CF, RF]:
			if used.has(o):
				continue
			moves.append(_move(o, fielders[o], fielders[o].lerp(Vector3(q.x, 0, q.z), 0.4), 0.2, "backup"))
	play["moves"] = moves
	return play


static func _move(who: int, from: Vector3, to: Vector3, delay: float, role: String) -> Dictionary:
	var k: Dictionary = fielder_def(who)
	var start := delay + float(k["react"])
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	return {"fielder": who, "from": from, "to": to, "start": start, "arrive": start + run_time(d, k["vmax"], k["acc"]), "role": role}
