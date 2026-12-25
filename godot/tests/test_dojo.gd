extends SceneTree
## 修煉場的規則與六個小遊戲的測試：讓機器人真的玩完一輪，確認玩得好會拿高分、亂玩和不玩拿低分。
## 執行：godot --headless --path godot -s res://tests/test_dojo.gd

const Dojo := preload("res://scripts/dojo/dojo.gd")
const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Drill := preload("res://scripts/dojo/drill.gd")
const Perks := preload("res://scripts/modes/perks.gd")
const DojoMusic := preload("res://scripts/dojo/dojo_music.gd")
const RivalFace := preload("res://scripts/dojo/rival_face.gd")
const Quality := preload("res://scripts/game/quality.gd")
const DojoSfx := preload("res://scripts/dojo/dojo_sfx.gd")

const DT := 1.0 / 60.0
const TEAM_PATH := "user://team.cfg"

var failures := 0


func _init() -> void:
	await process_frame
	_test_data()
	_test_rules()
	_test_pond()
	_test_fishing()
	_test_tourney()
	_test_sounds()
	_test_music()
	_test_retreat()
	_test_guide()
	_test_quality()
	_test_encounters()
	for portrait: bool in [true, false]:
		_test_drills(Vector2(540, 960) if portrait else Vector2(1600, 900))
	_test_twists()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _test_encounters() -> void:
	print("encounters")
	var E := Dojo.Encounter
	for e: Dictionary in E.LIST:
		var opts: Array = e["options"]
		var ok: bool = opts.size() == 2 and opts[-1]["odds"] == 1.0 and not opts[-1].has("cost") and opts[0].has("lose") and opts[0].has("bad")
		# 換算成大約值多少：1 修煉點 = 1.5 球探幣，1 修為 = 1
		var worth := func(g: Dictionary) -> float: return g.get("points", 0) * 1.5 + g.get("power", 0) + g.get("coins", 0)
		var o: Dictionary = opts[0]
		var risk: float = o["odds"] * (worth.call(o["win"]) - o.get("cost", 0)) + (1.0 - o["odds"]) * worth.call(o["lose"])
		var safe: float = worth.call(opts[-1]["win"])
		expect(ok and o["lose"].values().all(func(v: int) -> bool: return v < 0) and risk > safe * 0.8 and risk < safe * 2.8 and (not o.has("cost") or o["lose"] == {"coins": -o["cost"]}),
			"%s：冒險平均 %.0f，穩當 %.0f" % [e["name"], risk, safe])
	var p := Progress.new()
	p.path = "user://test_encounter.cfg"
	p.file.clear()
	var c := Career.new(p)
	var dj := Dojo.new(p, c, Roster.new())
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var met := 0
	var first := -1
	for i in 60:
		if not dj.encounter.roll(r, "2030-01-01").is_empty():
			met += 1
			first = i if first < 0 else first
	expect(met == E.PER_DAY and first < E.PITY, "一天最多 %d 次，第 %d 輪就遇到" % [met, first + 1])
	expect(not dj.can_choose(E.find("beggar")["options"][0]) and dj.choose(E.find("beggar"), 0, ["peng", "bat"], r).is_empty() and dj.encounter.kinds() == 0, "沒錢不能買")
	var album := 0
	var day := 0
	while dj.encounter.kinds() < E.LIST.size() and day < 40:
		day += 1
		for i in 12:
			var e := dj.encounter.roll(r, "day%d" % day)
			if not e.is_empty():
				album += dj.choose(e, 1, ["peng", "bat"], r)["album"]
	expect(day <= 5 and album == E.ALL_COINS, "每天玩，%d 天集滿一次，獎勵只給一次" % day)
	c.earn(100 - c.coins())
	p.file.set_value("dojo", "power", 3)
	var seen := {}
	for i in 40:
		var before := c.coins()
		var pw := dj.power()
		var o := dj.choose(E.find("well"), 0, ["peng", "bat"], r)
		seen[o["good"]] = true
		expect(c.coins() == before + o["coins"] and dj.power() == pw + o["power"] and dj.power() >= 0, "加減的數字對得上") if i < 3 else null
	expect(seen.size() == 2 and dj.power() >= 0, "會成功也會失敗，修為不會變負的")
	c.earn(50 - c.coins())
	var o := dj.choose(E.find("beggar"), 0, ["peng", "bat"], r)
	expect(o["coins"] == -20 and c.coins() == 30, "買秘笈不管成敗都是付 20")


func _test_quality() -> void:
	print("quality")
	var sizes := {}
	for i in range(10, 1600):
		sizes[Drill.raster_size(i * 0.1)] = true
	expect(sizes.size() == Drill.FONT_STEPS.size(), "跳動的文字只會用到 %d 種字級" % sizes.size())
	expect(is_equal_approx(Quality.scale_for(3e6, 0, false), 1.0), "電腦畫滿解析度")
	expect(absf(3e6 * pow(Quality.scale_for(3e6, 0, true), 2.0) - Quality.TOUCH_PIXELS) < 100.0, "手機的球場像素有上限")
	expect(is_equal_approx(Quality.scale_for(5e5, 0, true), 1.0), "低解析度的手機不會再縮")
	var q := Quality.new()
	q.setup(ConfigFile.new(), true, true)
	var host := Node.new()
	root.add_child(host)
	host.add_child(q)
	q.set_process(false)
	for fps: float in [30.0, 30.0, 60.0, 30.0, 30.0]:
		q._measure(fps)
	expect(q.level == 0, "偶爾卡頓不會降畫質")
	q.calm = func() -> bool: return false
	q._measure(30.0)
	expect(q.level == 0, "揮棒的時候先不換畫質")
	q.calm = func() -> bool: return true
	q._try_lower()
	expect(q.level == 1, "一直跑不順，到了空檔就降一級")
	host.free()
	root.scaling_3d_scale = 1.0


func _test_data() -> void:
	print("data")
	expect(Dojo.SKILLS.size() == Dojo.REALMS.size() - 1, "每次突破都學一招")
	var known := {}
	for p: Dictionary in Perks.LIST:
		known.merge(p.get("mul", {}))
		known.merge(p.get("add", {}))
	for s: Dictionary in Dojo.SKILLS:
		expect((s.get("mul", {}).keys() + s.get("add", {}).keys()).all(func(k: String) -> bool: return known.has(k)), "功法 %s 的規則比賽認得" % s["name"])
	for key: String in ["bat", "pit"]:
		var got := Dojo.DRILLS.map(func(d: Dictionary) -> int: return d[key]).filter(func(i: int) -> bool: return i >= 0)
		got.sort()
		expect(got == [0, 1, 2, 3, 4], "每一項 %s 能力都剛好有一個專門的小遊戲" % key)
	for d: Dictionary in Dojo.DRILLS + [Dojo.TRIBULATION, Dojo.FISHING]:
		expect(load(d["script"]) != null and Dojo.find(d["id"]) == d, "%s 載得到" % d["name"])


func _test_rules() -> void:
	print("rules")
	# 不要動到玩家真正的存檔：roster.save() 寫固定路徑，先備份
	var had := FileAccess.file_exists(TEAM_PATH)
	var backup := FileAccess.get_file_as_bytes(TEAM_PATH) if had else PackedByteArray()
	var path := "user://test_dojo.cfg"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Progress.new()
	p.load_from(path)
	var career := Career.new(p)
	var roster := Roster.new()
	var dojo := Dojo.new(p, career, roster)
	var chop := Dojo.find("chop")
	expect(dojo.realm() == 0 and dojo.power() == 0 and not dojo.ready_to_break(), "從凡人開始")
	expect(dojo.level_open(0) and not dojo.level_open(1), "一開始只有入門難度")
	expect(is_equal_approx(dojo.bonus("chop", 0, "d1"), 2.0), "今天第一次加倍")
	var o := dojo.finish(chop, 0, "peng", "bat", 1.0, "d1")
	expect(o["grade"] == "S" and o["daily"] and o["record"], "滿分是 S、有加倍、是新紀錄")
	expect(o["growth"]["gained"] == 60 and o["growth"]["ups"] == 1, "滿分加倍給 60 點，力量升一點")
	expect(o["coins"] == 12 and career.coins() == 12, "拿到球探幣")
	o = dojo.finish(chop, 0, "peng", "bat", 0.5, "d1")
	expect(not o["daily"] and not o["record"] and o["growth"]["gained"] == 15, "第二次沒有加倍")
	expect(dojo.fresh_today("run", "d1") and dojo.fresh_today("chop", "d2"), "每個小遊戲分開算、隔天重新加倍")
	expect(dojo.finish_tribulation(true)["passed"] == false and dojo.realm() == 0, "修為沒滿不能突破")
	for _i in 10:
		dojo.finish(chop, 0, "peng", "bat", 1.0, "d1")
	expect(dojo.power() == Dojo.REALMS[0]["need"] and dojo.ready_to_break(), "修為累積到滿就停")
	var f := dojo.finish_tribulation(false)
	expect(f["lost"] == 12 and dojo.power() == 108 and not dojo.ready_to_break(), "渡劫失敗掉一成修為")
	dojo.finish(chop, 0, "peng", "bat", 1.0, "d1")
	var coins := career.coins()
	f = dojo.finish_tribulation(true)
	expect(f["passed"] and dojo.realm() == 1 and dojo.power() == 0 and career.coins() == coins + 100, "突破到練氣並拿到獎勵")
	expect(dojo.skill()["id"] == "breath", "學會第一招並自動帶上")
	dojo.equip(1)
	expect(dojo.skill()["id"] == "breath", "還沒學會的不能帶")
	dojo.equip(-1)
	expect(dojo.skill().is_empty(), "可以不帶")
	expect(dojo.level_open(1) and is_equal_approx(dojo.bonus("chop", 1, "d1"), 1.25 * 1.05), "開放進階難度，修煉點多 5%")
	for _i in 60:
		o = dojo.finish(chop, 0, "peng", "bat", 1.0, "d1")
	expect(o["growth"]["max"] and o["coins"] == 22, "練到潛力上限後多給球探幣")
	var dummy := Dojo.find("dummy")
	expect(dojo.stat_for(dummy, "peng", "bat") == 2, "木人樁練最弱的一項（彭正悶是腳程）")
	expect(dojo.stat_for(dummy, "gallo", "bat") == 1 and dojo.stat_for(chop, "gallo", "bat") == 0, "其他小遊戲練固定的一項")
	expect(dojo.trial("d1") == dojo.trial("d1"), "同一天的考驗固定")
	var seen := {}
	for i in 40:
		seen[str(dojo.trial("d%d" % i)["drill"]["id"])] = true
	expect(seen.size() == Dojo.DRILLS.size(), "每個小遊戲都會輪到")
	coins = career.coins()
	expect(dojo.finish_trial(0.3, "d1")["coins"] == 0 and not dojo.trial_done("d1"), "沒過沒有獎勵")
	expect(dojo.finish_trial(0.5, "d1")["coins"] == Dojo.TRIAL_COINS and dojo.trial_done("d1"), "過關拿獎勵")
	expect(dojo.finish_trial(0.9, "d1")["coins"] == 0 and career.coins() == coins + Dojo.TRIAL_COINS, "一天只領一次")
	expect(not dojo.trial_done("d2"), "隔天有新的考驗")
	p.file.set_value("dojo", "realm", Dojo.REALMS.size() - 1)
	o = dojo.finish(chop, 2, "peng", "bat", 1.0, "d1")
	expect(o["power"] == 0 and not dojo.ready_to_break(), "最高境界不再累積修為")
	expect(["peng", "bat"] in dojo.disciples() and not ["ohtani", "bat"] in dojo.disciples(), "只有收藏到的球員能修煉")
	roster.owned["ohtani"] = true
	expect(["ohtani", "bat"] in dojo.disciples() and ["ohtani", "pit"] in dojo.disciples(), "二刀流兩邊都能練")
	dojo.remember(["ohtani", "pit"])
	var again := Progress.new()
	again.load_from(path)
	expect(Dojo.new(again, Career.new(again), roster).last_disciple() == ["ohtani", "pit"], "記得上次修煉的人")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if had:
		FileAccess.open(TEAM_PATH, FileAccess.WRITE).store_buffer(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEAM_PATH))


func _test_tourney() -> void:
	print("tourney")
	var p := Progress.new()
	p.path = "user://test_tourney.cfg"
	var career := Career.new(p)
	var tn := Dojo.Tourney.new(p, career)
	expect(RivalFace.LOOKS.size() == Dojo.Tourney.RIVALS.size(), "每位對手都有大頭貼")
	var ids := Dojo.DRILLS.map(func(d: Dictionary) -> String: return d["id"])
	var rng := RandomNumberGenerator.new()
	var fine := true
	for i in tn.RIVALS.size():
		fine = fine and tn.RIVALS[i]["best"] in ids and (i == 0 or tn.RIVALS[i]["target"] > tn.RIVALS[i - 1]["target"])
		var run := Dojo.Tourney.start(i, ids, rng)
		fine = fine and run["drills"].size() == 3 and run["drills"][1] == tn.RIVALS[i]["best"] and run["drills"][0] != run["drills"][2] and run["drills"].count(run["drills"][1]) == 1
		run["round"] = 1
		fine = fine and Dojo.Tourney.target(run) < 1.0
	expect(fine, "對手越來越強、擅長的一定比到、三個小遊戲不重複、滿分一定贏得了")
	expect(tn.can_face(0) and not tn.can_face(1), "要一位一位打")
	var run := Dojo.Tourney.start(0, ids, rng)
	expect(Dojo.Tourney.record(run, 1.0) and not Dojo.Tourney.over(run) and not Dojo.Tourney.record(run, 0.0) and not Dojo.Tourney.over(run), "一比一還沒結束")
	expect(Dojo.Tourney.record(run, 0.22) and Dojo.Tourney.over(run), "同分算贏，兩勝結束")
	var o := tn.finish(run)
	expect(o["won"] and o["first"] and o["coins"] == 30 and tn.beaten() == 1 and tn.can_face(1), "第一次打贏拿獎金、開放下一位")
	o = tn.finish(run)
	expect(not o["first"] and o["coins"] == tn.REMATCH and tn.beaten() == 1, "再贏一次只有小獎")
	run["score"] = [0, 2]
	o = tn.finish(run)
	expect(not o["won"] and o["coins"] == 0 and career.coins() == 45, "輸了沒有損失")
	var g: Drill = (load(Dojo.DRILLS[0]["script"]) as GDScript).new()
	g.rival = {"name": "x", "target": 0.5, "color": Color.RED}
	g.par = 200.0
	g.t = 0.0
	var steady := is_zero_approx(g.rival_points())
	var last := 0.0
	for i in 101:
		g.t = g.duration * i / 100.0
		steady = steady and g.rival_points() >= last
		last = g.rival_points()
	expect(steady and is_equal_approx(last, 100.0), "對手分數一路往上，時間到剛好是目標")
	g.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.path))


func _test_pond() -> void:
	print("pond")
	var had := FileAccess.file_exists(TEAM_PATH)
	var backup := FileAccess.get_file_as_bytes(TEAM_PATH) if had else PackedByteArray()
	var p := Progress.new()
	p.path = "user://test_pond.cfg"
	var career := Career.new(p)
	var roster := Roster.new()
	var dojo := Dojo.new(p, career, roster)
	var pond := dojo.pond
	expect(Dojo.Pond.ALBUM[-1][0] == Dojo.Pond.FISH.size(), "最後一個圖鑑獎勵是全部集滿")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for spot in 3:
		var seen := {}
		var rare := 0
		var fits := true
		for _i in 3000:
			var c := Dojo.Pond.draw(spot, 0.0, rng)
			var f := Dojo.Pond.fish(c["id"])
			seen[c["id"]] = true
			rare += int(f["rank"] >= 2)
			fits = fits and f["spot"] == spot and c["size"] >= f["size"][0] and c["size"] <= f["size"][1]
		var all := Dojo.Pond.FISH.filter(func(f: Dictionary) -> bool: return f["spot"] == spot).size()
		expect(seen.size() == all and fits and rare > 60 and rare < 900, "%s：%d 種都釣得到，珍奇以上 %.1f%%" % [Dojo.Pond.SPOTS[spot], all, rare / 30.0])
	var o := dojo.finish_fishing([{"id": "bunt", "size": 9}, {"id": "bunt", "size": 12}, {"id": "homer", "size": 50}])
	expect(o["new"] == ["bunt", "homer"] and o["records"].is_empty() and o["power"] == 12, "新品種只算一次，釣魚加修為")
	expect(career.coins() == 30 and pond.count("bunt") == 2 and pond.best("bunt") == 12, "新品種獎勵、魚簍、最大尺寸")
	expect(dojo.finish_fishing([{"id": "bunt", "size": 14}])["records"] == ["bunt"], "破紀錄")
	expect(career.total("fish") == 4, "計入任務統計")
	expect(pond.sell("bunt") == 18 and pond.count("bunt") == 0 and pond.sell("bunt") == 0, "賣掉整種魚，不能重複賣")
	pond.keep([{"id": "bunt", "size": 7}])
	expect(not pond.cook("bunt", "peng") and pond.count("bunt") == 1, "普通魚不能煮湯")
	expect(pond.cook("homer", "peng") and roster.growth.mood("peng") == 1 and pond.count("homer") == 0, "煮湯讓調子升一級")
	pond.keep([{"id": "homer", "size": 41}])
	roster.growth.set_mood("peng", 2)
	expect(not pond.cook("homer", "peng") and pond.count("homer") == 1, "已經絕好調就不浪費魚")
	var before := career.coins()
	pond.keep(["walk", "curve", "foul"].map(func(id: String) -> Dictionary: return {"id": id, "size": 20}))
	expect(pond.kinds() == 5 and career.coins() == before + 45 + 80, "集滿五種送獎勵")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_pond.cfg"))
	if had:
		FileAccess.open(TEAM_PATH, FileAccess.WRITE).store_buffer(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEAM_PATH))


func _test_fishing() -> void:
	print("fishing")
	for view: Vector2 in [Vector2(540, 960), Vector2(1600, 900)]:
		var got := {}
		for skill: String in ["mash", "hold", "ok", "good"]:
			got[skill] = 0
			for s in 10:
				got[skill] += _run(Dojo.FISHING, 0, view, skill, s + 1).get("fish", []).size()
		expect(got["mash"] <= 6 and got["hold"] <= 6 and got["good"] >= 34 and got["ok"] > got["mash"] and got["ok"] < got["good"], "40 竿釣到幾條 %s" % got)


func _bot_fishing(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	match g.step:
		g.Step.AIM:
			if g.clock > 0.3 + (int(mem.get("n", 0)) % 3) * 0.4:
				mem["n"] = int(mem.get("n", 0)) + 1
				g.touch(Vector2.ZERO, true)
				g.touch(Vector2.ZERO, false)
				mem["react"] = bot.randf_range(0.25, lerpf(0.95, 0.5, skill))
		g.Step.BITE:
			if g.clock > mem["react"]:
				g.touch(Vector2.ZERO, true)
		g.Step.FIGHT:
			if mem["wait"] <= 0.0:
				mem["wait"] = lerpf(0.45, 0.12, skill)
				g.touch(Vector2.ZERO, g.dash <= 0.0 and g.strain < 0.75)


func _test_sounds() -> void:
	print("sounds")
	for n: String in DojoSfx.VOLUME:
		var s := DojoSfx.make(n)
		var ok := s.size() > 500
		for v in s:
			ok = ok and is_finite(v)
		expect(ok, "音效 %s" % n)


## 第一次玩先停在說明，點一下才開始，而且那一下不算操作。
func _test_guide() -> void:
	print("guide")
	for d: Dictionary in Dojo.DRILLS + [Dojo.TRIBULATION, Dojo.FISHING]:
		var g: Drill = (load(d["script"]) as GDScript).new()
		get_root().add_child(g)
		g.set_process(false)
		g.guide = d["how"]
		for i in 200:
			g.advance(DT)
		var held := g.t < 0.0
		g.touch(Vector2(100, 100), true)
		g.touch(Vector2(100, 100), false)
		for i in 150:
			g.advance(DT)
		expect(d["how"].size() == 3 and held and g.t > 0.0 and g.slips == 0, "%s 的說明" % d["name"])
		g.free()


func _test_retreat() -> void:
	print("retreat")
	var p := Progress.new()
	p.path = "user://test_retreat.cfg"
	p.file.clear()
	var c := Career.new(p)
	var ro := Roster.new()
	var dj := Dojo.new(p, c, ro)
	var t0 := 1.0e9
	expect(dj.cave_open(0) and dj.cave_open(1) and not dj.cave_open(2), "一開始有兩個山洞")
	expect(dj.retreat.enter(0, "peng", "bat", t0), "可以進空的山洞")
	expect(not dj.retreat.enter(0, "gallo", "bat", t0) and not dj.retreat.enter(1, "peng", "bat", t0), "一洞一人，一人一洞")
	expect(dj.leave_cave(0, t0 + 60).is_empty(), "剛進去不能出關")
	expect(dj.retreat.elapsed(0, t0 - 5000) == 0.0, "時間往回調不會出錯")
	expect(dj.retreat.points(0, 1.0, t0 + 1.0e7) == 48, "最多累積 8 小時")
	expect(dj.cave_status(t0 + 4 * 3600) == [1, 0] and dj.cave_status(t0 + 9 * 3600) == [1, 1], "練滿的提示")
	var o := dj.leave_cave(0, t0 + 4 * 3600)
	expect(o["points"] == 24 and o["growth"]["gained"] == 24 and o["stat"] == 2 and o["power"] == 5, "四小時 24 點，練最弱的腳程 %s" % o)
	expect(dj.retreat.inside(0).is_empty() and dj.leave_cave(0, t0 + 1.0e6).is_empty(), "出關後不能再領一次")
	p.file.set_value("retreat", "cave1", {"id": "nobody", "key": "bat", "since": t0})
	expect(dj.leave_cave(1, t0 + 1.0e6).is_empty() and dj.retreat.inside(1).is_empty(), "不在了的卡片直接清掉")
	p.file.set_value("retreat", "cave1", {"id": "nobody", "key": "bat", "since": t0})
	dj.tidy_caves()
	expect(dj.retreat.inside(1).is_empty(), "打開修煉場時清掉不在了的球員")
	p.file.set_value("retreat", "cave1", "壞掉")
	expect(dj.retreat.inside(1).is_empty(), "存檔壞掉當作空的")


func _test_music() -> void:
	print("music")
	var m := DojoMusic.new()
	get_root().add_child(m)
	for mood: String in DojoMusic.MOODS:
		m.play(mood)
		var sung := 0
		var low := 99
		var high := -99
		for step in DojoMusic.STEPS * 8:
			for n in m.notes(step):
				if n.has("semi"):
					sung += 1
					low = mini(low, n["semi"])
					high = maxi(high, n["semi"])
		expect(sung > 24 and low >= -18 and high <= 30, "%s：%d 個音，%d 到 %d 半音" % [mood, sung, low, high])
		expect(DojoMusic.MOODS[mood]["drum"].length() == DojoMusic.STEPS, "%s 的鼓點長度" % mood)
	m.play("")
	expect(not m.is_processing(), "離開修煉場音樂會停")
	m.free()


# ---------------------------------------------------------------- 機器人

func _test_drills(view: Vector2) -> void:
	print("drills %s" % view)
	for d: Dictionary in Dojo.DRILLS + [Dojo.TRIBULATION]:
		for level in ([0, 4] if d["id"] == "tribulation" else [0, 2]):
			var got := {}
			for skill: String in ["idle", "mash", "ok", "good"]:
				var sum := 0.0
				var passed := 0
				for s in 4:
					var r := _run(d, level, view, skill, s + 1)
					sum += r["score"] / 4.0
					passed += int(r["passed"])
				got[skill] = [snappedf(sum, 0.01), passed]
			var line := "%s 難度 %d：%s" % [d["name"], level, got]
			if d["id"] == "tribulation":
				expect(got["idle"][1] == 0 and got["good"][1] >= 3, line)
			else:
				expect(got["idle"][0] < 0.35 and got["mash"][0] < 0.5 and got["ok"][0] > got["mash"][0] and got["good"][0] >= 0.75, line)


## 每個小遊戲配每條特殊規則都要過得了，亂按過不了。
func _test_twists() -> void:
	print("twists")
	for d: Dictionary in Dojo.DRILLS:
		for tw: Dictionary in Dojo.TWISTS:
			var good := 0
			var mash := 0
			for s in 3:
				good += int(_run(d, 0, Vector2(540, 960), "good", s + 1, tw["id"])["score"] >= Dojo.TRIAL_PASS)
				mash += int(_run(d, 0, Vector2(540, 960), "mash", s + 1, tw["id"])["score"] >= Dojo.TRIAL_PASS)
			expect(good == 3 and mash <= 1, "%s＋%s：玩得好過 %d/3，亂按過 %d/3" % [d["name"], tw["name"], good, mash])


func _run(d: Dictionary, level: int, view: Vector2, skill: String, p_seed: int, twist := "") -> Dictionary:
	var g: Drill = (load(d["script"]) as GDScript).new()
	g.level = level
	g.twist = twist
	g.rng.seed = p_seed
	get_root().add_child(g)
	g.set_process(false)
	g.set_anchors_preset(Control.PRESET_TOP_LEFT)
	g.size = view
	g._measure()
	var out := []
	g.finished.connect(func(r: Dictionary) -> void: out.append(r))
	var bot := RandomNumberGenerator.new()
	bot.seed = p_seed * 77
	var mem := {"wait": 0.0}
	var steps := 0
	while out.is_empty() and steps < 16000:
		steps += 1
		g.advance(DT)
		if g.running():
			mem["wait"] -= DT
			if skill == "hold":          # 一直按著不放
				if d["id"] == "fishing" and g.step != g.Step.FIGHT and mem["wait"] <= 0.0 and g.step != g.Step.WAIT:
					mem["wait"] = 0.2
					g.touch(Vector2.ZERO, true)
			elif skill == "mash":
				if mem["wait"] <= 0.0:
					mem["wait"] = 0.2
					var at := Vector2(bot.randf_range(20, g.w - 20), bot.randf_range(80, g.h * 0.75))
					g.touch(at, true)
					g.touch(at, d["id"] == "tribulation")
			elif skill != "idle":
				call("_bot_" + str(d["id"]), g, bot, mem, 1.0 if skill == "good" else 0.45)
	var g_points := g.points
	g.free()
	if "--raw" in OS.get_cmdline_user_args():     # 調 par 用
		print("    raw %s %d %s %d" % [d["id"], level, skill, g_points])
	return out[0] if not out.is_empty() else {"score": -1.0, "passed": false}


func _bot_chop(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if g.wait > 0.0 or g.cat > 0.0 or mem["wait"] > 0.0:
		return
	if not mem.has("aim"):
		mem["aim"] = bot.randfn(0.0, lerpf(0.14, 0.035, skill))
	if absf(g.needle - g.zone - mem["aim"]) < g.speed() * DT:
		mem.erase("aim")
		mem["wait"] = 0.3
		g.touch(Vector2.ZERO, true)
		g.touch(Vector2.ZERO, false)


func _bot_dummy(g: Drill, bot: RandomNumberGenerator, _mem: Dictionary, skill: float) -> void:
	for n: Dictionary in g.notes:
		if not n.has("aim"):
			n["aim"] = bot.randfn(0.0, lerpf(0.13, 0.035, skill))
		if g.t >= n["at"] + n["aim"]:
			g.touch(g.pad(n["pad"]), true)
			g.touch(g.pad(n["pad"]), false)
			return


func _bot_signs(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if g.phase != g.Phase.ANSWER or mem["wait"] > 0.0 or g.clock < 0.4:
		return
	mem["wait"] = lerpf(0.75, 0.42, skill)
	# 越長越容易記錯
	var slip: float = lerpf(0.1, 0.004, skill) * g.answer.size() * 0.5
	var i: int = g.answer[g.at] if bot.randf() > slip else bot.randi_range(0, g.SPOTS.size() - 1)
	g.touch(g.spot(i), true)
	g.touch(g.spot(i), false)


func _bot_breath(g: Drill, _bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if mem["wait"] <= 0.0:
		mem["wait"] = lerpf(0.5, 0.1, skill)
		g.touch(Vector2.ZERO, g.y + g.vy * 0.25 < g.center(g.t + 0.2))


func _bot_run(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if g.alt > 0.0:
		var pit := false
		for o: Dictionary in g.things:
			pit = pit or (o["kind"] == "gap" and o["x"] - g.dist < 10.0 and o["x"] + o["w"] - g.dist > 20.0)
		if pit and g.vel < -200.0 and g.jumps < 2:
			g.touch(Vector2.ZERO, true)
		return
	g.touch(Vector2.ZERO, false)
	for o: Dictionary in g.things:
		if not o["kind"] in ["rock", "gap"] or o.has("seen"):
			continue
		var ahead: float = o["x"] - o["w"] * (0.5 if o["kind"] == "rock" else 0.0) - g.dist
		if ahead > 0.0 and ahead < g.speed() * 0.19:
			o["seen"] = true
			if bot.randf() < lerpf(0.4, 0.99, skill):
				g.touch(Vector2.ZERO, true)
			return


func _bot_lotus(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if not g.standing():
		mem["wait"] = lerpf(0.4, 0.15, skill)
		return
	if mem["wait"] > 0.0:
		return
	if g.charge < 0.0:
		mem["aim"] = bot.randfn(0.0, lerpf(34.0, 9.0, skill))
		g.touch(Vector2.ZERO, true)
	elif g.reach() >= g.pad_x(g.on + 1) - g.hero_world() + float(mem["aim"]):
		g.touch(Vector2.ZERO, false)


func _bot_flies(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if mem["wait"] > 0.0 or g.stun > 0.0:
		return
	mem["wait"] = lerpf(1.0, 0.5, skill)
	var pick := {}
	for f: Dictionary in g.flies:
		if f["kind"] != "bee" and g._area().has_point(f["at"]) and (pick.is_empty() or f["kind"] == "gold"):
			pick = f
	if not pick.is_empty():
		var off := Vector2(bot.randfn(0, 1), bot.randfn(0, 1)) * lerpf(45, 16, skill)
		g.touch(pick["at"] + off, true)
		g.touch(pick["at"] + off, false)


func _bot_shuriken(g: Drill, bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if mem["wait"] > 0.0:
		return
	mem["wait"] = lerpf(1.1, 0.65, skill)
	for o: Dictionary in g.targets:
		if o["kind"] == "master" or o["x"] < 60 or o["x"] > g.w - 60:
			continue
		var from: Vector2 = g.origin() + Vector2(0, -50)
		var at: Vector2 = g.spot(o)
		for _i in 3:
			at.x = o["x"] + o["v"] * from.distance_to(at) / g.FLY
		at.x += bot.randfn(0, lerpf(45, 12, skill))
		var dir := (at - from).normalized()
		g.touch(g.origin() + dir * 300, true)
		g.touch(g.origin() + dir * 300, false)
		return


func _bot_tribulation(g: Drill, _bot: RandomNumberGenerator, mem: Dictionary, skill: float) -> void:
	if mem["wait"] > 0.0:
		return
	mem["wait"] = lerpf(0.4, 0.12, skill)
	var best := INF
	var goal: float = g.x
	for i in 40:
		var x: float = lerpf(24, g.w - 24, i / 39.0)
		var bad: float = absf(x - g.x) * 0.002
		for s: Dictionary in g.strikes:
			var d := absf(s["x"] - x)
			if s["in"] > 0.0 and d < s["w"] * 0.5 + 26:
				bad += 3.0 / (0.3 + s["in"])
			var way: float = absf(s["x"] - g.x) / g.MOVE
			if s["in"] > 0.0 and (s["x"] - g.x) * (s["x"] - x) < 0.0 and absf(way - s["in"]) < 0.1:
				bad += 3.0
		for b: Dictionary in g.balls:
			var left: float = (g.floor_y() - 42 - b["at"].y) / b["vel"].y
			if left > -0.1 and left < 1.0 and absf(b["at"].x + b["vel"].x * left - x) < 60:
				bad += 4.0
		if bad < best:
			best = bad
			goal = x
	g.touch(Vector2(goal, g.h * 0.8), true)
