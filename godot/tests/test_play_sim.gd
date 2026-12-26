extends SceneTree
## 守備、跑壘與比賽規則的自動測試。執行：godot --headless --path godot -s res://tests/test_play_sim.gd

const Squad := preload("res://scripts/game/squad.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")
const GameState := preload("res://scripts/sim/game_state.gd")

var failures := 0
var verbose := "--verbose" in OS.get_cmdline_user_args()


func _init() -> void:
	_test_routine_plays()
	_test_runners()
	_test_coverage()
	_test_no_midair_stop()
	_test_distribution()
	_test_steals()
	_test_moments()
	_test_runner_speed()
	_test_footwork()
	_test_game_state()
	_test_hit_by_pitch()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


## 畫面上的跑者：繞壘、衝過一壘、減速、滑壘和回休息區都是連續的，到壘的那一刻人就在壘包旁邊。
func _test_footwork() -> void:
	print("\n[footwork]")
	var squad := Squad.new()
	var fastest := 0.0
	var farthest := 0.0
	var runners := 0
	for i in 400:
		squad.batting = i % 2
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var bases: Array[int] = [7 if i % 2 == 0 else -1, 8 if i % 3 == 0 else -1, 9 if i % 5 == 0 else -1]
		var play := _play(rng.randf_range(50.0, 112.0), rng.randf_range(-15.0, 50.0), rng.randf_range(-44.0, 44.0), bases, i % 3, i)
		for r in play["runners"]:
			if r.get("hold", false):
				continue
			runners += 1
			var t := float(r["start"])
			var last := squad._runner_spot(play, r, t)
			while t < float(play["end_time"]) + 2.4:
				t += PlaySim.DT
				var now := squad._runner_spot(play, r, t)
				fastest = maxf(fastest, now.distance_to(last) / PlaySim.DT)
				last = now
			if not r["out"] and not r.has("back"):
				farthest = maxf(farthest, squad._runner_spot(play, r, r["arrive"]).distance_to(PlaySim.base_pos(r["to"])))
	squad.free()
	print("  %d runners: fastest %.1f m/s, at most %.2f m from the base on arrival" % [runners, fastest, farthest])
	expect(fastest < 13.5, "runners never jump")
	expect(farthest < 1.0, "runners are at the base when they arrive")


## 盜二壘大約七到八成會成功，盜三壘比較難；捕手接到偏掉的球時比較容易成功。
func _test_steals() -> void:
	print("\n[steals]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rates := []
	for setup in [[1, false], [2, false], [1, true]]:
		var from: int = setup[0]
		var safe := 0
		var bases: Array[int] = [-1, -1, -1]
		bases[from - 1] = 4
		for i in 400:
			var start := PlaySim.steal_jump(rng) - 0.45
			var p := PlaySim.steal_play(bases, from, start, 1, Vector3(0, 0.8, 1.0), setup[1], rng)
			if p["result"] == "sb":
				safe += 1
				expect_quiet(p["bases_after"][from] == 4 and p["bases_after"][from - 1] == -1, "safe runner moves up")
			else:
				expect_quiet(p["outs"] == 1 and p["bases_after"] == [-1, -1, -1], "caught runner is removed")
		rates.append(safe / 400.0)
	print("  steal 2B %.2f, steal 3B %.2f, steal 2B on a wild pitch %.2f" % rates)
	expect(rates[0] > 0.6 and rates[0] < 0.9, "stealing second succeeds most of the time")
	expect(rates[1] < rates[0] - 0.15, "stealing third is harder")
	expect(rates[2] > rates[0], "a pitch in the dirt helps the runner")
	var p2 := _play(95, -8, -20, [4, -1, -1], 0, 3)
	var bases: Array[int] = [4, -1, -1]
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 3
	var v := 95.0 / 2.23694
	var dir := Vector3(sin(deg_to_rad(-20.0)) * cos(deg_to_rad(-8.0)), sin(deg_to_rad(-8.0)), -cos(deg_to_rad(-20.0)) * cos(deg_to_rad(-8.0)))
	var running := PlaySim.simulate(Vector3(0.3, 0.9, -0.2), dir * v, Vector3.ZERO, bases, 9, 0, 1, rng2, {"from": 1, "start": -1.3})
	expect(p2["result"] == "dp" and running["result"] != "dp", "a running start breaks up the double play (%s → %s)" % [p2["result"], running["result"]])
	var picks := {}
	var prng := RandomNumberGenerator.new()
	prng.seed = 5
	var pb: Array[int] = [4, -1, -1]
	for i in 500:
		var po := PlaySim.pickoff_play(pb, 1, 1, prng)
		picks[po["result"]] = int(picks.get(po["result"], 0)) + 1
		if po["result"] == "pickoff_out":
			expect_quiet(po["outs"] == 1 and po["bases_after"] == [-1, -1, -1], "pickoff out removes the runner")
		elif po["result"] == "pickoff_error":
			expect_quiet(po["bases_after"] == [-1, 4, -1], "wild pickoff moves the runner up")
		else:
			expect_quiet(po["bases_after"] == [4, -1, -1], "safe pickoff keeps the runner")
	print("  pickoffs %s" % picks)
	expect(int(picks.get("pickoff_out", 0)) > 10 and int(picks.get("pickoff_out", 0)) < 75, "pickoffs catch a runner now and then")
	var sac := 0
	var bunt_hits := 0
	var brng := RandomNumberGenerator.new()
	brng.seed = 11
	for i in 200:
		var la := deg_to_rad(brng.randf_range(-25.0, 0.0))
		var sp := deg_to_rad(brng.randf_range(-30.0, 30.0))
		var bdir := Vector3(sin(sp) * cos(la), sin(la), -cos(sp) * cos(la))
		var bb: Array[int] = [4, -1, -1]
		var bp := PlaySim.simulate(Vector3(0, 0.8, -0.35), bdir * brng.randf_range(7.0, 12.0), Vector3(bdir.z, 0, -bdir.x).normalized() * 80.0,
			bb, 5, 0, 1, brng, {}, true, true)
		if bp["result"] == "out" and bp["bases_after"] == [-1, 4, -1]:
			sac += 1
		elif bp["hit"]:
			bunt_hits += 1
		expect_quiet(bp["field_time"] > 0.4, "nobody fields a bunt before reacting")
	print("  bunts with a runner on first: %d sacrifices, %d hits of 200" % [sac, bunt_hits])
	expect(sac > 140, "a fair bunt with the corners in usually moves the runner up")
	expect(bunt_hits < 40, "bunting for a hit against a charging infield rarely works")
	var fly := _steal_hit(95, 20, 25, 1)
	var back_ok: bool = fly["result"] == "out" and fly["bases_after"] == [4, -1, -1]
	for r in fly["runners"]:
		if r["id"] == 4:
			back_ok = back_ok and r.has("back") and not r["out"]
	expect(back_ok, "fly ball caught with the runner going → he gets back to first (%s %s)" % [fly["result"], fly["bases_after"]])
	var foul := _steal_hit(85, 30, 60, 1)
	expect(foul["result"] == "foul" and foul["runners"].size() == 1 and foul["runners"][0].has("back"), "foul ball sends the stealing runner back")


func _steal_hit(mph: float, la: float, spray: float, from: int) -> Dictionary:
	var bases: Array[int] = [-1, -1, -1]
	bases[from - 1] = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var v := mph / 2.23694
	var dir := Vector3(sin(deg_to_rad(spray)) * cos(deg_to_rad(la)), sin(deg_to_rad(la)), -cos(deg_to_rad(spray)) * cos(deg_to_rad(la)))
	return PlaySim.simulate(Vector3(0.3, 0.9, -0.2), dir * v, Vector3.ZERO, bases, 9, 0, 1, rng, {"from": from, "start": -1.3})


var _quiet_failed := {}


func expect_quiet(cond: bool, msg: String) -> void:
	if not cond and not _quiet_failed.has(msg):
		_quiet_failed[msg] = true
		expect(false, msg)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


## 依擊球初速（mph）、仰角、方向（度，正 = 右外野）產生擊球，回傳模擬結果。
func _play(mph: float, la: float, spray: float, bases: Array[int] = [-1, -1, -1], outs := 0, seed := 1, backspin := 220.0) -> Dictionary:
	var v := mph / 2.23694
	var dir := Vector3(sin(deg_to_rad(spray)) * cos(deg_to_rad(la)), sin(deg_to_rad(la)), -cos(deg_to_rad(spray)) * cos(deg_to_rad(la)))
	var vel := dir * v
	# 逆旋軸：垂直於水平飛行方向
	var spin := Vector3(dir.z, 0.0, -dir.x).normalized() * -backspin if la > 0.0 else Vector3(dir.z, 0.0, -dir.x).normalized() * 120.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var p := PlaySim.simulate(Vector3(0.3, 0.9, -0.2), vel, spin, bases, 9, outs, 1, rng)
	if verbose:
		print("    %.0f mph %.0f° %+.0f° → %s %s %s outs %d runs %d after %s" % [mph, la, spray, p["result"], p["desc"], p.get("sub", ""), p["outs"], p["runs"], p["bases_after"]])
	return p


func _test_routine_plays() -> void:
	print("單純的擊球")
	var gb := _play(85, -6, -14)
	expect(gb["result"] == "out" and gb["fielder"] == PlaySim.SS, "正面的游擊滾地球 → 游擊傳一壘出局 (%s %s)" % [gb["desc"], gb["notation"]])
	var popup := _play(80, 62, 8)
	expect(popup["result"] == "out" and int(popup["fielder"]) <= PlaySim.SS, "內野高飛 → 內野手接殺 (%s)" % popup["desc"])
	var fly := _play(92, 32, 2)
	expect(fly["result"] == "out" and fly["fielder"] == PlaySim.CF, "中外野正面高飛球 → 中外野手接殺 (%s)" % fly["desc"])
	var hr := _play(108, 28, -10)
	expect(hr["result"] == "hr" and hr["runs"] == 1, "108 mph 28° → 全壘打 (%s)" % hr["desc"])
	var gap := _play(102, 16, -22)
	expect(gap["hit"] and gap["result"] in ["double", "triple"], "左中外野強勁平飛 → 長打 (%s)" % gap["desc"])
	var liner := _play(98, 6, 22)
	expect(liner["hit"], "穿過一二壘間的平飛球 → 安打 (%s)" % liner["desc"])
	var foul := _play(85, 20, 70)
	expect(foul["result"] == "foul", "往一壘邊線外的球 → 界外 (%s)" % foul["desc"])
	var back := _play(70, 40, 160)
	expect(back["result"] in ["foul", "out"], "往後飛的球 → 界外或被捕手接殺 (%s)" % back["desc"])
	expect(float(gb["end_time"]) > 2.0 and float(gb["end_time"]) < 8.0, "滾地球的 play 長度合理 (%.1f s)" % gb["end_time"])


## 界外球和全壘打在換下一球之前，要嘛還在飛，要嘛已經落地或飛進看台，不能停在半空中。
func _test_no_midair_stop() -> void:
	print("球不會停在半空中")
	var balls := 0
	var stuck := 0
	for mph: float in [55.0, 75.0, 95.0, 110.0]:
		for la: float in [10.0, 30.0, 45.0, 60.0, 75.0, 85.0]:
			for spray in range(-170, 180, 20):
				var play := _play(mph, la, float(spray))
				if not play["result"] in ["foul", "hr"]:
					continue
				balls += 1
				var shown := float(play["end_time"]) + (3.0 if play["result"] == "hr" else 1.0)
				var last := Squad.ball_on_path(play, shown)
				if last.y > 0.5 and last.distance_to(Squad.ball_on_path(play, shown - 0.1)) < 0.05:
					stuck += 1
	expect(balls > 100 and stuck == 0, "%d 顆界外球和全壘打，停在半空中的有 %d 顆" % [balls, stuck])


func _test_runners() -> void:
	print("壘上有人")
	var dp := _play(100, -8, -12, [5, -1, -1], 0)
	expect(dp["result"] == "dp" and dp["outs"] == 2, "一壘有人、游擊正面強勁滾地球 → 雙殺 (%s %s)" % [dp["desc"], dp.get("sub", "")])
	var sac := _play(93, 34, -25, [-1, -1, 5], 0)
	expect(sac["outs"] == 1 and sac["runs"] == 1, "三壘有人、外野深遠飛球 → 高飛犧牲打 (%s)" % sac["desc"])
	var two_out := _play(93, 34, -25, [-1, -1, 5], 2)
	expect(two_out["outs"] == 1 and two_out["runs"] == 0, "兩出局的飛球 → 三出局，不能觸壘回來")
	var double := _play(102, 16, -22, [5, -1, -1], 2)
	expect(double["runs"] >= 1, "兩出局一壘有人、左中外野長打 → 跑者回來得分 (%s runs %d)" % [double["desc"], double["runs"]])
	var gr_force := _play(100, -8, -12, [5, 6, 7], 2)
	expect(gr_force["outs"] == 1 and gr_force["runs"] == 0, "兩出局滿壘、游擊滾地球封殺 → 三出局，不得分")
	var single := _play(95, 8, 30, [-1, 6, -1], 0)
	var scored := false
	for r in single["runners"]:
		if r["id"] == 6:
			scored = r["to"] >= 3
	expect(single["hit"] and scored, "二壘有人、一二壘間安打 → 跑者至少上三壘 (%s %s)" % [single["desc"], single.get("sub", "")])
	# 跑者紀錄要一致：出局的人有出局時間、到達時間不早於出發時間
	var ok := true
	for p in [dp, sac, double, gr_force, single]:
		for r in p["runners"]:
			if float(r["arrive"]) < float(r["start"]) - 0.001 or (r["out"] and float(r["out_time"]) < 0.0):
				ok = false
		for th in p["throws"]:
			if float(th["t1"]) <= float(th["t0"]):
				ok = false
	expect(ok, "跑者與傳球的時間順序合理")


## 野手 f 在 t 秒的位置，照 moves 播。
func _fielder_at(p: Dictionary, f: int, t: float) -> Vector3:
	var at: Vector3 = p["fielders"][f]
	var k := PlaySim.fielder_def(f)
	var moves: Array = p["moves"].filter(func(m: Dictionary) -> bool: return m["fielder"] == f and t >= float(m["start"]))
	moves.sort_custom(func(a, b): return float(a["start"]) < float(b["start"]))
	if not moves.is_empty():
		var m: Dictionary = moves[-1]
		var total := (m["to"] as Vector3).distance_to(m["from"])
		at = (m["from"] as Vector3).move_toward(m["to"], minf(total, PlaySim.run_dist(t - float(m["start"]), k["vmax"], k["acc"])))
	return at


## 球傳到的時候，接球的人一定已經在那裡；處理球的野手不會傳給自己。
func _test_coverage() -> void:
	print("補位")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var setups := [[-1, -1, -1], [5, -1, -1], [5, 6, -1], [-1, 6, -1], [5, 6, 7], [-1, -1, 7]]
	var throws := 0
	var absent := 0
	var to_self := 0
	var double_booked := 0
	var first := {"carry": 0, "pitcher": 0}
	for k in 1500:
		var bases: Array[int] = []
		bases.assign(setups[k % 6])
		var bunt := k % 10 == 0
		var mph := rng.randf_range(18.0, 40.0) if bunt else clampf(rng.randfn(88.0, 13.0), 40.0, 115.0)
		var la := rng.randf_range(-40.0, 5.0) if bunt else clampf(rng.randfn(4.0, 24.0), -60.0, 80.0)
		var p := _play(mph, la, rng.randf_range(-46.0, 46.0), bases, k % 3, k)
		for th in p["throws"]:
			throws += 1
			var at := _fielder_at(p, th["to_fielder"], th["t1"])
			if Vector2(at.x - th["to"].x, at.z - th["to"].z).length() > 1.7:
				absent += 1
			if th["by"] == th["to_fielder"]:
				to_self += 1
		var cov: Array = p.get("cover", [])
		for b in cov.size():
			if cov.count(cov[b]) > 1 or cov[b] == p["fielder"]:
				double_booked += 1
		if p["fielder"] == PlaySim.B1 and p["result"] == "out" and str(p["notation"]) in ["3U", "3-1"]:
			first["carry" if p["notation"] == "3U" else "pitcher"] += 1
	for k in 200:
		var base := 1 + k % 2
		var on: Array[int] = [-1, -1, -1]
		on[base - 1] = 5
		var steal := PlaySim.steal_play(on, base, PlaySim.steal_jump(rng) - 0.45, 1 if k % 4 < 2 else -1, Vector3(0, 0.8, 1.0), false, rng)
		for p in [PlaySim.pickoff_play(on, base, 1, rng), steal]:
			var th: Dictionary = p["throws"][0]
			var at := _fielder_at(p, th["to_fielder"], th["t1"])
			if p["result"] != "pickoff_error" and Vector2(at.x - th["to"].x, at.z - th["to"].z).length() > 1.7:
				absent += 1
	print("    %d 次傳球；一壘手處理的滾地球：自己踩壘 %d、傳給補位投手 %d" % [throws, first["carry"], first["pitcher"]])
	expect(absent == 0, "球到的時候接球的人都在壘上（%d 次不在）" % absent)
	expect(to_self == 0 and double_booked == 0, "不會傳給自己，一個人不會同時補兩個壘")
	expect(first["carry"] > 0 and first["pitcher"] > 0, "一壘手會自己踩壘，也會傳給補位的投手")


## 腳程：快腿比較早到一壘，盜壘成功率也跟著腳程走（倍率的範圍跟打線資料一樣是 0.96–1.04）。
func _test_runner_speed() -> void:
	print("腳程")
	var first := {}
	var steals := {}
	for speed: float in [0.96, 1.04]:
		PlaySim.runner_speed = {5: speed}
		first[speed] = float(PlaySim._run(5, 0, 1, PlaySim.BATTER_DELAY, 0.0)["arrive"])
		steals[speed] = 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for k in 400:
			var bases: Array[int] = [5, -1, -1]
			if PlaySim.steal_play(bases, 1, PlaySim.steal_jump(rng) - 0.45, 1, Vector3(0, 0.8, 1.0), false, rng)["result"] == "sb":
				steals[speed] += 1
	PlaySim.runner_speed = {}
	print("    跑到一壘：慢腿 %.2f 秒、快腿 %.2f 秒；400 次盜二壘成功：慢腿 %d、快腿 %d" % [first[0.96], first[1.04], steals[0.96], steals[1.04]])
	expect(first[1.04] < first[0.96] - 0.15, "快腿到一壘快 0.15 秒以上")
	expect(steals[0.96] > 100 and steals[1.04] < 380 and steals[1.04] > steals[0.96] + 100, "腳程明顯影響盜壘，但慢腿不是必死、快腿不是必成")


func _forced(k: int, mph: float, la: float, spray: float, bases: Array[int], force: Dictionary) -> Dictionary:
	var v := mph / 2.23694
	var dir := Vector3(sin(deg_to_rad(spray)) * cos(deg_to_rad(la)), sin(deg_to_rad(la)), -cos(deg_to_rad(spray)) * cos(deg_to_rad(la)))
	var spin := Vector3(dir.z, 0.0, -dir.x).normalized() * (-220.0 if la > 0.0 else 120.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = k
	return PlaySim.simulate(Vector3(0.3, 0.9, -0.2), dir * v, spin, bases, 9, 0, 1, rng, {}, false, false, [], force)


## 關鍵時刻：同一個亂數種子、不同的 force，時刻之前要一樣，結果要照 force 走。
func _test_moments() -> void:
	print("關鍵時刻")
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := 0
	var dives := 0
	var throws := 0
	var throw_matters := 0
	var sends := 0
	var send_safe := 0
	var ok := true
	var example := ""
	var worst_gap := 0.0
	for k in 1500:
		var mph := clampf(rng.randfn(88.0, 13.0), 40.0, 115.0)
		var la := clampf(rng.randfn(12.0, 26.0), -60.0, 80.0)
		var spray := rng.randf_range(-45.0, 45.0)
		var bases: Array[int] = [5, -1, -1]
		if k % 2 == 1:
			bases = [-1, 6, -1]
		var base := _forced(k, mph, la, spray, bases, {"send": false})
		if base["result"] == "foul":
			continue
		n += 1
		if base.has("catch_moment"):
			dives += 1
			var made := _forced(k, mph, la, spray, bases, {"catch": true})
			var missed := _forced(k, mph, la, spray, bases, {"catch": false})
			if made["dropped"] >= 0 or made["outs"] < 1 or missed["dropped"] < 0:
				ok = false
			if not is_equal_approx(float(made["catch_moment"]["t"]), float(missed["catch_moment"]["t"])):
				ok = false
			# 接球之前跑者的位置：接到跟沒接到的版本要對得上，畫面換過去才不會瞬移
			var before := float(base["catch_moment"]["t"]) - 0.2
			for r in made["runners"]:
				if not r.has("back"):
					continue
				for m in missed["runners"]:
					if m["id"] == r["id"] and m["from"] == r["from"]:
						var total := (int(m["to"]) - int(m["from"])) * PlaySim.BASE_DIST
						var apart := absf(Squad._back_dist(r, before) - Squad._runner_dist(m, before, total, m["lead"]))
						worst_gap = maxf(worst_gap, apart)
			if example == "" and int(base["catch_moment"]["fielder"]) >= PlaySim.LF:
				example = "%.0f,%.0f,%.0f seed %d t %.2f" % [mph, la, spray, k, base["catch_moment"]["t"]]
		if _forced(k, mph, la, spray, bases, {}).has("throw_moment"):
			throws += 1
			var strong := _forced(k, mph, la, spray, bases, {"throw": true})
			var weak := _forced(k, mph, la, spray, bases, {"throw": false})
			if strong["outs"] < weak["outs"]:
				ok = false
			if strong["outs"] > weak["outs"]:
				throw_matters += 1
			if weak["hit"] and not strong["hit"] and weak["result"] != "single":
				ok = false
		if base.has("send_option"):
			sends += 1
			var go := _forced(k, mph, la, spray, bases, {"send": true})
			var o: Dictionary = base["send_option"]
			var went := false
			for r in go["runners"]:
				if r["from"] == o["from"] and r["to"] == o["to"]:
					went = true
					if not r["out"]:
						send_safe += 1
			for r in base["runners"]:
				if r["from"] == o["from"] and r["to"] == o["to"]:
					ok = false
			if not went or not is_equal_approx(float(go["field_time"]), float(base["field_time"])):
				ok = false
	print("    %d 球：飛撲 %d、驚險傳球 %d（其中 %d 次傳球品質改變結果）、可以多衝 %d（衝了安全 %d）" % [n, dives, throws, throw_matters, sends, send_safe])
	print("    外野飛撲範例 %s" % example)
	expect(ok, "force 決定關鍵時刻的結果，時刻之前不變")
	expect(worst_gap < 1.5, "飛撲接到與沒接到，接球前跑者的位置一致（最多差 %.1f m）" % worst_gap)
	expect(dives > n * 0.03 and throws > n * 0.03 and sends > n * 0.03, "關鍵時刻出現得夠頻繁")
	expect(throw_matters == throws, "驚險傳球都由傳球品質決定 (%d / %d)" % [throw_matters, throws])
	expect(send_safe > sends * 0.25 and send_safe < sends * 0.75, "多衝一個壘是有賭注的選擇 (%d / %d)" % [send_safe, sends])


## 大量隨機擊球，結果的比例要接近真實比賽（大聯盟：打進場內的球打擊率約 .290–.330）。
func _test_distribution() -> void:
	print("隨機擊球的結果分布")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var counts := {}
	var hits := 0
	var n := 0
	for k in 300:
		var mph := clampf(rng.randfn(88.0, 13.0), 40.0, 115.0)
		var la := clampf(rng.randfn(12.0, 26.0), -60.0, 80.0)
		var spray := rng.randf_range(-48.0, 48.0)
		var p := _play(mph, la, spray, [-1, -1, -1], 0, k)
		if p["result"] == "foul":
			continue
		n += 1
		counts[p["result"]] = int(counts.get(p["result"], 0)) + 1
		if p["hit"]:
			hits += 1
	var babip := float(hits) / maxf(1.0, n)
	print("    %s  BABIP %.3f" % [counts, babip])
	expect(babip > 0.22 and babip < 0.45, "場內球打擊率在合理範圍 (%.3f)" % babip)
	expect(int(counts.get("out", 0)) > n * 0.4, "出局佔多數")
	expect(int(counts.get("double", 0)) > 0 and int(counts.get("hr", 0)) > 0, "有二壘安打也有全壘打")


func _test_game_state() -> void:
	print("比賽流程")
	var g := GameState.new(3)
	expect(g.batting_team() == GameState.AWAY and not g.player_batting(), "一局上：客隊（電腦）先攻")
	g.walk()
	g.next_batter()
	g.walk()
	g.next_batter()
	g.walk()
	g.next_batter()
	expect(g.bases == ([2, 1, 0] as Array[int]) and g.score[0] == 0, "連續三個保送 → 滿壘")
	g.walk()
	expect(g.score[0] == 1, "滿壘保送 → 擠回一分")
	g.apply_play(3, 0, [-1, -1, -1], false, false)
	expect(g.half_over(), "三出局 → 半局結束")
	expect(g.end_half() and not g.top and g.player_batting(), "換主隊（玩家）打擊")
	g.outs = 3
	g.end_half()
	expect(g.inning == 2 and g.top, "二局上")
	g.inning = 3
	g.outs = 3
	g.score = [1, 2]
	expect(not g.end_half() and g.game_over, "最後一局上半結束主隊領先 → 比賽結束，不打下半")
	var w := GameState.new(3)
	w.inning = 3
	w.top = false
	w.score = [2, 2]
	w.add_runs(1)
	expect(w.walkoff() and w.half_over(), "最後一局下半超前 → 再見")
	var tie := GameState.new(1)
	tie.outs = 3
	tie.end_half()
	tie.outs = 3
	expect(tie.end_half() and tie.inning == 2, "平手 → 延長賽")


func _test_hit_by_pitch() -> void:
	print("觸身球的跑壘")
	var ends := func(p: Dictionary) -> Dictionary:
		var out := {}
		for r in p["runners"]:
			out[int(r["from"])] = int(r["to"])
		return out
	expect(ends.call(PlaySim.hbp_play([-1, -1, -1], 0)) == {0: 1}, "壘上沒人 → 打者上一壘")
	expect(ends.call(PlaySim.hbp_play([5, 4, 3], 6)) == {0: 1, 1: 2, 2: 3, 3: 4}, "滿壘 → 每人推進一個壘，三壘跑者得分")
	expect(ends.call(PlaySim.hbp_play([-1, 4, -1], 6, {"from": 2, "start": -0.2})) == {0: 1, 2: 2}, "二壘跑者盜三壘、沒被迫進壘 → 回二壘")
	expect(ends.call(PlaySim.hbp_play([5, -1, -1], 6, {"from": 1, "start": -0.2})) == {0: 1, 1: 2}, "一壘跑者盜壘 → 被迫進壘上二壘")
	expect(ends.call(PlaySim.dead_ball_play([5, -1, -1], {"from": 1, "start": -0.2})) == {1: 1}, "揮棒時打到身體 → 死球，盜壘跑者回一壘")
