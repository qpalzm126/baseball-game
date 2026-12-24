extends SceneTree
## 球員卡與組隊規則的測試。執行：godot --headless --path godot -s res://tests/test_cards.gd（加 -- --verbose 印出卡表）

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

var failures := 0


func _init() -> void:
	_test_data()
	_test_place()
	_test_auto_build()
	_test_combos()
	_test_mults()
	_test_offers()
	_test_training()
	_test_save()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _test_data() -> void:
	print("卡片資料")
	var ids := {}
	var count := {"SSR": 0, "SR": 0, "R": 0, "N": 0}
	var valid := true
	for c: Dictionary in Rules.Data.CARDS:
		ids[c["id"]] = true
		count[Rules.rarity_of(c)] += 1
		valid = valid and Rules.Data.LEAGUES.has(c["league"]) and (not c.has("trait") or Rules.Data.TRAITS.has(c["trait"]))
		if c.has("bat"):
			valid = valid and c["bat"].size() == 5 and c["pos"].all(func(p: String) -> bool: return p in Rules.BAT_SLOTS)
		if c.has("pit"):
			valid = valid and c["pit"].size() == 5 and c["pitches"].size() <= 5 and c["pitches"].all(func(k: String) -> bool: return PitchLibrary.PITCHES.has(k))
		if "--verbose" in OS.get_cmdline_user_args():
			print("    %-3s cost %2d  %s" % [Rules.rarity_of(c), Rules.cost_of(c), c["name"]])
	expect(ids.size() == Rules.Data.CARDS.size(), "id 沒有重複")
	expect(valid, "欄位都合法")
	expect(count["SSR"] < count["SR"] and count["SR"] < count["R"] and count["R"] < count["N"], "越高級的卡越少 %s" % count)


func _test_place() -> void:
	print("放卡")
	var r := Roster.new()
	r.all_open = true
	r.clear()
	expect(not r.place("SP", "judge"), "野手不能投球")
	expect(r.place("SP", "ohtani") and r.place("DH", "ohtani") and r.cost() == Rules.cost_of(Rules.card("ohtani")), "二刀流同時先發和指定打擊，cost 只算一次")
	r.place("RF", "ohtani")
	expect(r.slots["DH"] == "" and r.slots["SP"] == "" and r.slots["RF"] == "ohtani", "二刀流去守外野就不能同時投球")
	r.place("LF", "soto")
	r.place("RF", "soto")
	expect(r.slots["RF"] == "soto" and r.slots["LF"] == "ohtani", "兩個人對調位置")
	r.clear()
	r.place("DH", "ohtani")
	r.place("SP", "ohtani")
	r.place("LF", "judge")
	r.place("DH", "judge")
	expect(r.slots["LF"] == "" and r.slots["SP"] == "ohtani" and r.slots["DH"] == "judge", "擠掉二刀流的打擊位置，投手位置還在")
	expect(r.problem() != "", "有空位不能出賽")


func _test_auto_build() -> void:
	print("自動編隊")
	var r := Roster.new()
	r.auto_build()
	expect(r.problem() == "", "開局的隊伍可以直接出賽（cost %d）" % r.cost())
	r.all_open = true
	var t0 := Time.get_ticks_msec()
	r.auto_build()
	expect(r.problem() == "" and r.cost() >= Rules.COST_CAP - 3, "全部卡都能用時會把 cost 用滿（%d，%d ms）" % [r.cost(), Time.get_ticks_msec() - t0])
	if "--verbose" in OS.get_cmdline_user_args():
		print("    ", r.slots, "\n    ", r.order)
	var natural := true
	for s: String in Rules.FIELD_SLOTS:
		natural = natural and s in Rules.card(r.slots[s])["pos"]
	expect(natural, "每個人都守本職")
	var o := r.order.duplicate()
	o.sort()
	expect(o.size() == 9 and r.hitters().size() == 9 and r.pitchers().size() == 4, "打序九人、投手四人")


func _test_combos() -> void:
	print("球隊加成")
	var r := Roster.new()
	r.all_open = true
	r.clear()
	for p: Array in [["LF", "chen_cf"], ["1B", "peng"], ["3B", "wang_3b"], ["C", "kao"]]:
		r.place(p[0], p[1])
	expect(Rules.combo_bonus(r.slots)["bat"][1] == 0, "寶島 4 人還沒有加成")
	r.place("SS", "chiang")
	expect(Rules.combo_bonus(r.slots)["bat"][1] == 4, "寶島 5 人，接觸 +4")
	var humble := Roster.new()
	humble.clear()
	for p: Array in [["C", "kao"], ["1B", "peng"], ["2B", "makihara"], ["3B", "wang_3b"], ["SS", "genda"], ["LF", "gallo"], ["CF", "hamilton"], ["RF", "lin_rf"], ["DH", "kai"], ["SP", "wakefield"], ["RP1", "pan"], ["RP2", "diaz"], ["RP3", "kuribayashi"]]:
		humble.place(p[0], p[1])
	var names := Rules.combos(humble.slots).filter(func(c: Dictionary) -> bool: return c["on"]).map(func(c: Dictionary) -> String: return c["name"])
	expect("平民奇蹟" in names and humble.problem() == "", "全 N 卡的隊伍有平民奇蹟 %s" % [names])
	var c := Rules.card("judge")
	expect(Rules.stats_with(c["bat"], [0, 0, 0, 0, 0], "C", c)[3] == c["bat"][3] - Rules.OUT_OF_POSITION, "守不熟的位置守備會扣分")


func _test_mults() -> void:
	print("能力換算")
	var avg := [55, 55, 55, 55, 55]
	var neutral := true
	for m: Dictionary in [Rules.hitter_mults(avg), Rules.pitcher_mults(avg)]:
		neutral = neutral and m.values().all(func(v: float) -> bool: return is_equal_approx(v, 1.0))
	expect(neutral, "平均能力的倍率都是 1.0")
	PlaySim.fielder_mods = []
	var base := PlaySim.fielder_def(PlaySim.CF)
	var mods := []
	for i in 9:
		mods.append(Rules.fielder_mults([0, 0, 0, 95, 95]))
	PlaySim.fielder_mods = mods
	var good := PlaySim.fielder_def(PlaySim.CF)
	PlaySim.fielder_mods = []
	expect(good["vmax"] > base["vmax"] and good["react"] < base["react"] and good["throw"] > base["throw"], "守備好的外野手跑得快、反應快、傳得遠")
	var ctx := {"risp": true, "balls": 1, "strikes": 2, "behind": false}
	expect(Rules.hitter_boost("clutch", ctx)[0] > 0 and Rules.hitter_boost("grit", ctx)[1] > 0 and Rules.hitter_boost("first", ctx)[0] == 0, "特殊能力只在對的局面觸發")


func _test_offers() -> void:
	print("比賽獎勵")
	var r := Roster.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ok := true
	var games := 0
	while not r.locked_ids().is_empty():
		var offers := r.offers("win", rng)
		ok = ok and not offers.is_empty() and offers.all(func(id: String) -> bool: return not r.owned.has(id))
		r.unlock(offers[0])
		games += 1
	expect(ok, "獎勵都是還沒有的卡，%d 場收齊" % games)
	expect(r.offers("other", rng).is_empty(), "收齊之後沒有獎勵")
	var high := 0
	for i in 200:
		for id: String in Roster.new().offers("first", rng):
			high += int(Rules.rarity_of(Rules.card(id)) in ["SSR", "SR"])
	expect(high > 500, "首次擊敗對手幾乎都是 SR 以上（%d / 600）" % high)


func _test_training() -> void:
	print("特訓")
	var r := Roster.new()
	r.auto_build()
	var before: Dictionary = r.hitters()[0]
	var id: String = before["card"]["id"]
	for _i in Roster.TRAIN_COSTS.size():
		expect(r.train(id), "升到 Lv%d" % r.level(id))
	expect(not r.train(id), "滿級不能再升")
	var after: Array = r.hitters()[0]["stats"]
	var up := Roster.TRAIN_COSTS.size() * Roster.TRAIN_POINTS
	var ok := true
	for i in after.size():
		ok = ok and (absf(float(after[i]) - float(before["stats"][i]) - up) < 0.01 or float(after[i]) >= Rules.STAT_MAX - 0.01)
	expect(ok, "五項能力都 +%d（不超過上限）" % up)
	r.auto_build()
	expect(r.problem() == "", "練過以後自動編隊還是合法")


func _test_save() -> void:
	print("存檔")
	var path := "user://test_team.cfg"
	var r := Roster.new()
	r.auto_build()
	r.unlock("judge")
	r.place("RF", "judge")
	r.move_in_order(0, 1)
	r.train("judge")
	r.save(path)
	var b := Roster.new()
	b.load_from(path)
	expect(b.slots == r.slots and b.order == r.order and b.owned.has("judge") and b.level("judge") == 1, "存檔讀回來一樣")
	for text: String in ["[team]\nslots=5\nowned=3\norder=\"x\"\n", "[team]\nslots={\"C\": "]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var d := Roster.new()
		d.load_from(path)
		expect(d.problem() == "", "存檔壞掉時自動組一隊")
	expect(FileAccess.file_exists(path + ".bak"), "壞掉的存檔有留備份")
	for p: String in [path, path + ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
