extends SceneTree
## 贏球禮物的測試。執行：godot --headless --path godot -s res://tests/test_gifts.gd

const Roster := preload("res://scripts/cards/roster.gd")
const Gifts := preload("res://scripts/cards/gifts.gd")

var failures := 0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 7
	var r := Roster.new()
	r.auto_build()
	expect(Gifts.offers(r, "win", rng).map(func(g: Dictionary) -> String: return g["kind"]) == ["coins"], "系統還沒開放時只有紅包")
	r.played = Roster.Guide.VETERAN
	var seen := {}
	var odd := []
	for i in 400:
		var size: String = Gifts.SIZE.keys()[i % 3]
		var list := Gifts.offers(r, size, rng)
		var kinds := {}
		for g: Dictionary in list:
			kinds[g["kind"]] = true
		if list.is_empty() or kinds.size() != list.size() or list.size() > int(Gifts.SIZE[size][0]):
			odd.append(list)
		var pick: Dictionary = list[rng.randi() % list.size()]
		var before := _state(r)
		var got := Gifts.apply(r, pick)
		if got["lines"].is_empty() or (int(got["coins"]) == 0 and before == _state(r)):
			odd.append(pick)
		seen[pick["kind"]] = true
	expect(odd.is_empty(), "每一份都有效果，種類不重複 %s" % [odd.slice(0, 2)])
	expect(seen.size() == Gifts.KINDS.size(), "六種都出現過 %s" % [seen.keys()])
	expect(r.members().all(func(id: String) -> bool: return r.growth.mood(id) <= 2 and r.clubhouse.level(id) <= 3), "不會超過上限")
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func _state(r: Roster) -> String:
	return str([r.growth.points, r.growth.moods, r.growth.bonds, r.clubhouse.trust])


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1
