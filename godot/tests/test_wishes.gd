extends SceneTree
## 賽前約定的測試。執行：godot --headless --path godot -s res://tests/test_wishes.gd

const Rules := preload("res://scripts/cards/card_rules.gd")
const Roster := preload("res://scripts/cards/roster.gd")
const Wishes := preload("res://scripts/cards/wishes.gd")

var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 11
	var people := Roster.Clubhouse.Data.PERSONALITIES.keys()
	expect(people.all(func(p: String) -> bool: return Wishes.ASK.has(p) and Wishes.DONE.has(p) and Wishes.ASK[p].count("%s") == 1), "每種個性都有台詞")
	var goals := {}
	var odd := []
	var longest := ""
	for c: Dictionary in Rules.Data.CARDS:
		for i in 60:
			var w := Wishes.pick([c["id"]] if Rules.is_batter(c) else [], c["id"] if Rules.is_pitcher(c) else "", rng)
			var g: Dictionary = w["goal"]
			goals[g["id"]] = int(goals.get(g["id"], 0)) + 1
			if w["id"] != c["id"] or (int(g["stat"]) >= 0 and float(c[w["key"]][g["stat"]]) < float(g["min"])):
				odd.append(w)
			if Wishes.ask(w).length() > longest.length():
				longest = Wishes.ask(w)
	expect(odd.is_empty(), "目標適合許願的人")
	expect(goals.size() == Wishes.GOALS["bat"].size() + Wishes.GOALS["pit"].size(), "每種目標都會出現 %s" % [goals])
	expect(longest.length() <= 20, "台詞放得進特寫：%s" % longest)
	expect(Wishes.pick([], "", rng).is_empty(), "全是客串球員時沒有約定")
	var r := Roster.new()
	r.auto_build()
	var id: String = r.slots["CF"]
	var w := {"id": id, "key": "bat", "goal": Wishes.GOALS["bat"][0], "told": true, "done": false}
	expect(not Wishes.reached(w, {"pa": 3, "k": 3}) and Wishes.reached(w, {"bb": 1}) and Wishes.reached(w, {"hits": 1}), "上壘：安打和保送都算")
	var out := Wishes.settle(r, w)
	expect(not out["done"] and r.clubhouse.trust.is_empty() and r.growth.mood(id) == 0 and r.growth.points.is_empty(), "沒做到不扣也不給")
	w["done"] = true
	out = Wishes.settle(r, w)
	expect(out["trust"] == 1 and r.clubhouse.trust[id] == 1 and r.growth.mood(id) == 1 and out["points"][0]["gained"] == 40, "做到了三種獎勵都有")
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1
