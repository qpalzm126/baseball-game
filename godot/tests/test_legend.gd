extends SceneTree
## 草根傳奇（自創球員）的測試與平衡模擬。執行：godot --headless --path godot -s res://tests/test_legend.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Legend := preload("res://scripts/modes/legend.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")

const RUNS := 300
var failures := 0


func _init() -> void:
	_test_data()
	_test_balance()
	_test_save()
	_test_card()
	_test_teach()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _def(key: String, origin: String) -> Dictionary:
	return {"name": "陳大砲", "no": 77, "key": key, "origin": origin, "side": -1, "pos": "RF", "pitch": "CU"}


func _mentors(key: String) -> Array:
	return ["chen_cf", "peng", "lin_1b"] if key == "bat" else ["matsuzaka", "pan", "wakefield"]


func _test_data() -> void:
	print("事件資料")
	var ids := {}
	var valid := true
	for e: Dictionary in Legend.Data.EVENTS:
		ids[e["id"]] = true
		for o: Dictionary in e["options"]:
			valid = valid and o.has("win") and (not o.has("chance") or o.has("lose"))
			for r: Dictionary in [o["win"], o.get("lose", {})]:
				for k: String in r.get("trait", {}):
					valid = valid and Rules.Data.TRAITS.has(r["trait"][k])
				valid = valid and r.get("stats", {}).keys().all(func(i: Variant) -> bool: return i is int and i >= 0 and i < 5)
	expect(valid and ids.size() == Legend.Data.EVENTS.size(), "事件格式正確、id 不重複")
	expect(Legend.NEW_PITCHES.all(func(k: String) -> bool: return PitchLibrary.PITCHES.has(k)), "球種都存在")


## 跑完一個生涯。smart：會看體力、專心練兩項、挑成功率最高的打法。
func _run(key: String, origin: String, smart: bool, sd: int) -> Dictionary:
	var g := Legend.new()
	g.rng.seed = sd
	g.start(_def(key, origin), _mentors(key))
	var steps := 0
	var hurt := 0
	while g.run["phase"] != "done" and steps < 200:
		steps += 1
		match g.run["phase"]:
			"week":
				if not smart:
					var a := g.rng.randi() % 7
					var r: Dictionary = g.train(a) if a < 5 else (g.rest() if a == 5 else g.hang_out())
					hurt += int(not r["good"])
				elif int(g.run["energy"]) < 35:
					g.rest()
				elif int(g.run["mood"]) < 0:
					g.hang_out()
				else:
					var best := 0
					var top := -1.0
					var w := [0.34, 0.34, 0.12, 0.14, 0.06] if key == "bat" else [0.23, 0.23, 0.2, 0.14, 0.2]
					var ds := g.drills()
					for i in 5:
						var v := 0.0
						for k in 5:
							v += float(ds[i]["gains"][k]) * float(w[k])
						if v > top:
							top = v
							best = i
					hurt += int(not g.train(best)["good"])
			"event":
				g.choose(g.rng.randi() % 2)
			"exam":
				var ps := g.plays()
				var pick := g.rng.randi() % 3
				if smart:
					for i in 3:
						if ps[i]["chance"] > ps[pick]["chance"]:
							pick = i
				g.play(pick)
	var c := g.card("my_x")
	return {"card": c, "overall": Rules.bat_overall(c) if key == "bat" else Rules.pit_overall(c), "passed": g.run["passed"], "week": g.run["week"], "phase": g.run["phase"],
		"traits": g.run["traits"].size(), "hurt": hurt}


func _test_balance() -> void:
	print("平衡")
	for key: String in ["bat", "pit"]:
		var avg := {}
		for smart: bool in [false, true]:
			var count := {"N": 0, "R": 0, "SR": 0, "SSR": 0}
			var sum := 0.0
			var passed := [0, 0, 0]
			var traits := 0
			var ok := true
			for i in RUNS:
				var r := _run(key, Legend.Data.ORIGINS[i % 4]["id"], smart, i)
				ok = ok and r["phase"] == "done" and r["passed"].size() == 3
				count[Rules.rarity_of(r["card"])] += 1
				sum += r["overall"]
				traits += r["traits"]
				for k in 3:
					passed[k] += int(r["passed"][k] >= 2)
			avg[smart] = sum / RUNS
			print("    %s %s 整體 %.1f 等級 %s 過關 %s 特殊能力 %.1f" % [key, "會玩" if smart else "亂點", sum / RUNS, count, passed, float(traits) / RUNS])
			expect(ok, "每個生涯都能打完")
			if smart:
				expect(count["SSR"] > 3 and count["SSR"] < RUNS / 3 and count["SR"] > RUNS / 6, "會玩的人常練出 SR，偶爾 SSR")
			else:
				expect(count["N"] + count["R"] > RUNS * 0.8, "亂點大多是 N 或 R")
		expect(avg[true] > avg[false] + 6.0, "會玩和亂點有明顯差別")


func _test_save() -> void:
	print("存檔")
	var path := "user://test_legend.cfg"
	var g := Legend.new()
	var girl := _def("bat", "farm")
	girl["gender"] = "F"
	g.start(girl, _mentors("bat"))
	expect(g.card("my_9").get("gender") == "F", "創角選的性別會寫在卡片上")
	g.start(_def("pit", "farm"), _mentors("pit"))
	g.train(0)
	g.save(path)
	var b := Legend.new()
	b.load_from(path)
	expect(b.run == g.run, "生涯讀回來一樣")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[legend]\nrun={\"key\": \"bat\", \"stats\": [1]}\n")
	f.close()
	b.load_from(path)
	expect(not b.active(), "壞掉的生涯會忽略")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_card() -> void:
	print("自創球員卡")
	var path := "user://test_legend_team.cfg"
	var g := Legend.new()
	g.start(_def("bat", "market"), _mentors("bat"))
	g.run["stats"] = [90.0, 90.0, 80.0, 80.0, 80.0]
	var r := Roster.new()
	var total := r.collected()
	var c := g.card(r.next_custom_id(), "clutch")
	r.add_custom(c)
	expect(Rules.card("my_1")["name"] == "陳大砲" and Rules.rarity_of(c) == "SSR" and Rules.cost_of(c) == Rules._full_cost(c) - 2, "等級照能力算，cost 便宜 2")
	expect(r.collected() == total, "不算進收藏數")
	r.auto_build()
	expect(r.problem() == "" and (r.slots["RF"] == "my_1" or r.place("RF", "my_1")), "可以排進陣容")
	r.practice("my_1", "bat", 0, 100)
	r.save(path)
	Rules.set_custom([])
	var b := Roster.new()
	b.load_from(path)
	expect(b.slots == r.slots and b.owned.has("my_1") and b.trained(Rules.card("my_1"), "bat")[0] == 92.0, "存檔讀回來還在，養成也在")
	b.retire("my_1")
	expect(not "my_1" in b.slots.values() and not b.usable("my_1") and b.next_custom_id() == "my_2" and not Rules.card("my_1").is_empty(), "退休後離隊，但查得到資料")
	expect(not Rules.all_cards().any(func(x: Dictionary) -> bool: return x["id"] == "my_1"), "退休的不在清單裡")
	Rules.set_custom([])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## 兩位學長同一週都到了會教的程度：先教一個，下次一起練再教另一個。
func _test_teach() -> void:
	print("學長傳授")
	var l := Legend.new()
	var who := Rules.Data.CARDS.filter(func(c: Dictionary) -> bool: return c.has("bat") and Legend._fits_trait(c.get("trait", "")))
	var a: Dictionary = who[0]
	var b: Dictionary = who.filter(func(c: Dictionary) -> bool: return c["trait"] != a["trait"])[0]
	l.start(_def("bat", "market"), [a["id"], b["id"], "peng"])
	for i in 2:
		l.run["friends"] = {a["id"]: Legend.TEACH_AT - 1 + i, b["id"]: Legend.TEACH_AT - 1 + i}
		l.run["where"] = {a["id"]: 0, b["id"]: 0}
		l.run["energy"] = 100
		l.run["phase"] = "week"
		l.train(0)
	expect(a["trait"] in l.run["traits"] and b["trait"] in l.run["traits"], "兩位都有教到")
