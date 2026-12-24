extends SceneTree
## 特殊模式（挑戰關卡等）的規則測試。執行：godot --headless --path godot -s res://tests/test_modes.gd

const GameState := preload("res://scripts/sim/game_state.gd")
const Rules := preload("res://scripts/cards/card_rules.gd")
const Challenge := preload("res://scripts/modes/challenge.gd")
const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")
const DerbyTargets := preload("res://scripts/game/derby_targets.gd")
const StarTeam := preload("res://scripts/modes/star_team.gd")
const Season := preload("res://scripts/modes/season.gd")
const Perks := preload("res://scripts/modes/perks.gd")
const Tour := preload("res://scripts/modes/tour.gd")
const TourSession := preload("res://scripts/modes/tour_session.gd")
const Parks := preload("res://scripts/modes/parks.gd")
const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

var failures := 0


func _init() -> void:
	_test_challenge_data()
	_test_challenge_rules()
	_test_progress()
	_test_perks()
	_test_tour()
	_test_parks()
	_test_career()
	_test_guest()
	_test_season()
	await process_frame    # 目標要真的在場景裡才有位置
	_test_derby_targets()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _begin(id: String) -> Array:
	var c := Challenge.new(Challenge.Data.LIST[Challenge.Data.find(id)])
	var g := GameState.new(c.innings())
	c.setup(g)
	return [c, g]


func _test_challenge_data() -> void:
	print("挑戰關卡資料")
	var ids := {}
	var bad: Array[String] = []
	for def: Dictionary in Challenge.Data.LIST:
		ids[def["id"]] = true
		var ok: bool = def["stars"].size() == 2 and not def["goal"].is_empty()
		for k: String in def["goal"]:
			ok = ok and Challenge.NAMES.has(k)
		for id: String in def.get("guests", []):
			ok = ok and Rules.is_batter(Rules.card(id))
		if def.has("pit"):
			ok = ok and Rules.is_pitcher(Rules.card(def["pit"]))
		var both := _begin(def["id"])
		var c: Challenge = both[0]
		var g: GameState = both[1]
		c.update(g)
		var line_sum := func(a: Array) -> int: return a.reduce(func(x: int, y: int) -> int: return x + y, 0)
		ok = ok and not c.finished and g.player_batting() == def["bat"] and line_sum.call(g.line[0]) == g.score[0] and line_sum.call(g.line[1]) == g.score[1]
		var on := g.bases.filter(func(b: int) -> bool: return b >= 0)
		ok = ok and not g.current_batter() in on and on.size() == def.get("bases", []).count(1)
		if not ok:
			bad.append(def["id"])
	expect(ids.size() == Challenge.Data.LIST.size(), "id 沒有重複")
	expect(bad.is_empty(), "每一關都能開局、開局時還沒分出勝負 %s" % [bad])
	expect(Challenge.Data.MILESTONES[-1] <= Challenge.Data.LIST.size() * 3, "星星獎勵拿得到")


func _test_challenge_rules() -> void:
	print("挑戰關卡判定")
	var a := _begin("walkoff")
	var c: Challenge = a[0]
	var g: GameState = a[1]
	c.tally("pa")
	g.apply_play(0, 2, [-1, -1, -1] as Array[int], true, false)
	c.update(g)
	expect(c.finished and c.success and c.stars() == ([true, true, false] as Array[bool]), "再見安打過關，拿到兩顆星")
	a = _begin("walkoff")
	g = a[1]
	g.apply_play(1, 0, g.bases, false, false)
	a[0].update(g)
	expect(a[0].finished and not a[0].success, "三出局沒得分就失敗")
	a = _begin("save")
	g = a[1]
	g.apply_play(2, 0, g.bases, false, false)
	a[0].update(g)
	expect(not a[0].finished, "守住兩個出局還沒結束")
	g.apply_play(1, 0, g.bases, false, false)
	a[0].update(g)
	expect(a[0].success, "三個出局不失分就過關")
	a = _begin("save")
	g = a[1]
	g.apply_play(0, 1, [-1, -1, -1] as Array[int], true, false)
	a[0].update(g)
	expect(a[0].finished and not a[0].success, "被追平就失敗")
	a = _begin("small_ball")
	a[0].tally("pa")
	a[0].update(a[1])
	expect(a[0].finished and not a[0].success, "只有一個打席，沒點成功就失敗")


func _test_progress() -> void:
	print("進度")
	var path := "user://test_progress.cfg"
	DirAccess.remove_absolute(path)
	var p := Progress.new()
	p.load_from(path)
	expect(p.total_stars() == 0 and p.milestones_due() == 0, "一開始沒有星星")
	expect(p.add_stars("walkoff", [true, true, false]) == 2 and p.add_stars("walkoff", [true, false, true]) == 1, "星星分次累積，不重複算")
	p.add_stars("save", [true, false, false])
	expect(p.total_stars() == 4 and p.milestones_due() == 1, "4 顆星有一個獎勵")
	p.claim_milestone()
	var q := Progress.new()
	q.load_from(path)
	expect(q.total_stars() == 4 and q.milestones_due() == 0 and q.next_milestone() == 9, "存檔讀回來一樣")
	DirAccess.remove_absolute(path)


func _test_perks() -> void:
	print("強化")
	var ids := {}
	for p: Dictionary in Perks.LIST:
		ids[p["id"]] = true
	expect(ids.size() == Perks.LIST.size(), "id 沒有重複")
	var r := Perks.rules_of({"power": 2, "ghost": 1})
	expect(is_equal_approx(r["bat_power"], 1.025 * 1.025) and r["ghost"] == 1.0, "倍率連乘、規則相加")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var ok := true
	for _i in 200:
		var got := Perks.draw({"power": 5, "four": 1}, 4, 0.5, 3, rng)
		var uniq := {}
		for id: String in got:
			uniq[id] = true
		ok = ok and uniq.size() == 4 and not "power" in got and not "four" in got and not "heart" in got
	expect(ok, "抽到的不重複，疊滿的和補滿的血不會再出現")


func _test_tour() -> void:
	print("闖關")
	var path := "user://test_tour_rules.cfg"
	DirAccess.remove_absolute(path)
	var p := Progress.new()
	p.load_from(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var t := Tour.new(p)
	t.start(0, rng, Parks.LIST.size())
	expect(t.stage()["park"] == 0 and t.twist().is_empty(), "第一關是標準球場、沒有花招")
	t.report(0, rng)
	expect(int(t.run["hearts"]) == Tour.HEARTS and int(t.run["stage"]) == 0, "平手重打、不扣命")
	var again := Tour.new(p)
	expect(again.active() and again.run == t.run, "關掉重開可以接著打")
	t.report(1, rng)
	expect(int(t.run["stage"]) == 1 and t.run["offers"].size() == 3, "贏了進下一關，有三個強化可以挑")
	t.pick("clover")
	t.report(1, rng)
	expect(t.run["offers"].size() == 4, "四葉草多一個選項")
	t.pick("lead")
	var s := TourSession.new(t)
	var g := GameState.new(s.innings())
	s.setup(g)
	expect(g.score[GameState.HOME] == 1 and s.rules["head_start"] == 1.0, "先馳得點開賽就有 1 分")
	t.run["perks"]["ghost"] = 2
	s = TourSession.new(t)
	g = GameState.new(s.innings())
	s.setup(g)
	g.end_half()
	s.start_half(g)
	expect(g.bases[1] >= 0 and g.bases[1] != g.current_batter() and g.line[1][0] == 1, "幽靈跑者站在二壘，記分表也對")
	expect(t.report(1, rng)["card"], "第三關送球員卡")
	t.report(-1, rng)
	expect(t.active(), "輸一場還有一條命")
	expect(t.report(-1, rng)["over"] and not t.active() and t.best() == 3, "命用完就結束，留下最佳紀錄")
	t.start(0, rng, Parks.LIST.size())
	for _i in 5:
		t.report(1, rng)
	expect(t.is_boss() and TourSession.new(t).team()["lineup"].size() == 9, "最後一關是九張球員卡的明星隊")
	expect(t.report(1, rng)["cleared"] and t.unlocked_level() == 1, "通關開放下一個難度等級")
	DirAccess.remove_absolute(path)


func _test_parks() -> void:
	print("球場")
	var vel := Vector3(0, sin(0.5), -cos(0.5)) * 45.0
	var spin := Vector3(-200, 0, 0)
	var carry := {}
	var ff: Dictionary = PitchLibrary.PITCHES["CU"]
	var release := Vector3(-0.55, 1.8, -16.6)
	var hits := true
	for park: Dictionary in Parks.LIST:
		Parks.apply_physics(park, Vector3(0, 0, -8) if park.has("wind") else Vector3.ZERO)
		carry[park["name"]] = BallPhysics.simulate_carry(Vector3(0, 1, 0), vel, spin)["carry"]
		var sp := PitchLibrary.spin_vector(ff, 1)
		var v := BallPhysics.solve_launch(release, Vector3(0, 0.6, 0), 35.0, sp)
		hits = hits and (BallPhysics.simulate_to_plane(release, v, sp, 0.0)["pos"] as Vector3).distance_to(Vector3(0, 0.6, 0)) < 0.02
	print("  飛行距離 ", carry)
	expect(hits, "每個球場的投手都投得到目標")
	expect(carry["高原"] > carry["藍天"] + 4.0 and carry["海風"] > carry["藍天"] + 5.0 and carry["月球"] > carry["藍天"] * 1.15, "高原、順風、月球飛得更遠")
	Parks.apply_physics(Parks.LIST[0])
	expect(is_equal_approx(BallPhysics.simulate_carry(Vector3(0, 1, 0), vel, spin)["carry"], carry["藍天"]), "換回標準球場就恢復原狀")


func _test_career() -> void:
	print("任務、成就、球探幣")
	var path := "user://test_career.cfg"
	DirAccess.remove_absolute(path)
	var p := Progress.new()
	p.load_from(path)
	var c := Career.new(p)
	var tasks := c.daily()
	var ids := {}
	for m: Dictionary in tasks:
		ids[m["index"]] = true
	expect(tasks.size() == Career.DAILY_COUNT and ids.size() == Career.DAILY_COUNT, "每天三個不重複的任務")
	var first: Dictionary = tasks[0]
	expect(c.claim_daily(first["index"]) == 0, "沒完成不能領")
	expect(c.add(first["stat"], int(first["need"]) - 1).is_empty() and ", ".join(c.add(first["stat"])) == first["text"], "剛好完成的那一筆會提示")
	expect(c.add(first["stat"]).is_empty(), "完成之後不再重複提示")
	expect(c.claim_daily(first["index"]) == Career.DAILY_REWARD and c.claim_daily(first["index"]) == 0, "獎勵只能領一次")
	for m: Dictionary in tasks.slice(1):
		c.add(m["stat"], m["need"])
	expect(c.claim_daily(tasks[1]["index"]) == Career.DAILY_REWARD and c.claim_daily(tasks[2]["index"]) == Career.DAILY_REWARD + Career.DAILY_ALL, "三個都領完有額外獎勵")
	expect(c.pay(100) and not c.pay(99999) and c.coins() == Career.DAILY_REWARD * 3 + Career.DAILY_ALL - 100, "球探幣不夠不能花")
	var tomorrow := c.daily("2099-01-01")
	expect(tomorrow.all(func(m: Dictionary) -> bool: return m["have"] == 0 and not m["claimed"]), "換日重抽，從零開始算")
	c.add("far", 450)
	c.add("far", 430)
	expect(c.total("far") == 450, "最遠距離只記最高的")
	var far: Dictionary = Career.ACHIEVEMENTS.filter(func(a: Dictionary) -> bool: return a["id"] == "far")[0]
	expect(c.claim_achievement(far) == Career.TIER_REWARD[0] and c.claim_achievement(far) == 0 and c.achievement(far)["need"] == 460, "成就一階一階領")
	var q := Progress.new()
	q.load_from(path)
	expect(Career.new(q).coins() == c.coins() and Career.new(q).achievement(far)["tier"] == 1, "存檔讀回來一樣")
	DirAccess.remove_absolute(path)


func _test_derby_targets() -> void:
	print("全壘打大賽的空中目標")
	var d := DerbyTargets.new()
	root.add_child(d)
	var got := []
	d.hit.connect(func(points: int, _title: String, _at: Vector3) -> void: got.append(points))
	d._targets = d._targets.slice(d._targets.size() - 5)
	d._process(0.01)
	var t: Dictionary = d._targets[0]
	var at: Vector3 = t["node"].position
	d.check(at + Vector3(0, 60, 0), at + Vector3(0, 40, 0))
	expect(got.is_empty(), "沒碰到不算")
	d.check(at + Vector3(1, 1, 30), at + Vector3(1, 1, -30))
	expect(got == [DerbyTargets.BALLOON_POINTS], "球穿過熱氣球就加分（一格飛很遠也判得到）")
	d.check(at + Vector3(1, 1, 30), at + Vector3(1, 1, -30))
	expect(got.size() == 1, "同一顆氣球不會重複加分")
	d._process(DerbyTargets.RESPAWN + 0.1)
	expect(float(t["back"]) <= 0.0 and t["node"].visible, "過一會兒會再出現")
	d.free()


func _test_guest() -> void:
	print("明星來襲")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stars := {}
	for _i in 200:
		stars[StarTeam.pick_guest({"judge": true}, [], rng)] = true
	expect(not stars.has("judge") and not stars.has("") and stars.size() > 3, "只請還沒收藏的明星")
	expect(stars.keys().all(func(id: String) -> bool: return Rules.rarity_of(Rules.card(id)) in ["SSR", "SR"] and Rules.card(id).has("bat")), "都是 SSR、SR 野手")
	var all := {}
	for c: Dictionary in Rules.Data.CARDS:
		all[c["id"]] = true
	expect(StarTeam.pick_guest(all, ["judge"], rng) not in ["", "judge"], "全收藏了還是有人來，但不會跟我方上場的重複")
	var base := range(9).map(func(i: int) -> Dictionary: return {"power": i})
	var team := {"names": range(9).map(str), "numbers": range(9), "name": "赤狐"}
	var out := StarTeam.with_guest(team, base, "judge")
	expect(out["names"][3] == "雅輪假雞" and out["numbers"][3] == 99 and out["lineup"][3]["power"] > 1.05 and out["names"][2] == "2", "只換第四棒")
	expect(team["names"][3] == "3" and base[3]["power"] == 3, "原本的隊伍資料沒被改到")


func _test_season() -> void:
	print("球季模式")
	var path := "user://test_season_unit.cfg"
	DirAccess.remove_absolute(path)
	var p := Progress.new()
	p.load_from(path)
	var s := Season.new(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	s.start(rng, ["judge", "ohtani", "soto", "witt"])
	var met := [0, 0, 0, 0]
	var rep := {}
	var games := 0
	while games < 8:
		met[s.opponent()] += 1
		games += 1
		if games == 4:               # 中途存檔讀回來接著打
			var q := Progress.new()
			q.load_from(path)
			s = Season.new(q)
		rep = s.report([1, 3], [["judge", {"ab": 2, "hits": 1, "hr": 1}]], rng)
	expect(met == [2, 2, 2, 2], "每個對手各打兩場")
	expect(rep["clinched"] and s.run["phase"] == "final" and rep["rank"] == 1, "全勝就是第一名，進總冠軍賽")
	expect(s.run["table"].all(func(r: Array) -> bool: return int(r[0]) + int(r[1]) + int(r[2]) == 8), "五隊都打 8 場")
	expect(s.run["table"].reduce(func(a: int, r: Array) -> int: return a + int(r[3]) - int(r[4]), 0) == 0, "得失分總和對得上")
	expect(s.run["stats"]["judge"]["hr"] == 8 and Season.leaders(s.run["stats"])[0]["id"] == "judge", "個人成績整季累積")
	expect(s.guest() != "" and s.opponent() < 4, "總冠軍賽對上另一支前兩名的隊伍")
	s.report([2, 2], [], rng)
	expect(s.run["final"] == [0, 0], "總冠軍賽平手重打")
	s.report([1, 0], [], rng)
	s.report([0, 1], [], rng)
	rep = s.report([0, 1], [], rng)
	expect(rep["over"] and rep["champion"] and not s.active() and s.titles() == 1, "先拿兩勝奪冠")
	s.start(rng, ["judge", "ohtani", "soto", "witt"])
	for _i in 8:
		rep = s.report([5, 0], [], rng)
	expect(rep["over"] and not rep["champion"] and rep["winner"] in [0, 1, 2, 3] and rep["rank"] == 5, "全敗就是最後一名，球季結束")
	DirAccess.remove_absolute(path)
