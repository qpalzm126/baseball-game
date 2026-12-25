extends SceneTree
## 球員養成規則的測試。執行：godot --headless --path godot -s res://tests/test_growth.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Growth := preload("res://scripts/cards/growth.gd")

var failures := 0


func _init() -> void:
	_test_practice()
	_test_awaken()
	_test_mood()
	_test_bonds()
	_test_after_match()
	_test_save()
	_test_pacts()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _test_practice() -> void:
	print("修煉")
	var r := Roster.new()
	var peng := Rules.card("peng")
	var base: float = r.trained(peng, "bat")[0]
	var a := r.practice("peng", "bat", 0, 30)
	expect(a == {"gained": 30, "ups": 0, "have": 30, "need": 40, "max": false}, "不到 40 點先累積 %s" % a)
	var b := r.practice("peng", "bat", 0, 70)
	expect(b["ups"] == 2 and b["have"] == 10 and b["need"] == 60, "一次可以升好幾點，多的留著 %s" % b)
	expect(r.trained(peng, "bat")[0] == base + 2 and r.trained(peng, "bat")[1] == peng["bat"][1], "只有修煉的那一項變強")
	r.train("peng")
	expect(r.trained(peng, "bat")[0] == base + 4, "特訓和修煉可以疊加")
	var c := r.practice("peng", "bat", 0, 99999)
	expect(c["max"] and r.growth.stat("peng", "bat", 0)["up"] == 10, "N 卡最多 +10")
	expect(r.practice("peng", "bat", 0, 50)["gained"] == 0, "到上限就不再收點數")
	expect(r.practice("peng", "pit", 0, 50)["gained"] == 0 and r.practice("nobody", "bat", 0, 50)["gained"] == 0, "野手不能練投球、不認得的卡不會壞")
	var d := r.drill("kao", "bat", 3, 0.8, 2.0)
	expect(d["points"] == 48 and d["ups"] == 1 and d["have"] == 8, "小遊戲依表現和倍率給點數 %s" % d)
	r.practice("judge", "bat", 1, 99999)
	expect(r.growth.stat("judge", "bat", 1)["up"] == 4, "SSR 潛力只有 +4")
	expect(Rules.cost_of(peng) == Rules.cost_of(Rules.card("peng")), "修煉不影響 cost")


func _max_out(g: Growth, id: String, key: String) -> void:
	for i in 5:
		g.practice(id, key, i, 99999)


func _test_awaken() -> void:
	print("覺醒")
	var g := Growth.new()
	expect(not g.can_awake("gallo"), "沒練過不能覺醒")
	_max_out(g, "gallo", "bat")
	expect(g.can_awake("gallo"), "練夠就可以覺醒")
	var picks := g.awake_choices("gallo")
	expect(picks.size() == 3 and picks == g.awake_choices("gallo"), "三個選項固定不變")
	expect(not g.awaken("gallo", "sinker"), "不能選清單外的能力")
	expect(g.awaken("gallo", picks[1]) and g.traits("gallo") == [picks[1]] and not g.can_awake("gallo"), "覺醒一次，拿到能力")
	expect(g.potential("gallo") == 13 and not g.stat("gallo", "bat", 0)["max"], "覺醒後潛力 +3，可以繼續練")
	var fine := true
	for c: Dictionary in Rules.Data.CARDS:
		var ch := g.awake_choices(c["id"])
		fine = fine and ch.size() == 3 and not c.get("trait", "") in ch and ch.all(func(t: String) -> bool: return Rules.Data.TRAITS.has(t))
	expect(fine, "每張卡都有三個不重複天生能力的選項")
	_max_out(g, "peng", "bat")
	var both := Rules.boosts("bat", ["grit", "opener"], {"risp": false, "balls": 0, "strikes": 2, "behind": false, "first_inning": true})
	expect(both == [10, 28, 0, 0, 0], "兩個能力一起觸發會加總 %s" % [both])


func _test_mood() -> void:
	print("調子")
	var r := Roster.new()
	r.auto_build()
	var id: String = r.slots["1B"]
	var i := r.order.find("1B")
	var base: float = r.hitters()[i]["stats"][1]
	r.growth.set_mood(id, 2)
	expect(r.hitters()[i]["stats"][1] == minf(base + 6, 99.0), "絕好調全能力 +6")
	expect(not r.growth.treat(id), "絕好調不用再請客")
	r.growth.set_mood(id, -2)
	expect(r.hitters()[i]["stats"][1] == base - 4 and r.growth.treat(id) and r.growth.mood(id) == -1, "絕不調 -4，請客升一級")
	var g := Growth.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := [0, 0, 0, 0, 0]
	for _k in 3000:
		g.after_match({"peng": {"pa": 4, "hits": rng.randi() % 3}}, {}, ["kao"], {}, rng.randf() < 0.5, rng)
		seen[g.mood("peng") + 2] += 1
		if g.mood("kao") < 0:
			failures += 1
	expect(seen.all(func(n: int) -> bool: return n > 100), "五種調子都會出現 %s" % [seen])


func _test_bonds() -> void:
	print("羈絆")
	var ids := {}
	var valid := true
	for b: Dictionary in Growth.Bonds.LIST:
		ids[b["id"]] = true
		valid = valid and b["members"].all(func(id: String) -> bool: return not Rules.card(id).is_empty()) and int(b.get("need", 2)) >= 2 and int(b.get("need", 2)) <= b["members"].size()
		# 加成要對至少一位成員有用
		valid = valid and b["members"].any(func(id: String) -> bool: return ["bat", "pit"].any(func(k: String) -> bool: return Rules.card(id).has(k) and 1 in b[k]))
	expect(valid and ids.size() == Growth.Bonds.LIST.size(), "羈絆資料合法")
	var g := Growth.new()
	var slots := {"RF": "judge", "LF": "soto", "C": "raleigh"}
	var bonus := g.bond_bonus(slots)
	expect(bonus["judge"]["bat"] == [3, 3, 0, 0, 0] and bonus["raleigh"]["bat"] == [3, 0, 0, 0, 0], "同一項取最高，不會重複加")
	expect(g.bond_bonus({"RF": "judge"}).is_empty(), "一個人沒有羈絆")
	var rng := RandomNumberGenerator.new()
	var ups := 0
	for _i in 15:
		ups += g.after_match({}, {}, [], slots, true, rng)["bonds"].size()
	expect(ups == 4 and g.bond_bonus(slots)["judge"]["bat"][0] == 7, "一起打 15 場升到三級")


func _test_after_match() -> void:
	print("賽後成長")
	var g := Growth.new()
	var rng := RandomNumberGenerator.new()
	var rep := g.after_match({"lin_rf": {"pa": 4, "hits": 2, "xbh": 1, "hr": 2}}, {"pan": {"pa": 12, "k": 7}}, ["kao"], {}, false, rng)
	var by := {}
	for l: Dictionary in rep["players"]:
		by[l["id"]] = l
	expect(by.size() == 2 and by["lin_rf"]["points"][0] == 52 and by["lin_rf"]["points"][1] == 36, "打什麼就長什麼 %s" % [by["lin_rf"]["points"]])
	expect(by["pan"]["ups"][0] == 1 and by["pan"]["ups"][2] == 1, "七次三振，球速和變化各 +1")
	var short := g.after_match({"gallo": {"hits": 1}}, {}, [], {"RF": "judge", "LF": "soto"}, true, rng, false)
	expect(short["players"][0]["points"] == [0, 18, 0, 0, 0] and g.mood("gallo") == 0 and g.bonds.is_empty(), "挑戰關卡只給表現的修煉點")
	var tough := g.after_match({"kai": {"hits": 1}}, {}, [], {}, false, rng, true, 2.0)
	expect(tough["players"][0]["points"][1] == 24, "強敵的修煉點倍率")
	var h := Growth.new()
	var firsts: Array = h.after_match({"gallo": {"ab": 4, "hits": 2, "hr": 2}}, {}, [], {}, false, rng)["milestones"]
	var next := h.after_match({"gallo": {"ab": 4, "hits": 1, "hr": 1}}, {}, [], {}, false, rng)
	expect(firsts.is_empty() and next["milestones"].size() == 1 and next["milestones"][0]["text"] == "生涯第 3 支全壘打" and h.titles("gallo") == ["開張大吉"], "生涯第三轟拿到稱號")
	expect(next["players"][0]["points"][0] == 80 and h.career_of("gallo", "bat")["hits"] == 3, "里程碑多給修煉點，成績有累積")
	expect(g.traits("nobody").is_empty() and g.mood("nobody") == 0, "不認得的卡不會壞")


func _test_save() -> void:
	print("存檔")
	var path := "user://test_growth.cfg"
	var r := Roster.new()
	r.auto_build()
	r.practice("wakefield", "pit", 2, 130)
	_max_out(r.growth, "kao", "bat")
	r.growth.awaken("kao", r.growth.awake_choices("kao")[0])
	r.growth.set_mood("kao", -1)
	r.growth.bonds["slow"] = 6
	r.growth.after_match({"kao": {"hits": 2, "ab": 3}}, {}, [], {}, true, RandomNumberGenerator.new(), false)
	r.save(path)
	var b := Roster.new()
	b.load_from(path)
	expect(b.growth.points == r.growth.points and b.growth.awake == r.growth.awake and b.growth.moods == r.growth.moods and b.growth.bonds == r.growth.bonds and b.growth.career == r.growth.career and b.growth.career_of("kao", "bat")["hits"] == 2, "讀回來一樣")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[team]\nowned=[]\nslots={}\n[growth]\npoints={\"kao\": {\"bat\": [1, 2]}, \"x\": 3}\nmoods=7\nawake={\"kao\": \"nope\"}\nbonds={\"slow\": \"a\"}\n")
	f.close()
	var d := Roster.new()
	d.load_from(path)
	expect(d.growth.points.is_empty() and d.growth.awake.is_empty() and d.growth.bonds.is_empty(), "壞掉的養成資料會忽略")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_pacts() -> void:
	print("結拜")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := Roster.new()
	r.auto_build()
	var m := r.members()
	var full := {}
	for id: String in m:
		full[id] = 7
	expect(r.swear(m[0], m[1], "iron", rng).is_empty() and not r.can_swear(), "不夠熟不能結拜")
	r.clubhouse.trust = full
	expect(r.can_swear() and r.tips(0).is_empty(), "羈絆還沒開放時不提示")
	r.played = Roster.Guide.VETERAN
	expect(r.tips(0).any(func(t: Dictionary) -> bool: return t["kind"] == "pact"), "可以結拜時有提示")
	var before: Dictionary = r.growth.bond_bonus(r.slots)
	var bond := r.swear(m[0], m[1], "iron", rng)
	expect(not bond.is_empty() and r.swear(m[1], m[2], "eye", rng).is_empty(), "一個人只能結拜一次")
	var key := "bat" if Rules.is_batter(Rules.card(m[0])) else "pit"
	expect(r.growth.bond_bonus(r.slots)[m[0]][key][0] >= 3 and str(before) != str(r.growth.bond_bonus(r.slots)), "兩個人都有加成")
	r.growth.after_match({m[0]: {}}, {}, [], r.slots, true, rng)
	expect(r.growth.bonds.get(bond["id"], 0) == 1, "一起出賽會加深")
	r.swear(m[2], m[3], "eye", rng)
	r.swear(m[4], m[5], "run", rng)
	expect(r.growth.pacts.size() == 3 and r.swear(m[6], m[7], "run", rng).is_empty() and not r.can_swear(), "最多三組")
	r.save("user://pact_test.cfg")
	var b := Roster.new()
	b.load_from("user://pact_test.cfg")
	expect(b.growth.pacts == r.growth.pacts and b.growth.bonds == r.growth.bonds, "存檔讀回來一樣")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pact_test.cfg"))
	r.growth.part(m[1])
	expect(r.growth.pacts.size() == 2 and not r.growth.bonds.has(bond["id"]) and m[0] in r.pact_ready(), "解散之後可以再找別人")
